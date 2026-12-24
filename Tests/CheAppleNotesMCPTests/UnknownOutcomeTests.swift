import Foundation
import MCP
import Testing
@testable import CheAppleNotesMCP

/// Notes can answer a write with an error, or too late, after it made the change.
@Suite struct UnknownOutcomeTests {
    private let notes = FakeNotes()

    private func makeServer(keepsUndoHistory: Bool = true) async -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: keepsUndoHistory)
    }

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: arguments)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    /// The text of the error that the call ends with.
    private func failure(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]
    ) async throws -> String {
        let error = await #expect(throws: (any Error).self) {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
        return try #require(error).localizedDescription
    }

    /// The JSON object after the first line of an error.
    private func details(of text: String) throws -> [String: String] {
        let json = text.split(separator: "\n", maxSplits: 1).last ?? ""
        return try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: String])
    }

    /// The content that an answer of `undo` carries.
    private func captured(in answer: [String: Any]) -> [String: String] {
        answer.filter { $0.key.hasPrefix("captured_") }.compactMapValues { $0 as? String }
    }

    private static let note = Value.string(TestStore.noteID)
    private static let old = ["captured_title": "Groceries", "captured_body_html": "<div>Groceries</div><div>milk</div>"]
    static let writes: [(String, [String: Value])] = [
        ("update_note", ["id": note, "title": "New", "body_html": "<div>bread</div>"]),
        ("update_note", ["id": note, "title": "New"]),
        ("delete_note", ["id": note]),
        ("move_note", ["id": note, "folder": "Archive"]),
        ("create_note", ["title": "New", "body_text": "x"]),
        ("create_notes_batch", ["notes": [["title": "New", "body_text": "x"]]]),
    ]

    // spectra-scenario: note-undo / Write ends in an error / answer comes too late
    @Test(arguments: writes)
    func `Undo does not pass over a write whose answer came too late`(tool: String, arguments: [String: Value]) async throws {
        let server = await makeServer()
        let older = try #require(try await call(server, "create_note", ["title": "Older"])["id"] as? String)

        notes.answersLate = true
        let text = try await failure(server, tool, arguments)
        notes.answersLate = false
        #expect(text.contains("AppleScript error -1712"))
        #expect(text.contains("may have been"))
        let after = notes.notes

        let first = try await call(server, "undo")
        #expect(first["undone"] as? Bool == false)
        #expect((first["reason"] as? String)?.contains("not known") == true)
        #expect(notes.notes == after)

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[older]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Write ends in an error / old title and body
    @Test(arguments: [
        ("update_note", ["id": note, "body_html": "<div>bread</div>"]),
        ("delete_note", ["id": note]),
    ] as [(String, [String: Value])], [true, false])
    func `The old title and body come with the error`(
        write: (tool: String, arguments: [String: Value]), keepsUndoHistory: Bool
    ) async throws {
        let server = await makeServer(keepsUndoHistory: keepsUndoHistory)
        notes.answersLate = true
        let text = try await failure(server, write.tool, write.arguments)
        #expect(try details(of: text) == Self.old)

        guard keepsUndoHistory else { return }
        #expect(captured(in: try await call(server, "undo")) == Self.old)
    }

    // spectra-scenario: note-undo / Write ends in an error / delete that cannot be undone
    @Test(arguments: [true, false])
    func `The content of a note that is deleted for good comes with the error`(folderIsKnown: Bool) async throws {
        if folderIsKnown { notes.notes[TestStore.noteID]?.folderID = FakeNotes.trashID }
        notes.hidesFolder = !folderIsKnown
        let server = await makeServer()

        notes.answersLate = true
        #expect(try details(of: try await failure(server, "delete_note", ["id": Self.note])) == Self.old)
        #expect(captured(in: try await call(server, "undo")) == Self.old)
    }

    // spectra-scenario: note-undo / Write ends in an error / redo after an edit
    @Test(arguments: writes.prefix(4))
    func `A redo whose answer came too late is not passed over`(tool: String, arguments: [String: Value]) async throws {
        let server = await makeServer()
        let older = try #require(try await call(server, "create_note", ["title": "Older"])["id"] as? String)
        _ = try await call(server, tool, arguments)
        _ = try await call(server, "undo")
        notes.notes[TestStore.noteID]?.title = "Edited"
        notes.notes[TestStore.noteID]?.body = "<div>edited</div>"

        notes.answersLate = true
        let text = try await failure(server, "redo")
        notes.answersLate = false
        #expect(text.contains("may have been"))
        let after = notes.notes

        let first = try await call(server, "undo")
        #expect(first["undone"] as? Bool == false)
        #expect(notes.notes == after)
        if tool != "move_note" {
            let edited = ["captured_title": "Edited", "captured_body_html": "<div>edited</div>"]
            #expect(try details(of: text) == edited)
            #expect(captured(in: first) == edited)
        }
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[older]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Write ends in an error / nothing to write to
    // spectra-scenario: note-undo / Write ends in an error / Notes is not asked
    @Test(arguments: writes, [
        .executionFailed(number: -1728, message: "No."), .executionFailed(number: -1743, message: "No."),
        .executionFailed(number: -600, message: "No."), .notCompiled("No."),
    ] as [NotesController.ControllerError])
    func `A write to nothing, or one that Notes did not get, leaves no step`(
        write: (tool: String, arguments: [String: Value]), error: NotesController.ControllerError
    ) async throws {
        let server = await makeServer()
        _ = try await call(server, "create_note", ["title": "Older"])

        notes.writeError = error
        let text = try await failure(server, write.tool, write.arguments)
        notes.writeError = nil
        #expect(!text.contains("may have been"))
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 1)
    }

    // Without the two writes that make notes: `redo` of a create is refused before Notes is asked.
    // spectra-scenario: note-undo / Redo meets an error / redo that Notes did not get
    @Test(arguments: writes.prefix(4), [
        .executionFailed(number: -1728, message: "No."), .executionFailed(number: -1743, message: "No."),
        .executionFailed(number: -600, message: "No."), .notCompiled("No."),
    ] as [NotesController.ControllerError])
    func `A redo to nothing, or one that Notes did not get, leaves no step`(
        write: (tool: String, arguments: [String: Value]), error: NotesController.ControllerError
    ) async throws {
        let server = await makeServer()
        let older = try #require(try await call(server, "create_note", ["title": "Older"])["id"] as? String)
        _ = try await call(server, write.tool, write.arguments)
        _ = try await call(server, "undo")
        let before = notes.notes

        notes.writeError = error
        let text = try await failure(server, "redo")
        notes.writeError = nil
        #expect(!text.contains("may have been"))
        #expect(notes.notes == before)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 1)
        #expect(history["redo_depth"] as? Int == 0)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[older]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Write ends in an error / failed write to a locked note
    @Test(arguments: [
        ("update_note", ["id": note, "title": "New"]),
        ("update_note", ["id": note, "title": "New", "body_text": "x"]),
        ("delete_note", ["id": note]),
    ] as [(String, [String: Value])])
    func `The title of a locked note comes with the error`(tool: String, arguments: [String: Value]) async throws {
        notes.notes[TestStore.noteID]?.locked = true
        let server = await makeServer()
        notes.writeError = FakeNotes.timedOut
        let text = try await failure(server, tool, arguments)
        #expect(try details(of: text) == ["captured_title": "Groceries"])
        #expect(captured(in: try await call(server, "undo")) == ["captured_title": "Groceries"])
    }

    // spectra-scenario: note-undo / Write ends in an error / read before the write fails too
    @Test(arguments: writes.prefix(4))
    func `A write is not passed over when the read before it failed too`(tool: String, arguments: [String: Value]) async throws {
        let server = await makeServer()
        let older = try #require(try await call(server, "create_note", ["title": "Older"])["id"] as? String)

        notes.readError = FakeNotes.timedOut
        notes.answersLate = true
        let text = try await failure(server, tool, arguments)
        notes.readError = nil
        notes.answersLate = false
        #expect(text.contains("-1712"))
        #expect(text.contains("may have been made"))
        #expect(!text.contains("captured_"))
        let after = notes.notes

        let first = try await call(server, "undo")
        #expect(first["undone"] as? Bool == false)
        #expect(captured(in: first).isEmpty)
        #expect(notes.notes == after)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[older]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Write ends in an error / Notes is not asked
    @Test func `A script that does not compile changed nothing`() throws {
        let error = try #require(throws: NotesController.ControllerError.self) { try NotesController().run("tell (") }
        #expect(error.localizedDescription.contains("did not compile"))
        #expect(!NotesController.mayHaveBeenDone(error))
    }

    // spectra-scenario: note-undo / Write ends in an error / nothing left to redo
    @Test func `Nothing is left to redo after a write whose outcome is not known`() async throws {
        let server = await makeServer()
        _ = try await call(server, "update_note", ["id": Self.note, "title": "New"])
        _ = try await call(server, "undo")

        notes.answersLate = true
        _ = try await failure(server, "create_note", ["title": "Other"])
        #expect(try await call(server, "undo_history")["redo_depth"] as? Int == 0)
    }

    @Test func `A move reads the note only for the undo history`() async throws {
        notes.readError = FakeNotes.timedOut
        let result = try await call(await makeServer(keepsUndoHistory: false), "move_note", ["id": Self.note, "folder": "Archive"])
        #expect((result["undo_unavailable_reason"] as? String)?.contains("--cli") == true)
        #expect(notes.reads == 0)
    }
}
