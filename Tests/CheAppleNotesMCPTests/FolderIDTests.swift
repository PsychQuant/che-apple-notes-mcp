import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// The tools that take the id of a folder. `list_folders` gives the UUID of the
/// store, which Notes does not know.
@Suite struct FolderIDTests {
    private let directory: TemporaryDirectory
    private let notes = FakeNotes()

    init() throws {
        directory = try TemporaryDirectory()
    }

    private func makeServer(storeUUID: String? = "STORE-1", twoWithOneID: Bool = false) async throws -> CheAppleNotesMCPServer {
        _ = try TestStore.makeReader(in: directory, storeUUID: storeUUID)
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        var statements = [
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER",
            "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER"
        ]
        if twoWithOneID {
            statements.append("INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZNAME) VALUES (7, 14, 'ACCT-7', 'Work')")
            statements.append("INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE2, ZOWNER) VALUES (8, 15, 'FOLDER-4', 'Archive', 7)")
        }
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        for sql in statements { try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK) }
        return await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url), notes: notes)
    }

    private static let tools = [("update_folder", "rename folder"), ("delete_folder", "delete folder"), ("prepare_share_folder", "share folder")]

    private func call(_ tool: String, _ id: String, on server: CheAppleNotesMCPServer) async throws -> String {
        var arguments: [String: Value] = ["id": .string(id)]
        if tool == "update_folder" { arguments["title"] = "Old things" }
        return try await server.executeToolCall(name: tool, arguments: arguments)
    }

    // spectra-scenario: notes-store-reading / Folder is named by an id / id from the list
    @Test(arguments: tools)
    func `The id that list_folders gives reaches Notes in the form that Notes knows`(tool: String, write: String) async throws {
        let server = try await makeServer()
        let answer = try await server.executeToolCall(name: "list_folders", arguments: [:])
        let folders = try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [[String: Any]])
        let id = try #require(folders.first { $0["title"] as? String == "Archive" }?["id"] as? String)
        #expect(try await call(tool, id, on: server).contains(id))
        #expect(notes.writes == ["\(write) \(TestStore.archiveID)"])
    }

    // spectra-scenario: notes-store-reading / Folder is named by an id / id in the form of Notes
    @Test(arguments: tools, [TestStore.archiveID, "x-coredata://OTHER/IMAPFolder/p7"])
    func `An id in the form of Notes is handed over as it is`(tool: (String, String), id: String) async throws {
        notes.folders["x-coredata://OTHER/IMAPFolder/p7"] = "Mail"
        for server in [try await makeServer(), await CheAppleNotesMCPServer(sqlite: nil, notes: notes)] {
            notes.folders[id] = "Archive"
            _ = try await call(tool.0, id, on: server)
        }
        #expect(notes.writes == ["\(tool.1) \(id)", "\(tool.1) \(id)"])
    }

    // spectra-scenario: notes-store-reading / Id does not tell the folder / id that no folder or two folders have
    // spectra-scenario: apple-notes-sharing-workflow / Tool reports error when folder cannot be focused
    @Test(arguments: tools)
    func `An id that no folder or two folders have reaches nothing`(tool: String, write: String) async throws {
        let server = try await makeServer(twoWithOneID: true)
        for (id, text) in [
            ("FOLDER-9", "folder not found: no folder has the id FOLDER-9"), ("NOTE-3", "folder not found: no folder has the id NOTE-3"),
            ("FOLDER-4", "2 folders have the id FOLDER-4. Nothing was done.")
        ] {
            let error = await #expect(throws: NotesServerError.self) { _ = try await call(tool, id, on: server) }
            let message = error?.errorDescription ?? ""
            #expect(message.hasPrefix(text), "\(message)")
            if id == "FOLDER-4" {
                #expect(message.contains("x-coredata://STORE-1/ICFolder/p4 (account \"Home\")"), "\(message)")
                #expect(message.contains("x-coredata://STORE-1/ICFolder/p8 (account \"Work\")"), "\(message)")
            }
        }
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: notes-store-reading / Id does not tell the folder / two folders in a store without a UUID
    @Test(arguments: tools)
    func `Two folders with one id are refused also when the store does not tell its own UUID`(tool: String, write: String) async throws {
        let server = try await makeServer(storeUUID: nil, twoWithOneID: true)
        let error = await #expect(throws: NotesServerError.self) { _ = try await call(tool, "FOLDER-4", on: server) }
        #expect(error?.errorDescription == """
            2 folders have the id FOLDER-4, in the accounts "Home" and "Work". Nothing was done. \
            The store does not tell its own id, so there is no other id to give for them.
            """)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: notes-store-reading / Id does not tell the folder / server without the store
    @Test(arguments: tools)
    func `Without the store such an id is refused with the Full Disk Access message`(tool: String, write: String) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let error = await #expect(throws: NotesServerError.self) { _ = try await call(tool, "FOLDER-4", on: server) }
        #expect(error?.errorDescription?.contains("Full Disk Access") == true)
        #expect(notes.writes.isEmpty)
    }

    @Test func `The id is handed over as it is when the store does not tell its own UUID`() async throws {
        let server = try await makeServer(storeUUID: nil)
        await #expect(throws: (any Error).self) { _ = try await call("delete_folder", "FOLDER-4", on: server) }
        #expect(notes.writes == ["delete folder FOLDER-4"])
    }
}
