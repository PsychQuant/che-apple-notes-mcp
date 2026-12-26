import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// `list_folders`, and `list_notes` with `folder`, on stores with and without
/// the column that marks hidden folders. macOS 27.4 does not have it (#12).
@Suite struct FolderListingTests {
    private let directory: TemporaryDirectory

    init() throws {
        directory = try TemporaryDirectory()
    }

    /// The folder store of `openspec/specs/notes-store-reading/spec.md`, made
    /// from the test store of the note-undo tests.
    private func makeServer(hiddenColumn: Bool = false, deletedFolders: Bool = false, sameName: Bool = false) async throws -> CheAppleNotesMCPServer {
        _ = try TestStore.makeReader(in: directory)
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        var statements = [
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER",
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER",
            "UPDATE ZICCLOUDSYNCINGOBJECT SET ZPARENT = 2, ZSERVERSHAREDATA = X'01' WHERE Z_PK = 4"
        ]
        if hiddenColumn {
            statements.append("ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZISHIDDENNOTECONTAINER INTEGER")
            statements.append("UPDATE ZICCLOUDSYNCINGOBJECT SET ZISHIDDENNOTECONTAINER = 1 WHERE Z_PK = 4")
        }
        if deletedFolders {
            statements.append("UPDATE ZICCLOUDSYNCINGOBJECT SET ZMARKEDFORDELETION = 0 WHERE Z_PK = 4")
            statements.append("""
                INSERT INTO ZICCLOUDSYNCINGOBJECT
                    (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE2, ZOWNER, ZSORTORDER, ZSERVERSHAREDATA, ZMARKEDFORDELETION)
                VALUES (5, 15, 'FOLDER-5', 'Inbox', 1, -1, NULL, 1), (6, 15, 'FOLDER-6', 'Old', 1, 0, X'01', 1)
                """)
        }
        if sameName {
            // `Inbox` again, inside `Archive` and in the account `Work`, and `inbox`, which is another name.
            statements.append("INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZNAME) VALUES (20, 14, 'ACCT-20', 'Work')")
            statements.append("""
                INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE2, ZOWNER, ZPARENT)
                VALUES (21, 15, 'FOLDER-21', 'Inbox', 1, 4), (22, 15, 'FOLDER-22', 'Inbox', 20, NULL), (23, 15, 'FOLDER-23', 'inbox', 1, NULL)
                """)
            statements.append("""
                INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE1, ZFOLDER, ZMODIFICATIONDATE1)
                VALUES (31, 12, 'NOTE-31', 'Inner', 21, 300), (32, 12, 'NOTE-32', 'Office', 22, 200), (33, 12, 'NOTE-33', 'Small', 23, 400)
                """)
        }
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        for sql in statements {
            try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK, "\(String(cString: sqlite3_errmsg(db)))")
        }
        return await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url))
    }

    /// The items of the answer, by title.
    private func call(
        _ tool: String, _ arguments: [String: Value] = [:], on server: CheAppleNotesMCPServer
    ) async throws -> [String: [String: Any]] {
        let answer = try await server.executeToolCall(name: tool, arguments: arguments)
        let items = try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [[String: Any]])
        return Dictionary(uniqueKeysWithValues: items.map { ($0["title"] as? String ?? "", $0) })
    }

    // spectra-scenario: notes-store-reading / Store does not have the column / folders without the column
    @Test func listFoldersWorksWithoutTheHiddenColumn() async throws {
        let folders = try await call("list_folders", on: makeServer())
        #expect(Set(folders.keys) == ["Inbox", "Archive"])
        #expect(folders["Archive"]?["parent_pk"] as? Int == 2)
        for folder in folders.values {
            #expect(folder["account_name"] as? String == "Home")
            #expect(folder["is_hidden"] as? Bool == false)
        }
    }

    // spectra-scenario: notes-store-reading / Store does not have the column / shared filter without the column
    @Test(arguments: [(true, "Archive"), (false, "Inbox")])
    func sharedFilterWorksWithoutTheHiddenColumn(shared: Bool, title: String) async throws {
        let folders = try await call("list_folders", ["shared": .bool(shared)], on: makeServer())
        #expect(Array(folders.keys) == [title])
    }

    // spectra-scenario: notes-store-reading / Store does not have the column / notes of a named folder without the column
    @Test(arguments: [("Inbox", ["Groceries"]), ("Archive", [])])
    func listNotesFindsTheFolderWithoutTheHiddenColumn(folder: String, titles: [String]) async throws {
        let notes = try await call("list_notes", ["folder": .string(folder)], on: makeServer())
        #expect(Array(notes.keys) == titles)
    }

    // spectra-scenario: notes-store-reading / No folder has the name / folder name that matches no folder
    @Test(arguments: [false, true])
    func listNotesRefusesAFolderNameThatMatchesNoFolder(hiddenColumn: Bool) async throws {
        let server = try await makeServer(hiddenColumn: hiddenColumn)
        try await expectRefusal(["folder": "Inbx"], "There is no folder named \"Inbx\".", on: server)
    }

    // spectra-scenario: notes-store-reading / No folder has the name / folder name in another account
    @Test func listNotesRefusesAFolderNameThatTheAccountDoesNotHave() async throws {
        try await expectRefusal(
            ["folder": "Inbox", "account": "Work"], "There is no folder named \"Inbox\" in the account \"Work\".",
            on: makeServer()
        )
    }

    // spectra-scenario: notes-store-reading / Filter is not text / filter that is not text
    @Test(arguments: ["folder", "folder_id", "account"], [["Inbx"], [2024], ["name": "Inbx"]] as [Value])
    func listNotesRefusesAFilterThatIsNotText(name: String, value: Value) async throws {
        try await expectRefusal([name: value], "\(name) is not text. Nothing was done.", on: makeServer())
    }

    // spectra-scenario: notes-store-reading / Folder is given by name and by id / folder and folder_id together
    @Test(arguments: [("FOLDER-2", "Archive", ["Groceries"]), ("FOLDER-2", "Inbx", ["Groceries"]), ("FOLDER-4", "Inbox", [])])
    func listNotesTakesTheFolderIDBeforeTheName(id: String, folder: String, titles: [String]) async throws {
        let notes = try await call("list_notes", ["folder_id": .string(id), "folder": .string(folder)], on: makeServer())
        #expect(Array(notes.keys) == titles)
    }

    /// `list_notes` with these arguments answers with this error, not with notes.
    private func expectRefusal(
        _ arguments: [String: Value], _ message: String, on server: CheAppleNotesMCPServer
    ) async throws {
        let error = await #expect(throws: NotesServerError.self) {
            _ = try await server.executeToolCall(name: "list_notes", arguments: arguments)
        }
        #expect(error?.errorDescription == message)
    }

    // spectra-scenario: notes-store-reading / Several folders have the name / same name in three places
    @Test(arguments: [
        (["folder": "Inbox"], ["Groceries", "Inner", "Office"]), (["folder": "Inbox", "account": "Home"], ["Groceries", "Inner"]),
        (["folder": "Inbox", "account": "Work"], ["Office"]), (["folder": "Inbox", "limit": 2], ["Inner", "Office"]),
        (["folder": "Inbox", "folder_id": "FOLDER-22"], ["Office"])
    ] as [([String: Value], Set<String>)])
    func listNotesHasTheNotesOfEveryFolderWithTheName(arguments: [String: Value], titles: Set<String>) async throws {
        let notes = try await call("list_notes", arguments, on: makeServer(sameName: true))
        #expect(Set(notes.keys) == titles)
    }

    // spectra-scenario: notes-store-reading / Several folders have the name / call without a folder and without the store
    @Test func listNotesWithoutTheStoreReadsTheFoldersNamedNotes() async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "list_notes", arguments: [:])
        _ = try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox"])
        #expect(notes.listingScripts == ["Notes", "Inbox"].map {
            NoteScriptBuilder.listNotesInFolder(folderName: $0, account: nil, limit: nil)
        })
    }

    // The text of the script is compared in NoteScriptBuilderTests.
    // spectra-scenario: notes-store-reading / Several folders have the name / script without the store
    @Test func listNotesWithoutTheStoreHandsAccountAndLimitToTheScript() async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox"])
        _ = try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox", "account": "Home"])
        _ = try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox", "limit": 2])
        #expect(notes.listingScripts == [
            NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: nil, limit: nil),
            NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: "Home", limit: nil),
            NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: nil, limit: 2)
        ])
    }

    // spectra-scenario: notes-store-reading / Several folders have the name / answer tells the account
    @Test func listNotesTellsTheAccountOfEachNote() async throws {
        let notes = try await call("list_notes", ["folder": "Inbox"], on: makeServer(sameName: true))
        #expect(notes["Office"]?["account"] as? String == "Work")
        #expect(notes["Inner"]?["account"] as? String == "Home")
    }

    // spectra-scenario: notes-store-reading / Store has a deleted folder / deleted folders are not listed
    @Test(arguments: [false, true])
    func listFoldersLeavesDeletedFoldersOut(hiddenColumn: Bool) async throws {
        let server = try await makeServer(hiddenColumn: hiddenColumn, deletedFolders: true)
        let calls: [([String: Value], Set<String>)] = [
            ([:], ["FOLDER-2", "FOLDER-4"]), (["shared": true], ["FOLDER-4"]), (["shared": false], ["FOLDER-2"])
        ]
        for (arguments, expected) in calls {
            let answer = try await server.executeToolCall(name: "list_folders", arguments: arguments)
            let folders = try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [[String: Any]])
            #expect(Set(folders.compactMap { $0["id"] as? String }) == expected, "\(arguments)")
        }
    }

    // spectra-scenario: notes-store-reading / Store has a deleted folder / deleted folder with the name of an existing one
    @Test func listNotesFindsTheFolderBehindADeletedOneWithItsName() async throws {
        let notes = try await call("list_notes", ["folder": "Inbox"], on: makeServer(deletedFolders: true))
        #expect(Array(notes.keys) == ["Groceries"])
    }

    // spectra-scenario: notes-store-reading / Store has a deleted folder / name of a deleted folder
    @Test func listNotesRefusesTheNameOfADeletedFolder() async throws {
        try await expectRefusal(["folder": "Old"], "There is no folder named \"Old\".", on: makeServer(deletedFolders: true))
    }

    // spectra-scenario: notes-store-reading / Store has the column / hidden folder with the column
    @Test func listFoldersReportsAHiddenFolder() async throws {
        let folders = try await call("list_folders", on: makeServer(hiddenColumn: true))
        #expect(folders["Archive"]?["is_hidden"] as? Bool == true)
        #expect(folders["Inbox"]?["is_hidden"] as? Bool == false)
    }
}
