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

    private static let note = Value.string(TestStore.noteID)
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
    @Test(arguments: [true, false])
    func `The old title and body come with the error`(keepsUndoHistory: Bool) async throws {
        let server = await makeServer(keepsUndoHistory: keepsUndoHistory)
        let old = ["captured_title": "Groceries", "captured_body_html": "<div>Groceries</div><div>milk</div>"]

        notes.answersLate = true
        let text = try await failure(server, "update_note", ["id": Self.note, "body_html": "<div>bread</div>"])
        #expect(try details(of: text) == old)

        guard keepsUndoHistory else { return }
        let undone = try await call(server, "undo")
        #expect(undone["captured_title"] as? String == old["captured_title"])
        #expect(undone["captured_body_html"] as? String == old["captured_body_html"])
    }

    // spectra-scenario: note-undo / Write ends in an error / nothing to write to
    @Test(arguments: writes)
    func `A write to nothing leaves no step`(tool: String, arguments: [String: Value]) async throws {
        let server = await makeServer()
        _ = try await call(server, "create_note", ["title": "Older"])

        notes.writeError = FakeNotes.noSuchObject
        let text = try await failure(server, tool, arguments)
        notes.writeError = nil
        #expect(!text.contains("may have been"))
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 1)
    }

    @Test func `The title of a locked note comes with the error`() async throws {
        notes.notes[TestStore.noteID]?.locked = true
        let server = await makeServer()
        notes.writeError = FakeNotes.timedOut
        let text = try await failure(server, "update_note", ["id": Self.note, "title": "New"])
        #expect(try details(of: text) == ["captured_title": "Groceries"])
    }
}
