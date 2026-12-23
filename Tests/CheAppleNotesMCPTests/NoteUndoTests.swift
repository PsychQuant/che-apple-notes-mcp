import Foundation
import MCP
import Testing
@testable import CheAppleNotesMCP

/// Examples of `openspec/specs/note-undo/spec.md`, run through
/// `executeToolCall` against a small SQLite store and a stand-in for Notes.
@Suite struct NoteUndoTests {
    private let notes = FakeNotes()
    private let directory: TemporaryDirectory

    init() throws { directory = try TemporaryDirectory() }

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ args: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: args)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    /// The id exactly as `list_notes` prints it.
    private func listedID(_ server: CheAppleNotesMCPServer) async throws -> String {
        let text = try await server.executeToolCall(name: "list_notes", arguments: [:])
        let rows = try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]])
        try #require(rows.count == 1)
        return try #require(rows[0]["id"] as? String)
    }

    private func makeServer() async throws -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: notes)
    }

    // MARK: - Ids

    // spectra-scenario: note-undo / Id from a list is used for a write / accepted forms
    @Test func `The id from list_notes reaches Notes in store form`() async throws {
        let server = try await makeServer()
        let id = try await listedID(server)
        _ = try await call(server, "delete_note", ["id": .string(id)])
        #expect(notes.writes == ["delete \(TestStore.noteID)"])
    }

    // spectra-scenario: note-undo / Id from a list is used for a write / accepted forms
    @Test(arguments: ["NOTE-3", "x-coredata://ACCT-1/ICNote/p3", TestStore.noteID])
    func `Other forms of the same note become the store form`(id: String) async throws {
        _ = try await call(try await makeServer(), "delete_note", ["id": .string(id)])
        #expect(notes.writes == ["delete \(TestStore.noteID)"])
    }

    // spectra-scenario: note-undo / Id from a list is used for a write / accepted forms
    @Test(arguments: ["x-coredata://OTHER/ICNote/p3", "x-coredata://OTHER/IMAPNote/p3", "X-COREDATA://STORE-1/ICNote/p3"])
    func `Other ids are handed on unchanged`(id: String) async throws {
        let server = try await makeServer()
        await #expect(throws: NotesController.ControllerError.self) {
            try await server.executeToolCall(name: "delete_note", arguments: ["id": .string(id)])
        }
        #expect(notes.writes == ["delete \(id)"])
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
    }

    // spectra-scenario: note-undo / Id from a list is used for a write / batch tools
    @Test func `Batch tools hand each note over once`() async throws {
        let ids: Value = .array([.string("NOTE-3"), .string("x-coredata://ACCT-1/ICNote/p3")])
        let server = try await makeServer()
        let moved = try await call(server, "move_notes_batch", ["ids": ids, "folder": .string("Archive")])
        let deleted = try await call(server, "delete_notes_batch", ["ids": ids])
        let id = TestStore.noteID
        #expect(notes.writes == ["move \(id)", "delete \(id)"])
        #expect(moved["moved_count"] as? Int == 1)
        #expect(deleted["deleted_count"] as? Int == 1)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Id from a list is used for a write / letter case
    @Test func `Ids that differ only in letter case are one note`() async throws {
        let ids = [TestStore.noteID, "x-coredata://store-1/icnote/p3", "x-coredata://STORE-1/ICNote/P3"]
        let server = try await makeServer()
        let deleted = try await call(server, "delete_notes_batch", ["ids": .array(ids.map { .string($0) })])
        #expect(notes.writes == ["delete \(TestStore.noteID)"])
        #expect(deleted["deleted_count"] as? Int == 1)
    }

    // spectra-scenario: note-undo / Id that cannot name a note / characters that no id has
    @Test(arguments: [
        "x-coredata://STORE-1/ICNote/p3\0", "\u{FEFF}x-coredata://STORE-1/ICNote/p3", "x-coredata://STORE-1/ICFolder\0/p2"
    ])
    func `An id with a character that no id has is rejected`(id: String) async throws {
        let server = try await makeServer()
        let error = await #expect(throws: NotesServerError.self) {
            try await server.executeToolCall(
                name: "delete_notes_batch", arguments: ["ids": .array([.string(TestStore.noteID), .string(id)])]
            )
        }
        #expect("\(try #require(error))".contains("character"))
        #expect(notes.writes.isEmpty)
    }

    /// `apple-notes-sharing-workflow` asks for the id that was given.
    @Test func `Sharing translates the id and answers with the given one`() async throws {
        let answer = try await call(try await makeServer(), "prepare_share_note", ["id": .string("NOTE-3")])
        #expect(notes.writes == ["share \(TestStore.noteID)"])
        #expect(answer["id"] as? String == "NOTE-3")
    }

    // spectra-scenario: note-undo / Id that cannot name a note / rejected ids
    @Test(arguments: [
        "x-coredata://STORE-1/ICFolder/p2", "x-coredata://STORE-1/ICFolder/p2/", "x-coredata://STORE-1/ICFolder/p2?x",
        "x-coredata://STORE-1/icfolder/p2",
        "x-coredata://STORE-1/ICAccount/p1", "NO-SUCH-NOTE"
    ])
    func `Ids that cannot name a note are rejected`(id: String) async throws {
        let server = try await makeServer()
        await #expect(throws: NotesServerError.self) {
            try await server.executeToolCall(name: "delete_note", arguments: ["id": .string(id)])
        }
        #expect(notes.writes.isEmpty)
    }

    @Test func `A UUID needs the store`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let error = await #expect(throws: NotesServerError.self) {
            try await server.executeToolCall(name: "delete_note", arguments: ["id": .string("NOTE-3")])
        }
        #expect(error?.errorDescription?.contains("requires Full Disk Access") == true)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: note-undo / Note is read by its list id / get_note by list id
    @Test func `get_note answers from the store for a listed id`() async throws {
        let server = try await makeServer()
        let id = try await listedID(server)
        let note = try await call(server, "get_note", ["id": .string(id)])
        #expect(note["uuid"] as? String == "NOTE-3")
        #expect(note["source"] == nil)
    }

    @Test func `A store without metadata still opens and lists the UUID`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory, storeUUID: nil), notes: notes)
        #expect(try await listedID(server) == "NOTE-3")
    }

    // MARK: - Delete

    // spectra-scenario: note-undo / Delete is undone / delete by list id and undo
    @Test func `Undo puts a deleted note back`() async throws {
        let server = try await makeServer()
        let before = notes.notes
        let id = try await listedID(server)

        let deleted = try await call(server, "delete_note", ["id": .string(id)])
        #expect(deleted["undo_available"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == true)
        #expect(undone["restored_as"] == nil)
        let restored = try #require(notes.notes[TestStore.noteID])
        #expect(restored.title == "Groceries")
        #expect(restored.body == "<div>Groceries</div><div>milk</div>")
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Delete is undone / note was removed from Recently Deleted
    @Test func `Undo makes a copy when the note is gone`() async throws {
        let server = try await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == true)
        let newID = try #require(undone["restored_as"] as? String)
        #expect(notes.notes == [newID: .init(
            title: "Groceries", body: "<div>Groceries</div><div>milk</div>", folderID: TestStore.inboxID
        )])
    }

    // MARK: - Update

    // spectra-scenario: note-undo / Update is undone / title and body
    @Test func `Undo restores title and body`() async throws {
        let server = try await makeServer()
        let before = notes.notes
        let updated = try await call(server, "update_note", [
            "id": .string(TestStore.noteID), "title": .string("Changed"), "body_html": .string("<div>other</div>")
        ])
        #expect(updated["undo_available"] as? Bool == true)
        #expect(notes.notes != before)

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == true)
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Update is undone / title was changed after an update of the body
    @Test func `Undo of a body change restores the title too`() async throws {
        let server = try await makeServer()
        let before = notes.notes
        _ = try await call(server, "update_note", [
            "id": .string(TestStore.noteID), "body_html": .string("<div>other</div>")
        ])
        notes.notes[TestStore.noteID]?.title = "Renamed"

        _ = try await call(server, "undo")
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Update is undone / title only
    @Test func `Undo of a title change does not write the body`() async throws {
        let server = try await makeServer()
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": .string("Changed")])
        #expect(notes.notes[TestStore.noteID]?.title == "Changed")

        _ = try await call(server, "undo")
        #expect(notes.notes[TestStore.noteID]?.title == "Groceries")
        #expect(notes.bodyWrites == 0)
    }

    // spectra-scenario: note-undo / Update is undone / body is null
    @Test func `A null body is not written`() async throws {
        _ = try await call(try await makeServer(), "update_note", [
            "id": .string(TestStore.noteID), "title": .string("Changed"), "body_text": .null, "body_html": .null
        ])
        #expect(notes.notes[TestStore.noteID]?.title == "Changed")
        #expect(notes.bodyWrites == 0)
    }

    // spectra-scenario: note-undo / Update is undone / nothing to change
    @Test(arguments: [[:], ["title": Value.null]])
    func `An update that gives nothing is rejected`(arguments: [String: Value]) async throws {
        let server = try await makeServer()
        await #expect(throws: NotesServerError.self) {
            try await server.executeToolCall(
                name: "update_note", arguments: arguments.merging(["id": .string(TestStore.noteID)]) { $1 }
            )
        }
        #expect(notes.writes.isEmpty)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 0)
    }

    @Test func `A title that differs from the first line is restored after a body change`() async throws {
        notes.notes[TestStore.noteID]?.title = "Renamed"
        let server = try await makeServer()
        let before = notes.notes
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "body_html": .string("<div>x</div>")])
        _ = try await call(server, "undo")
        #expect(notes.notes == before)
    }

    // MARK: - Move

    // spectra-scenario: note-undo / Move is undone / move and undo
    @Test func `Undo moves a note back by folder id`() async throws {
        let server = try await makeServer()
        let moved = try await call(server, "move_note", ["id": .string("NOTE-3"), "folder": .string("Archive")])
        #expect(moved["undo_available"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.archiveID)

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == true)
        #expect(notes.writes.last == "move \(TestStore.noteID) to \(TestStore.inboxID)")
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
    }

    // MARK: - Not captured

    private static let writeCalls: [(tool: String, args: [String: Value])] = [
        ("delete_note", ["id": .string(TestStore.noteID)]),
        ("update_note", ["id": .string(TestStore.noteID), "title": .string("Changed")]),
        ("move_note", ["id": .string(TestStore.noteID), "folder": .string("Archive")])
    ]

    // spectra-scenario: note-undo / Earlier state is not captured / capture fails
    @Test(arguments: 0..<3)
    func `Tools and undo say when the earlier state was not captured`(index: Int) async throws {
        let (tool, args) = Self.writeCalls[index]
        notes.readError = NotesController.ControllerError.executionFailed(number: -1712, message: "timed out")
        let server = try await makeServer()

        let result = try await call(server, tool, args)
        #expect(result["undo_available"] as? Bool == false)
        #expect((result["undo_unavailable_reason"] as? String)?.isEmpty == false)
        #expect(notes.writes.count == 1)

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == false)
        #expect((undone["reason"] as? String)?.isEmpty == false)
        #expect(notes.writes.count == 1)
    }

    // spectra-scenario: note-undo / Earlier state is not captured / older operation stays reachable
    @Test func `An operation without a captured state does not block older ones`() async throws {
        let other = "x-coredata://STORE-1/ICNote/p5"
        notes.notes[other] = .init(title: "Other", body: "<div>Other</div>", folderID: TestStore.inboxID)
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": .string("Changed")])
        notes.readError = FakeNotes.noSuchObject
        _ = try await call(server, "delete_note", ["id": .string(other)])
        notes.readError = nil

        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.title == "Groceries")
    }

    // spectra-scenario: note-undo / Content of a locked note is not captured / locked note
    @Test func `A locked note is deleted with a limited undo`() async throws {
        notes.notes[TestStore.noteID]?.locked = true
        let server = try await makeServer()
        let deleted = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(deleted["undo_available"] as? Bool == true)
        #expect((deleted["undo_limit"] as? String)?.contains("Recently Deleted") == true)

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
    }

    @Test func `A locked note that is gone cannot be recreated`() async throws {
        notes.notes[TestStore.noteID]?.locked = true
        let server = try await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil

        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(notes.notes.isEmpty)
    }

    @Test func `A body change of a locked note has no undo`() async throws {
        notes.notes[TestStore.noteID]?.locked = true
        let server = try await makeServer()
        let updated = try await call(server, "update_note", [
            "id": .string(TestStore.noteID), "body_html": .string("<div>x</div>")
        ])
        #expect(updated["undo_available"] as? Bool == false)
    }

    // MARK: - Failing undo

    // spectra-scenario: note-undo / Undo meets an error / Notes does not answer in time
    @Test func `An undo that failed can be tried again`() async throws {
        let server = try await makeServer()
        _ = try await call(server, "move_note", ["id": .string(TestStore.noteID), "folder": .string("Archive")])
        notes.writeError = NotesController.ControllerError.executionFailed(number: -1712, message: "timed out")
        await #expect(throws: NotesController.ControllerError.self) {
            try await server.executeToolCall(name: "undo", arguments: [:])
        }
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 1)
        #expect(history["redo_depth"] as? Int == 0)

        notes.writeError = nil
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
        #expect(try await call(server, "undo_history")["redo_depth"] as? Int == 1)
    }

    // spectra-scenario: note-undo / Undo meets an error / folder no longer exists
    @Test func `An undo that can never work is reported and removed`() async throws {
        let server = try await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.folders[TestStore.inboxID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == false)
        #expect((undone["reason"] as? String)?.isEmpty == false)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 0)
        #expect(history["redo_depth"] as? Int == 0)
        #expect(notes.notes.count == 1)
    }
}
