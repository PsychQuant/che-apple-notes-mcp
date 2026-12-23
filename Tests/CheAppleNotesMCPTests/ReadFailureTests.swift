import Foundation
import MCP
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// Reads that fail in SQLite, on the folder store of
/// `openspec/specs/notes-store-reading/spec.md` (#33). A second connection
/// locks or changes the store while the server has it open.
@Suite struct ReadFailureTests {
    private let directory: TemporaryDirectory
    private var url: URL { directory.url.appendingPathComponent("NoteStore.sqlite") }

    init() throws {
        directory = try TemporaryDirectory()
        _ = try TestStore.makeReader(in: directory)
        try change([
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER",
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER"
        ])
    }

    private func openWriter() throws -> OpaquePointer? {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        return db
    }

    private func run(_ sql: String, on db: OpaquePointer?) throws {
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK, "\(String(cString: sqlite3_errmsg(db)))")
    }

    private func change(_ statements: [String]) throws {
        let db = try openWriter()
        defer { sqlite3_close(db) }
        for sql in statements { try run(sql, on: db) }
    }

    /// Overwrites the first page of a table, so that SQLite cannot read it.
    private func damage(_ table: String) throws {
        let db = try openWriter()
        func number(_ sql: String) throws -> UInt64 {
            var stmt: OpaquePointer?
            defer { sqlite3_finalize(stmt) }
            try #require(sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK)
            try #require(sqlite3_step(stmt) == SQLITE_ROW)
            return UInt64(sqlite3_column_int64(stmt, 0))
        }
        let size = try number("PRAGMA page_size")
        let page = try number("SELECT rootpage FROM sqlite_master WHERE name = '\(table)'")
        sqlite3_close(db)
        let file = try FileHandle(forWritingTo: url)
        defer { try? file.close() }
        try file.seek(toOffset: (page - 1) * size)
        try file.write(contentsOf: Data(repeating: 0xFF, count: Int(size)))
    }

    private func makeServer() async throws -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url), notes: FakeNotes())
    }

    private func expectFailedRead(
        code: Int32, _ message: String, _ read: () async throws -> Void
    ) async {
        let error = await #expect(throws: NotesSQLiteError.self) { try await read() }
        #expect(error?.errorDescription == "SQL step failed (code \(code)): \(message)")
    }

    static let reads: [(tool: String, arguments: [String: Value])] = [
        ("list_folders", [:]),
        ("list_notes", [:]),
        ("list_notes", ["folder": "Inbox"]),
        ("list_notes", ["folder_id": "FOLDER-2"]),
        ("list_notes_quick", ["range": "recent"]),
        ("search_notes", ["keyword": "groceries"]),
        ("get_note", ["id": "NOTE-3"]),
        ("get_share_metadata", ["identifier": "NOTE-3"])
    ]

    // spectra-scenario: notes-store-reading / Store cannot be read / locked store
    @Test(arguments: reads.indices)
    func aReadToolReportsALockedStore(index: Int) async throws {
        let (tool, arguments) = Self.reads[index]
        let server = try await makeServer()
        let before = try await server.executeToolCall(name: tool, arguments: arguments)

        let db = try openWriter()
        defer { sqlite3_close(db) }
        try run("BEGIN EXCLUSIVE", on: db)
        await expectFailedRead(code: SQLITE_BUSY, "database is locked") {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
        try run("ROLLBACK", on: db)

        #expect(try await server.executeToolCall(name: tool, arguments: arguments) == before)
    }

    static let writes: [(tool: String, arguments: [String: Value])] = {
        let old = Value.string("x-coredata://ACCT-1/ICNote/p3")
        let both = Value.array([.string(TestStore.noteID), old])
        return [
            ("update_note", ["id": old, "title": "Shopping"]),
            ("move_note", ["id": old, "folder": "Archive"]),
            ("delete_note", ["id": old]),
            ("move_notes_batch", ["ids": both, "folder": "Archive"]),
            ("delete_notes_batch", ["ids": both])
        ]
    }()

    // spectra-scenario: notes-store-reading / Store cannot be read / locked store and the id of a note to change
    @Test(arguments: writes.indices)
    func aWriteToolThatCannotLookUpANoteChangesNothing(index: Int) async throws {
        let (tool, arguments) = Self.writes[index]
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url), notes: notes)
        let db = try openWriter()
        defer { sqlite3_close(db) }
        try run("BEGIN EXCLUSIVE", on: db)
        await expectFailedRead(code: SQLITE_BUSY, "database is locked") {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
        #expect(notes.writes.isEmpty)
        try run("ROLLBACK", on: db)

        _ = try await server.executeToolCall(name: tool, arguments: arguments)
        #expect(notes.writes.count == 1)
    }

    @Test func theListOfAccountsReportsALockedStore() async throws {
        let reader = try NotesStoreReader(at: url)
        #expect(try reader.listAccounts().map(\.name) == ["Home"])
        let db = try openWriter()
        defer { sqlite3_close(db) }
        try run("BEGIN EXCLUSIVE", on: db)
        await expectFailedRead(code: SQLITE_BUSY, "database is locked") { _ = try reader.listAccounts() }
    }

    // spectra-scenario: notes-store-reading / Store cannot be read / damaged bodies
    @Test(arguments: [("get_note", ["id": "NOTE-3"]), ("list_notes", ["include_body": true])] as [(String, [String: Value])])
    func aToolThatReadsBodiesReportsDamagedBodies(tool: String, arguments: [String: Value]) async throws {
        try damage("ZICNOTEDATA")
        let server = try await makeServer()
        await expectFailedRead(code: SQLITE_CORRUPT, "database disk image is malformed") {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
    }

    @Test(arguments: ["Z_PRIMARYKEY", "Z_METADATA"])
    func aStoreWhoseOwnTablesCannotBeReadDoesNotOpen(table: String) async throws {
        try damage(table)
        await expectFailedRead(code: SQLITE_CORRUPT, "database disk image is malformed") {
            _ = try NotesStoreReader(at: url)
        }
    }

    // spectra-scenario: notes-store-reading / Column changes while the store is open / column removed or added
    @Test(arguments: [false, true])
    func theFirstCallAfterTheColumnChangedIsRight(added: Bool) async throws {
        let column = "ZICCLOUDSYNCINGOBJECT ADD COLUMN ZISHIDDENNOTECONTAINER INTEGER"
        let hide = "UPDATE ZICCLOUDSYNCINGOBJECT SET ZISHIDDENNOTECONTAINER = 1 WHERE Z_PK = 4"
        if !added { try change(["ALTER TABLE \(column)", hide]) }
        let server = try await makeServer()
        #expect(try await hiddenFolders(server) == ["Inbox": false, "Archive": !added])

        try change(added ? ["ALTER TABLE \(column)", hide] : ["ALTER TABLE ZICCLOUDSYNCINGOBJECT DROP COLUMN ZISHIDDENNOTECONTAINER"])
        #expect(try await hiddenFolders(server) == ["Inbox": false, "Archive": added])
    }

    private func hiddenFolders(_ server: CheAppleNotesMCPServer) async throws -> [String: Bool] {
        let answer = try await server.executeToolCall(name: "list_folders", arguments: [:])
        let folders = try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [[String: Any]])
        return Dictionary(uniqueKeysWithValues: folders.map { ($0["title"] as? String ?? "", $0["is_hidden"] as? Bool ?? false) })
    }
}
