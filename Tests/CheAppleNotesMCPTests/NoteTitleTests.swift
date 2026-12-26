import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Runs the script of `update_note`, also for `redo`. A script object takes the
/// place of the note and does what Notes did when it was tried on macOS 27.4:
/// writing the body makes its first line the title, and writing the title
/// leaves the body alone.
private final class NotesWithTitles: FakeNotes, @unchecked Sendable {
    /// How often a script wrote the title by itself.
    private(set) var titleWrites = 0

    override func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String {
        let script = NoteScriptBuilder.updateNote(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML)
            .replacingOccurrences(of: "tell application \"Notes\"", with: "tell store")
            .replacingOccurrences(of: "set n to note id \"\(id)\"", with: "set n to store")
            .replacingOccurrences(of: "set body of n to (.*)", with: "store's writeBody($1)", options: .regularExpression)
            .replacingOccurrences(of: "set name of n to (.*)", with: "store's writeName($1)", options: .regularExpression)
            .replacingOccurrences(of: "return \"\(id)\"", with: "return {body of n, name of n, (writes of n) as string}")
        let old = try #require(notes[id])
        let store = """
        script store
            property body : \(AppleScriptEscape.quote(old.body))
            property name : \(AppleScriptEscape.quote(old.title))
            property writes : 0
            on writeBody(t)
                set my body to t
                set AppleScript's text item delimiters to {"<div>", "</div>"}
                set my name to text item 2 of t
            end writeBody
            on writeName(t)
                set my name to t
                set my writes to (my writes) + 1
            end writeName
        end script

        """
        let result = try NotesController().runReturningList(store + script)
        try #require(result.count == 3)
        notes[id]?.body = result[0]
        notes[id]?.title = result[1]
        titleWrites += try #require(Int(result[2]))
        return id
    }
}

@Suite struct NoteTitleTests {
    private let notes = NotesWithTitles()
    private var note: FakeNotes.StoredNote? { notes.notes[TestStore.noteID] }

    private func update(_ changes: [String: Value], then steps: String...) async throws -> [FakeNotes.StoredNote?] {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: changes.merging(["id": .string(TestStore.noteID)]) { $1 }
        )
        var states = [note]
        for step in steps {
            _ = try await server.executeToolCall(name: step, arguments: [:])
            states.append(note)
        }
        return states
    }

    // spectra-scenario: note-undo / Body is replaced / new title and new body
    @Test func anUpdateWithTitleAndBodyGivesTheNoteThatTitleAndThatBody() async throws {
        let before = try #require(note)
        let states = try await update(
            ["title": "Shopping", "body_html": "<div>bread</div><div>butter</div>"], then: "undo", "redo"
        )
        let updated = FakeNotes.StoredNote(title: "Shopping", body: "<div>bread</div><div>butter</div>", folderID: before.folderID)
        #expect(states == [updated, before, updated])
    }

    // spectra-scenario: note-undo / Body is replaced / new body only
    @Test func anUpdateOfTheBodyAloneKeepsTheTitle() async throws {
        let before = try #require(note)
        let states = try await update(["body_html": "<div>bread</div><div>butter</div>"], then: "undo", "redo")
        let updated = FakeNotes.StoredNote(title: "Groceries", body: "<div>bread</div><div>butter</div>", folderID: before.folderID)
        #expect(states == [updated, before, updated])
    }

    // spectra-scenario: note-undo / Body is replaced / title changed before redo
    @Test func redoOfABodyKeepsTheTitleThatTheNoteHasNow() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: ["id": .string(TestStore.noteID), "body_html": "<div>bread</div>"]
        )
        _ = try await server.executeToolCall(name: "undo", arguments: [:])
        notes.notes[TestStore.noteID]?.title = "Edited"
        _ = try await server.executeToolCall(name: "redo", arguments: [:])
        #expect(note?.title == "Edited")
        #expect(note?.body == "<div>bread</div>")
    }

    @Test func anUpdateOfTheTitleAloneKeepsTheBody() async throws {
        let before = try #require(note)
        let states = try await update(["title": "Shopping"])
        #expect(states == [.init(title: "Shopping", body: before.body, folderID: before.folderID)])
    }

    @Test(arguments: [["title": "bread", "body_html": "<div>bread</div>"], ["body_html": "<div>Groceries</div><div>bread</div>"]] as [[String: Value]])
    func aTitleThatIsTheFirstLineIsNotWrittenAgain(changes: [String: Value]) async throws {
        _ = try await update(changes)
        #expect(notes.titleWrites == 0)
    }
}
