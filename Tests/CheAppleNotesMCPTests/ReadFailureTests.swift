import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// Calls the server the way the MCP library does: each request in a task of its own.
private struct ReadClient: @unchecked Sendable {
    let server: CheAppleNotesMCPServer

    /// The answer, or the text of the error.
    func call(_ tool: String, _ arguments: [String: Value] = [:]) async -> String {
        do {
            return try await server.executeToolCall(name: tool, arguments: arguments)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
    }
}

/// A lock that tells when somebody asks for it.
private final class AskedLock: NSLock, @unchecked Sendable {
    let asked = DispatchSemaphore(value: 0)
    override func lock() {
        asked.signal()
        super.lock()
    }
}

/// Reads that fail in SQLite, and reads that overlap, on the folder store of
/// `openspec/specs/notes-store-reading/spec.md` (#33, #19). A second connection
/// locks or changes the store while the server has it open.
@Suite struct ReadFailureTests {
    private let directory: TemporaryDirectory
    private var url: URL { directory.url.appendingPathComponent("NoteStore.sqlite") }

    init() throws {
        directory = try TemporaryDirectory()
        _ = try TestStore.makeReader(in: directory)
        // The note has the time of the test, so that `recent` finds it.
        let now = Int(Date().timeIntervalSinceReferenceDate)
        try change([
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER",
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER",
            "UPDATE ZICCLOUDSYNCINGOBJECT SET ZPARENT = 2, ZSERVERSHAREDATA = X'01' WHERE Z_PK = 4",
            "UPDATE ZICCLOUDSYNCINGOBJECT SET ZCREATIONDATE1 = \(now), ZMODIFICATIONDATE1 = \(now) WHERE Z_PK = 3"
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

    // spectra-scenario: notes-store-reading / Calls read the store at the same time / overlapping calls of get_note
    @Test func overlappingCallsOfGetNoteHaveTheAnswerOfASingleCall() async throws {
        let client = ReadClient(server: try await makeServer())
        let single = await client.call("get_note", ["id": "NOTE-3"])
        #expect(single.contains("Groceries"))
        for _ in 0..<2_000 {
            async let first = client.call("get_note", ["id": "NOTE-3"])
            async let second = client.call("get_note", ["id": "NOTE-3"])
            try #require(await [first, second] == [single, single])
        }
    }

    // spectra-scenario: notes-store-reading / Calls read the store at the same time / read tools that overlap
    @Test func everyReadToolHasItsOwnAnswerWhileTheOthersRead() async throws {
        let client = ReadClient(server: try await makeServer())
        var single: [Int: String] = [:]
        for (index, read) in Self.reads.enumerated() { single[index] = await client.call(read.tool, read.arguments) }
        #expect(!single.values.contains { $0.hasPrefix("Error") })
        #expect(single[4]?.contains("Groceries") == true, "list_notes_quick with recent")
        for _ in 0..<500 {
            let answers = await withTaskGroup(of: (Int, String).self) { group in
                for (index, read) in Self.reads.enumerated() {
                    group.addTask { (index, await client.call(read.tool, read.arguments)) }
                }
                return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
            }
            try #require(answers == single)
        }
    }

    /// No read tool uses these two. A tool that changes notes ends with a checkpoint.
    /// The test holds the lock, as a call that reads does. A use that does not ask
    /// for it is seen every time, and not only when two calls meet.
    @Test(arguments: ["checkpoint", "listAccounts"])
    func theOtherUsesOfTheConnectionTakeTheirTurn(use: String) throws {
        let lock = AskedLock()
        nonisolated(unsafe) let reader = try NotesStoreReader(at: url, lock: lock)
        let done = DispatchSemaphore(value: 0)
        lock.lock()
        try #require(lock.asked.wait(timeout: .now()) == .success)
        Thread.detachNewThread {
            if use == "checkpoint" { reader.checkpoint() } else { _ = try? reader.listAccounts() }
            done.signal()
        }
        #expect(lock.asked.wait(timeout: .now() + 10) == .success)
        #expect(done.wait(timeout: .now()) == .timedOut)
        lock.unlock()
        #expect(done.wait(timeout: .now() + 10) == .success)
    }

    // spectra-scenario: notes-store-reading / Calls read the store at the same time / failed read next to one that succeeds
    @Test func aReadThatFailsKeepsItsErrorWhenAnotherOneSucceeds() async throws {
        try damage("ZICNOTEDATA")
        let client = ReadClient(server: try await makeServer())
        let notes = await client.call("list_notes")
        #expect(notes.contains("Groceries"))
        for _ in 0..<2_000 {
            async let failed = client.call("get_note", ["id": "NOTE-3"])
            async let other = client.call("list_notes")
            try #require(await [failed, other] == ["Error: SQL step failed (code 11): database disk image is malformed", notes])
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
