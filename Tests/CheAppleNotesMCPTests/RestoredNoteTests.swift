import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// `undo` of a delete makes the note again when it is gone for good. The new
/// note has another id, and the steps about the old one are about it.
@Suite struct RestoredNoteTests {
    private static let writes: [(tool: String, arguments: [String: Value])] = [
        ("update_note", ["title": "New"]),
        ("update_note", ["body_html": "<div>bread</div>"]),
        ("move_note", ["folder": "Archive"]),
    ]

    private let notes = FakeNotes()

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: arguments)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    /// Delete the note, remove it from Recently Deleted, and let `undo` make it again.
    private func makeAgain(_ id: String, on server: CheAppleNotesMCPServer) async throws -> String {
        _ = try await call(server, "delete_note", ["id": .string(id)])
        notes.notes[id] = nil
        let newID = try #require(try await call(server, "undo")["restored_as"] as? String)
        #expect(newID != id)
        return newID
    }

    // spectra-scenario: note-undo / Note is made again under a new id / delete is redone
    @Test func `Redo deletes the note that undo made`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let newID = try await makeAgain(TestStore.noteID, on: server)
        let restored = notes.notes

        let redone = try await call(server, "redo")
        #expect(redone["redone"] as? Bool == true)
        #expect(redone["operation"] as? String == "deleted note \(newID)")
        #expect(notes.notes[newID]?.folderID == FakeNotes.trashID)

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == true)
        #expect(undone["restored_as"] == nil)
        #expect(notes.notes == restored)
    }

    // spectra-scenario: note-undo / Note is made again under a new id / older change is undone
    @Test(arguments: writes)
    func `Undo reaches the older changes of the note`(tool: String, arguments: [String: Value]) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let before = notes.notes[TestStore.noteID]
        _ = try await call(server, tool, arguments.merging(["id": .string(TestStore.noteID)]) { $1 })
        let second = try await makeAgain(TestStore.noteID, on: server)
        let third = try await makeAgain(second, on: server)

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes == [third: try #require(before)])
    }

    // spectra-scenario: note-undo / Note is made again under a new id / created note is made again
    @Test func `Undo of a create deletes the note that was made again`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let other = notes.notes[TestStore.noteID]
        let created = try #require(try await call(server, "create_note", ["title": "List", "body_text": "eggs"])["id"] as? String)
        let newID = try await makeAgain(created, on: server)

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[newID]?.folderID == FakeNotes.trashID)
        #expect(notes.notes[TestStore.noteID] == other)
    }

    // spectra-scenario: note-undo / Note is made again under a new id / later change is redone
    @Test func `Redo reaches the later changes of the note`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": "New"])
        _ = try await call(server, "undo")
        notes.notes[TestStore.noteID] = nil
        let newID = try #require(try await call(server, "undo")["restored_as"] as? String)

        #expect(try await call(server, "redo")["redone"] as? Bool == true)
        #expect(try await call(server, "redo")["redone"] as? Bool == true)
        #expect(notes.notes[newID]?.folderID == FakeNotes.trashID)
        #expect(notes.notes[newID]?.title == "New")
    }

    // spectra-scenario: note-undo / Note is made again under a new id / redo fails
    @Test func `Undo after a failed redo does not make a second note`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": "New"])
        let newID = try await makeAgain(TestStore.noteID, on: server)

        notes.writeError = FakeNotes.timedOut
        await #expect(throws: (any Error).self) { _ = try await call(server, "redo") }
        notes.writeError = nil

        let unknown = try await call(server, "undo")
        #expect(unknown["undone"] as? Bool == false)
        #expect((unknown["operation"] as? String)?.contains(newID) == true)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes.keys.sorted() == [newID])
        #expect(notes.notes[newID]?.title == "Groceries")
    }

    // spectra-scenario: note-undo / Note is made again under a new id / step without an undo
    @Test func `A step that cannot be undone names the new note`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        notes.readError = FakeNotes.timedOut
        _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": "New"])
        notes.readError = nil
        notes.writeError = FakeNotes.timedOut
        await #expect(throws: (any Error).self) {
            _ = try await call(server, "update_note", ["id": .string(TestStore.noteID), "title": "Newer"])
        }
        notes.writeError = nil
        let newID = try await makeAgain(TestStore.noteID, on: server)

        for _ in 1...2 {
            let undone = try await call(server, "undo")
            #expect(undone["undone"] as? Bool == false)
            #expect((undone["operation"] as? String)?.hasPrefix("updated note \(newID) (") == true)
        }
    }
}
