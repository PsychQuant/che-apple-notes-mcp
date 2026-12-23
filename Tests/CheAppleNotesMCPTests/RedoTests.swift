import Foundation
import MCP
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
        #expect(redone["undo_available"] as? Bool == true)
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

    // spectra-scenario: note-undo / Earlier state is not captured / capture fails before a redo
    @Test(arguments: [writes[0], writes[2], writes[4]])
    func `Redo and undo say when the state before the redo was not captured`(
        tool: String, arguments: [String: Value]
    ) async throws {
        let server = try await serverWithRedo(of: tool, arguments)
        notes.notes[TestStore.noteID] = Self.edited
        notes.readError = FakeNotes.timedOut
        let redone = try await call(server, "redo")
        notes.readError = nil
        #expect(redone["redone"] as? Bool == true)
        #expect(redone["undo_available"] as? Bool == false)
        #expect((redone["undo_unavailable_reason"] as? String)?.isEmpty == false)
        let after = notes.notes
        #expect(after[TestStore.noteID] != Self.edited)

        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(notes.notes == after)
    }

    // spectra-scenario: note-undo / Content of a locked note is not captured / note was locked before a redo
    @Test func `The redo of a delete says that a locked note has a limited undo`() async throws {
        let server = try await serverWithRedo(of: "delete_note", [:])
        notes.notes[TestStore.noteID]?.locked = true
        let redone = try await call(server, "redo")
        #expect(redone["undo_available"] as? Bool == true)
        #expect((redone["undo_limit"] as? String)?.contains("Recently Deleted") == true)
    }
}
