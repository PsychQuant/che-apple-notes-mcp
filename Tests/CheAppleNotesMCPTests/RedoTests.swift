import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// `redo` is a write of its own: the `undo` after it restores what the note was
/// like just before the `redo`.
@Suite struct RedoTests {
    private static let writes: [(tool: String, arguments: [String: Value])] = [
        ("update_note", ["title": "New"]),
        ("update_note", ["body_html": "<div>bread</div>"]),
        ("update_note", ["title": "New", "body_html": "<div>bread</div>"]),
        ("delete_note", [:]),
        ("move_note", ["folder": "Archive"]),
    ]
    private static let workID = "x-coredata://STORE-1/ICFolder/p20"
    private static let edited = FakeNotes.StoredNote(title: "Edited", body: "<div>edited</div>", folderID: workID)

    private let notes = FakeNotes()

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: arguments)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    /// A server on which the write was made and undone, so that `redo` makes it again.
    private func serverWithRedo(of tool: String, _ arguments: [String: Value]) async throws -> CheAppleNotesMCPServer {
        notes.folders[Self.workID] = "Work"
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, tool, arguments.merging(["id": .string(TestStore.noteID)]) { $1 })
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        return server
    }

    // spectra-scenario: note-undo / Redo is undone / note was changed before the redo
    @Test(arguments: writes)
    func `Undo of a redo keeps a change made before the redo`(tool: String, arguments: [String: Value]) async throws {
        let server = try await serverWithRedo(of: tool, arguments)
        notes.notes[TestStore.noteID] = Self.edited

        let redone = try await call(server, "redo")
        #expect(redone["redone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID] != Self.edited)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID] == Self.edited)
    }

    // spectra-scenario: note-undo / Redo is undone / note is gone after the redo of a delete
    @Test func `A note that is made again after a redo has the changed text`() async throws {
        let server = try await serverWithRedo(of: "delete_note", [:])
        notes.notes[TestStore.noteID] = Self.edited
        _ = try await call(server, "redo")
        notes.notes[TestStore.noteID] = nil

        let newID = try #require(try await call(server, "undo")["restored_as"] as? String)
        #expect(notes.notes[newID] == Self.edited)
    }

    // spectra-scenario: note-undo / Redo is undone / two changes are done again
    @Test func `A redo leaves the later steps to redo`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        for title in ["One", "Two"] {
            _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": .string(title)])
        }
        for _ in 1...2 { _ = try await call(server, "undo") }

        var titles: [String?] = []
        for tool in ["redo", "redo", "undo", "undo"] {
            _ = try await call(server, tool)
            titles.append(notes.notes[TestStore.noteID]?.title)
        }
        #expect(titles == ["One", "Two", "One", "Groceries"])
    }

    // spectra-scenario: note-undo / Redo would lose what the note is like / state before a redo is not known
    @Test(arguments: writes)
    func `A redo does nothing when Notes cannot be asked first`(tool: String, arguments: [String: Value]) async throws {
        let server = try await serverWithRedo(of: tool, arguments)
        notes.notes[TestStore.noteID] = Self.edited
        let writes = notes.writes
        notes.readError = FakeNotes.timedOut
        await #expect(throws: NotesController.ControllerError.self) { _ = try await call(server, "redo") }
        notes.readError = nil
        try await expectNothingRedone(on: server, after: writes)
    }

    // spectra-scenario: note-undo / Redo would lose what the note is like / note was locked, or its folder is not known
    @Test(arguments: [(writes[1], true), (writes[2], true), (writes[3], false), (writes[4], false)])
    func `A redo that undo could not revert is refused`(
        write: (tool: String, arguments: [String: Value]), isLocked: Bool
    ) async throws {
        let server = try await serverWithRedo(of: write.tool, write.arguments)
        notes.notes[TestStore.noteID] = Self.edited
        notes.notes[TestStore.noteID]?.locked = isLocked
        notes.hidesFolder = !isLocked
        let writes = notes.writes
        let answer = try await call(server, "redo")
        #expect(answer["redone"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("Nothing was changed") == true)
        notes.notes[TestStore.noteID]?.locked = false
        try await expectNothingRedone(on: server, after: writes)
    }

    private func expectNothingRedone(on server: CheAppleNotesMCPServer, after writes: [String]) async throws {
        #expect(notes.writes == writes)
        #expect(notes.notes[TestStore.noteID] == Self.edited)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 0)
        #expect(history["redo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Content of a locked note is not captured / note was locked before a redo
    @Test func `The redo of a delete says that a locked note has a limited undo`() async throws {
        let server = try await serverWithRedo(of: "delete_note", [:])
        notes.notes[TestStore.noteID]?.locked = true
        let redone = try await call(server, "redo")
        #expect(redone["redone"] as? Bool == true)
        #expect((redone["undo_limit"] as? String)?.contains("Recently Deleted") == true)
    }
}
