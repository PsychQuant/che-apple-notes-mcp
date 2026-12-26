import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// A server whose store cannot be opened at the first call (#40).
@Suite struct StoreOpeningTests {
    private let directory: TemporaryDirectory
    private let notes = FakeNotes()
    private var url: URL { directory.url.appendingPathComponent("NoteStore.sqlite") }

    init() throws {
        directory = try TemporaryDirectory()
        _ = try TestStore.makeReader(in: directory)
        try exec("ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER")
        try exec("ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER")
    }

    private func exec(_ sql: String) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }

    /// Opens the store as the real server does, with another path.
    private func makeServer() async -> CheAppleNotesMCPServer {
        let url = self.url
        return await CheAppleNotesMCPServer(store: NotesStore(open: { try NotesStoreReader(at: url) }), notes: notes)
    }

    private func whileLocked(_ body: () async throws -> Void) async throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, "BEGIN EXCLUSIVE", nil, nil, nil) == SQLITE_OK)
        try await body()
    }

    private func setMode(_ mode: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
    }

    private func folders(_ server: CheAppleNotesMCPServer) async throws -> Int {
        let answer = try await server.executeToolCall(name: "list_folders", arguments: [:])
        return try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [Any]).count
    }

    private func message(_ tool: String, _ arguments: [String: Value], on server: CheAppleNotesMCPServer) async -> String {
        let error = await #expect(throws: (any Error).self) {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
        return error?.localizedDescription ?? ""
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / store that is locked at the first call
    @Test(arguments: ReadFailureTests.reads.indices)
    func aStoreThatWasLockedAtTheFirstCallIsReadAtTheNextOne(index: Int) async throws {
        let (tool, arguments) = ReadFailureTests.reads[index]
        let server = await makeServer()
        try await whileLocked {
            #expect(await message(tool, arguments, on: server) == "SQL step failed (code 5): database is locked")
        }
        let expected = try await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url), notes: notes)
            .executeToolCall(name: tool, arguments: arguments)
        #expect(try await server.executeToolCall(name: tool, arguments: arguments) == expected)
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / id of a note or folder to change
    @Test(arguments: ReadFailureTests.writes + [("delete_folder", ["id": "FOLDER-4"])])
    func aStoreThatIsLockedAtTheFirstCallStopsAChange(tool: String, arguments: [String: Value]) async throws {
        let server = await makeServer()
        try await whileLocked {
            #expect(await message(tool, arguments, on: server) == "SQL step failed (code 5): database is locked")
        }
        #expect(notes.writes.isEmpty)
        _ = try await server.executeToolCall(name: tool, arguments: arguments)
        #expect(notes.writes.count == 1)
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / permission that is missing
    @Test func onlyAMissingPermissionLeadsToNotesAndToFullDiskAccess() async throws {
        let server = await makeServer()
        try setMode(0o000)
        // The stand-in for Notes has an empty list, and the store does not.
        #expect(try await folders(server) == 0)
        #expect(await message("search_notes", ["keyword": "groceries"], on: server).contains("Full Disk Access"))
        #expect(Capabilities.probeSQLiteAccess(at: url) == .denied)
        try setMode(0o600)
        #expect(try await server.executeToolCall(name: "search_notes", arguments: ["keyword": "groceries"]).contains("Groceries"))
        #expect(try await folders(server) > 0)
        #expect(Capabilities.probeSQLiteAccess(at: url) == .granted)
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / file that is missing or no database
    @Test(arguments: [nil, String(repeating: "no store ", count: 200)])
    func anyOtherFailureIsReportedWithItsReason(content: String?) async throws {
        try FileManager.default.removeItem(at: url)
        if let content { try Data(content.utf8).write(to: url) }
        let reason = content == nil
            ? "Cannot open NoteStore.sqlite at \(url.path) (sqlite code 14: unable to open database file)"
            : "SQL step failed (code 26): file is not a database"
        let server = await makeServer()
        #expect(await message("list_folders", [:], on: server) == reason)
        #expect(await message("search_notes", ["keyword": "groceries"], on: server) == reason)
        #expect(Capabilities.probeSQLiteAccess(at: url) == .failed(reason))
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / write that needs no lookup
    @Test func aChangeThatNeedsNoLookupDoesNotNeedTheStore() async throws {
        let server = await makeServer()
        try await whileLocked {
            _ = try await server.executeToolCall(name: "create_note", arguments: ["title": "New", "body_text": "x"])
            // Only Notes judges this form of a folder id, so it is not looked up.
            _ = try await server.executeToolCall(
                name: "update_folder", arguments: ["id": .string(TestStore.archiveID), "title": "New"]
            )
        }
        #expect(notes.writes.count == 2)
    }

    // spectra-scenario: notes-store-reading / Store cannot be opened / what a code of SQLite means
    @Test func onlyTheCodesOfARefusedFileMeanAMissingPermission() throws {
        let missing = directory.url.appendingPathComponent("missing").path
        for code in [SQLITE_AUTH, SQLITE_PERM] {
            #expect(NotesStoreReader.isMissingPermission(code: code, path: url.path))
        }
        for code in [SQLITE_BUSY, SQLITE_NOTADB, SQLITE_CORRUPT, SQLITE_CANTOPEN] {
            #expect(!NotesStoreReader.isMissingPermission(code: code, path: url.path))
        }
        #expect(!NotesStoreReader.isMissingPermission(code: SQLITE_CANTOPEN, path: missing))
        try setMode(0o000)
        #expect(NotesStoreReader.isMissingPermission(code: SQLITE_CANTOPEN, path: url.path))
    }

    /// The old id and the UUID of one note. Judged apart, they would be two notes.
    @Test func aBatchAsksForTheStoreOnce() async throws {
        let url = self.url
        nonisolated(unsafe) var attempts = 0
        let server = await CheAppleNotesMCPServer(store: NotesStore(open: {
            attempts += 1
            if attempts == 1 { throw NotesSQLiteError.fullDiskAccessDenied }
            return try NotesStoreReader(at: url)
        }), notes: notes)
        let arguments: [String: Value] = ["ids": ["x-coredata://ACCT-1/ICNote/p3", "NOTE-3"], "folder": "Archive"]
        #expect(await message("move_notes_batch", arguments, on: server).contains("Full Disk Access"))
        #expect(attempts == 1)
        #expect(notes.writes.isEmpty)
        _ = try await server.executeToolCall(name: "move_notes_batch", arguments: arguments)
        #expect(notes.writes.count == 1)
    }

    /// `list_notes` with `folder` would list every note if it filtered without the store and then read it.
    @Test func aPermissionGivenDuringACallCountsFromTheNextCallOn() async throws {
        let url = self.url
        nonisolated(unsafe) var attempts = 0
        let server = await CheAppleNotesMCPServer(store: NotesStore(open: {
            attempts += 1
            if attempts == 1 { throw NotesSQLiteError.fullDiskAccessDenied }
            return try NotesStoreReader(at: url)
        }), notes: notes)
        #expect(try await !server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox"]).contains("title"))
        #expect(try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox"]).contains("Groceries"))
    }

    @Test func overlappingFirstCallsOpenTheStoreOnce() async throws {
        let url = self.url
        nonisolated(unsafe) var opened = 0
        nonisolated(unsafe) let store = NotesStore(open: { opened += 1; return try NotesStoreReader(at: url) })
        DispatchQueue.concurrentPerform(iterations: 50) { _ in _ = try? store.reader() }
        #expect(opened == 1)
    }
}
