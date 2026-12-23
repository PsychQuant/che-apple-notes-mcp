import Foundation
import MCP
import Testing
@testable import CheAppleNotesMCP

/// Runs the scripts of `update_note` and `create_note`. A script object takes the
/// place of the note. It takes the new body, or is the new note, and answers the
/// next request with an error.
private final class NotesThatStop: FakeNotes {
    /// The error after the first change; nil for a script that ends well.
    var stopsWith: Int?

    private func run(_ script: String, on note: StoredNote) throws -> StoredNote {
        let stop = stopsWith.map { "error \"Can't get object.\" number \($0)" } ?? ""
        let source = """
        script store
            property body : \(AppleScriptEscape.quote(note.body))
            property name : \(AppleScriptEscape.quote(note.title))
            on writeBody(t)
                set my body to t
                set AppleScript's text item delimiters to {"<div>", "</div>"}
                set my name to text item 2 of t
            end writeBody
            on writeName(t)
                \(stop)
                set my name to t
            end writeName
            on readID()
                \(stop)
                return "id"
            end readID
        end script
        try
        \(script.replacingOccurrences(of: "tell application \"Notes\"", with: "tell store"))
        on error m number e
            return {body of store, name of store, m, e as string}
        end try
        return {body of store, name of store}
        """
        let result = try NotesController().runReturningList(source)
        try #require(result.count >= 2)
        if result.count == 4, let number = Int(result[3]) {
            failure = .executionFailed(number: number, message: result[2])
        }
        return StoredNote(title: result[1], body: result[0], folderID: note.folderID)
    }

    private var failure: NotesController.ControllerError?

    private func answer(_ id: String) throws -> String {
        defer { failure = nil }
        if let failure { throw failure }
        return id
    }

    override func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String {
        let script = NoteScriptBuilder.updateNote(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML)
            .replacingOccurrences(of: "set n to note id \"\(id)\"", with: "set n to store")
            .replacingOccurrences(of: "set body of n to (.*)", with: "store's writeBody($1)", options: .regularExpression)
            .replacingOccurrences(of: "set name of n to (.*)", with: "store's writeName($1)", options: .regularExpression)
            .replacingOccurrences(of: "return id of n", with: "")
        notes[id] = try run(script, on: try #require(notes[id]))
        return try answer(id)
    }

    override func restoreNote(id: String, title: String, bodyHTML: String?) throws {
        _ = try updateNote(id: id, newTitle: title, newBodyHTML: bodyHTML)
    }

    override func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String {
        let id = try super.createNote(title: title, bodyHTML: bodyHTML, folder: folder, account: account)
        let script = NoteScriptBuilder.createNote(title: title, bodyHTML: bodyHTML, folderName: folder, account: account)
            .replacingOccurrences(of: "make new note with .*", with: "store", options: .regularExpression)
            .replacingOccurrences(of: "return id of n", with: "store's readID()")
        _ = try run(script, on: try #require(notes[id]))
        return try answer(id)
    }
}

/// A write can stop after a part of it was done.
@Suite struct PartialWriteTests {
    private let notes = NotesThatStop()

    private func failure(_ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value]) async throws -> String {
        let error = await #expect(throws: (any Error).self) {
            _ = try await server.executeToolCall(name: tool, arguments: arguments)
        }
        return try #require(error).localizedDescription
    }

    private func undo(_ server: CheAppleNotesMCPServer) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: "undo", arguments: [:])
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    // spectra-scenario: note-undo / Write ends in an error / stops between the body and the title
    @Test(arguments: [-1712, -1728], [true, false])
    func `An update that stops after the body gives the old content back`(number: Int, keepsUndoHistory: Bool) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: keepsUndoHistory)
        _ = try await server.executeToolCall(name: "create_note", arguments: ["title": "Older"])
        notes.stopsWith = number
        let text = try await failure(server, "update_note", ["id": .string(TestStore.noteID), "body_html": "<div>bread</div>"])
        #expect(notes.notes[TestStore.noteID]?.body == "<div>bread</div>")
        #expect(notes.notes[TestStore.noteID]?.title == "bread")
        #expect(text.contains("\(number)"))
        #expect(text.contains("may have been made"))
        #expect(text.contains("\"captured_title\" : \"Groceries\""))
        #expect(text.contains("milk"))

        guard keepsUndoHistory else { return }
        let after = notes.notes
        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == false)
        #expect(answer["captured_title"] as? String == "Groceries")
        #expect(answer["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
        #expect(notes.notes == after)
    }

    // spectra-scenario: note-undo / Undo meets an error / undo stops between the body and the title
    @Test func `An undo that stops after the body can be called again`() async throws {
        notes.notes[TestStore.noteID]?.title = "Shopping list"
        let before = notes.notes
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: ["id": .string(TestStore.noteID), "body_html": "<div>bread</div>"]
        )
        notes.stopsWith = -1728
        _ = try await failure(server, "undo", [:])
        #expect(notes.notes[TestStore.noteID]?.title == "Groceries")

        notes.stopsWith = nil
        #expect(try await undo(server)["undone"] as? Bool == true)
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Write ends in an error / new note without an id
    @Test(arguments: [
        ("create_note", ["title": "New"]),
        ("create_notes_batch", ["notes": [["title": "New"]]]),
    ] as [(String, [String: Value])], [-1712, -1728])
    func `A create that stops after the note was made is not passed over`(
        write: (tool: String, arguments: [String: Value]), number: Int
    ) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "create_note", arguments: ["title": "Older"])
        notes.stopsWith = number
        let text = try await failure(server, write.tool, write.arguments)
        #expect(text.contains("may have been"))
        let after = notes.notes
        #expect(try await undo(server)["undone"] as? Bool == false)
        #expect(notes.notes == after)
    }
}
