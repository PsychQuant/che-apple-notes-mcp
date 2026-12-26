import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// Accounts that Notes shows and that are not in the store. Notes has them in an older store.
@Suite struct OtherAccountsTests {
    private let directory: TemporaryDirectory

    init() throws {
        directory = try TemporaryDirectory()
    }

    private static let sentence = "Notes keeps other accounts outside the store that this server reads, and this answer has no folders and no notes of them: Office, me@example.com."

    private func makeServer(accounts: @escaping @Sendable (Set<String>) throws -> [String] = { _ in ["Office", "me@example.com"] }) async throws -> CheAppleNotesMCPServer {
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        if !FileManager.default.fileExists(atPath: url.path) {
            _ = try TestStore.makeReader(in: directory)
            try run(["ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER", "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER"], in: url)
        }
        return await CheAppleNotesMCPServer(
            store: NotesStore(open: { try NotesStoreReader(at: url) }, accountsOutside: accounts), notes: FakeNotes()
        )
    }

    /// The texts of the answer over MCP.
    private func texts(_ server: CheAppleNotesMCPServer, _ tool: String) async -> [String] {
        await server.handleToolCall(name: tool, arguments: [:]).content.compactMap { if case .text(let text, _, _) = $0 { text } else { nil } }
    }

    private func run(_ statements: [String], in url: URL) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        for sql in statements { try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK) }
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / answers that name them
    @Test func `A list from the store names the accounts that it does not have`() async throws {
        let server = try await makeServer()
        for (tool, arguments) in [
            ("list_folders", [:]), ("list_folders", ["account": "Office"]), ("list_notes", [:]), ("list_notes", ["folder": "Inbox"]),
            ("list_notes", ["account": "me@example.com"]), ("list_notes_quick", ["range": "recent"]), ("search_notes", ["keyword": "Groceries"]),
        ] as [(String, [String: Value])] {
            let text = try await server.executeToolCall(name: tool, arguments: arguments)
            #expect(!text.contains("Office") && !text.contains("example"), "the list itself is as before")
            #expect(server.notice(after: tool, arguments: arguments) == Self.sentence, "\(tool) \(arguments)")
        }
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / answers that do not need them
    @Test func `An answer that they do not belong to does not name them`() async throws {
        let server = try await makeServer()
        for (tool, arguments) in [
            ("list_folders", ["account": "Home"]), ("list_notes", ["account": "Home"]), ("list_notes", ["folder_id": "FOLDER-2"]),
            ("get_note", ["id": .string(TestStore.noteID)]), ("undo_history", [:]),
        ] as [(String, [String: Value])] {
            #expect(server.notice(after: tool, arguments: arguments) == nil, "\(tool) \(arguments)")
        }
        let withoutStore = await CheAppleNotesMCPServer(
            store: NotesStore(open: { nil }, accountsOutside: { _ in ["Office"] }), notes: FakeNotes()
        )
        #expect(withoutStore.notice(after: "list_folders", arguments: [:]) == nil)
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / arguments that the tool does not have
    @Test(arguments: [
        ("search_notes", ["keyword": "Groceries", "account": "Home"]), ("search_notes", ["keyword": "Groceries", "folder_id": "FOLDER-2"]),
        ("list_notes_quick", ["range": "recent", "account": "Home"]), ("list_notes_quick", ["range": "recent", "folder_id": "FOLDER-2"]),
        ("list_folders", ["folder_id": "FOLDER-2"]),
    ] as [(String, [String: Value])])
    func `An argument that the tool does not have does not take the names away`(tool: String, arguments: [String: Value]) async throws {
        #expect(try await makeServer().notice(after: tool, arguments: arguments) == Self.sentence)
    }

    @Test func `Nothing is said when every account is in the store`() async throws {
        #expect(try await makeServer(accounts: { _ in [] }).notice(after: "list_folders", arguments: [:]) == nil)
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / answers that name them
    @Test func `Over MCP the names are a second text and the list is the first one`() async throws {
        let server = try await makeServer()
        let result = await server.handleToolCall(name: "list_notes", arguments: [:])
        guard result.content.count == 2, case .text(let list, _, _) = result.content[0], case .text(let notice, _, _) = result.content[1] else {
            Issue.record("two texts were expected, not \(result.content)")
            return
        }
        #expect(try JSONSerialization.jsonObject(with: Data(list.utf8)) is [Any])
        #expect(notice == Self.sentence)
        #expect(await server.handleToolCall(name: "undo_history", arguments: [:]).content.count == 1)
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / folder that is not in the store
    @Test func `The error for an unknown folder says where it did not look`() async throws {
        let server = try await makeServer()
        for (arguments, text) in [
            (["folder": "Inbx"], "There is no folder named \"Inbx\". \(Self.sentence)"),
            (["folder": "Notes", "account": "Office"], "There is no folder named \"Notes\" in the account \"Office\". \(Self.sentence)"),
            (["folder": "Inbx", "account": "Home"], "There is no folder named \"Inbx\" in the account \"Home\"."),
        ] as [([String: Value], String)] {
            let error = await #expect(throws: NotesServerError.self) {
                _ = try await server.executeToolCall(name: "list_notes", arguments: arguments)
            }
            #expect(error?.errorDescription == text)
        }
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / older store that cannot be read
    @Test func `When the older store cannot be read the answer says so`() async throws {
        let older = directory.url.appendingPathComponent("NotesV7.storedata")
        try run(["CREATE TABLE ZACCOUNT (Z_PK INTEGER PRIMARY KEY)"], in: older)
        var other: OpaquePointer?
        try #require(sqlite3_open(older.path, &other) == SQLITE_OK)
        defer { sqlite3_close(other) }
        try #require(sqlite3_exec(other, "BEGIN EXCLUSIVE", nil, nil, nil) == SQLITE_OK)

        let folder = directory.url
        let list = try await makeServer().executeToolCall(name: "list_folders", arguments: [:])
        #expect(await texts(try makeServer(accounts: { try OlderNotesStore.accountNames(in: folder, except: $0) }), "list_folders") == [list, """
            Notes can have accounts that are not in the store that this server reads, and it could not be checked: \
            SQL step failed (code 5): database is locked
            """])
    }

    private static let olderTables = [
        "CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER, Z_NAME VARCHAR)",
        "INSERT INTO Z_PRIMARYKEY VALUES (2, 'EWSAccount'), (3, 'IMAPAccount'), (4, 'LocalAccount')",
        """
        CREATE TABLE ZACCOUNT (Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, ZENABLED INTEGER, ZACCOUNTDESCRIPTION VARCHAR,
            ZFULLNAME VARCHAR, ZEMAILADDRESS VARCHAR, ZDIDCHOOSETOMIGRATE INTEGER, ZPARENTACACCOUNTIDENTIFIER VARCHAR)
        """,
    ]

    // spectra-scenario: notes-store-reading / Accounts are outside the store / account that both stores have
    @Test func `An account that the store has too is not named, whatever its name is`() async throws {
        let older = directory.url.appendingPathComponent("NotesV7.storedata")
        let folder = directory.url
        let server = try await makeServer(accounts: { try OlderNotesStore.accountNames(in: folder, except: $0) })
        // The store has the account ACCT-1 with the name Home.
        try run(Self.olderTables + [
            "INSERT INTO ZACCOUNT VALUES (1, 3, 1, 'Home (mail)', NULL, NULL, 0, 'acct-1'), (2, 3, 1, 'Moved', NULL, NULL, 1, NULL)",
        ], in: older)
        #expect(await texts(server, "list_folders").count == 1)
        try run(["INSERT INTO ZACCOUNT VALUES (3, 2, 1, 'Office', NULL, NULL, 0, 'ACCT-2'), (4, 2, 1, 'Home', NULL, NULL, NULL, 'ACCT-3')"], in: older)
        #expect(await texts(server, "list_folders").last?.hasSuffix(": Home, Office.") == true)
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / which accounts are left out
    @Test func `An account is left out only for its mark or for an identifier that the store has`() throws {
        let older = directory.url.appendingPathComponent("NotesV7.storedata")
        try run(Self.olderTables, in: older)
        for inStore in [[], [""], ["ACCT-1"], ["", "acct-1"]] as [Set<String>] {
            for identifier in [nil, "", "ACCT-1", "ACCT-2"] as [String?] {
                for mark in [nil, 0, 1] as [Int?] {
                    let values = "\(mark.map(String.init) ?? "NULL"), \(identifier.map { "'\($0)'" } ?? "NULL")"
                    try run(["DELETE FROM ZACCOUNT", "INSERT INTO ZACCOUNT VALUES (1, 3, 1, 'Home', NULL, NULL, \(values))"], in: older)
                    let leftOut = mark == 1 || identifier == "ACCT-1" && inStore.contains { $0.uppercased() == "ACCT-1" }
                    let names = try OlderNotesStore.accountNames(in: directory.url, except: inStore)
                    #expect(names == (leftOut ? [] : ["Home"]), "mark and identifier \(values), in the store \(inStore)")
                }
            }
        }
    }

    // spectra-scenario: notes-store-reading / Accounts are outside the store / accounts of the older store
    @Test func `The accounts of the newest older store are read, without the local one`() throws {
        #expect(try OlderNotesStore.accountNames(in: directory.url.appendingPathComponent("none"), except: []) == [])
        #expect(try OlderNotesStore.accountNames(in: directory.url, except: []) == [])

        let columns = "Z_PK, Z_ENT, ZENABLED, ZACCOUNTDESCRIPTION, ZFULLNAME, ZEMAILADDRESS"
        try run(Self.olderTables + ["INSERT INTO ZACCOUNT (\(columns)) VALUES (1, 2, 1, 'Old', NULL, NULL)"], in: directory.url.appendingPathComponent("NotesV7.storedata"))
        try run(Self.olderTables + ["""
            INSERT INTO ZACCOUNT (\(columns)) VALUES (1, 3, 1, NULL, 'me@example.com', 'other@example.com'), (2, 2, 1, 'Office', 'Me', NULL),
                (3, 4, 1, 'On My Mac', NULL, NULL), (4, 3, 0, 'Turned off', NULL, NULL), (5, 3, 1, '', NULL, 'third@example.com'),
                (6, 3, NULL, NULL, NULL, NULL)
            """], in: directory.url.appendingPathComponent("NotesV10.storedata"))
        #expect(try OlderNotesStore.accountNames(in: directory.url, except: []) == ["(unnamed)", "Office", "me@example.com", "third@example.com"])

        try Data("no database at all, but long enough to be looked at".utf8).write(to: directory.url.appendingPathComponent("NotesV11.storedata"))
        #expect(throws: NotesSQLiteError.self) { try OlderNotesStore.accountNames(in: directory.url, except: []) }
    }
}
