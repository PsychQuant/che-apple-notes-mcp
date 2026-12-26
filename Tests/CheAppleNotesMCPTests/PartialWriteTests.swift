import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Runs the scripts of `update_note` and `create_note`, and those with which
/// `undo` moves a note back or makes it again. A script object takes the place of
/// the note. It takes the new body, or is the new or the moved note, and answers
/// the next request with an error.
private final class NotesThatStop: FakeNotes, @unchecked Sendable {
    /// The error after the first change; nil for a script that ends well.
    var stopsWith: Int?
    /// Notes answers every write with -1728 and changes nothing.
    var refusesWrites = false
    /// Notes does every write, but does not tell the id of the note.
    var hidesID = false

    private func run(_ script: String, on note: StoredNote) throws -> StoredNote {
        let stop = stopsWith.map { "error \"Can't get object.\" number \($0)" } ?? ""
        let refusal = refusesWrites ? "error \"Can't get object.\" number -1728" : ""
        let noID = hidesID ? "error \"Can't get object.\" number -1728" : stop
        let source = """
        script store
            property body : \(AppleScriptEscape.quote(note.body))
            property name : \(AppleScriptEscape.quote(note.title))
            on writeBody(t)
                \(refusal)
                set my body to t
                set AppleScript's text item delimiters to {"<div>", "</div>"}
                set my name to text item 2 of t
            end writeBody
            on writeName(t)
                \(refusal)
                \(stop)
                set my name to t
            end writeName
            on makeNote()
                \(refusal)
                return me
            end makeNote
            on readID()
                \(noID)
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
            .replacingOccurrences(of: "return id of n", with: "store's readID()")
            .replacingOccurrences(of: "return \"\(id)\"", with: "")
        notes[id] = try run(script, on: try #require(notes[id]))
        return try answer(id)
    }

    override func restoreNote(id: String, title: String, bodyHTML: String?) throws {
        _ = try updateNote(id: id, newTitle: title, newBodyHTML: bodyHTML)
    }

    override func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String {
        let script = NoteScriptBuilder.createNote(title: title, bodyHTML: bodyHTML, folderName: folder, account: account)
            .replacingOccurrences(of: "make new note with .*", with: "store's makeNote()", options: .regularExpression)
            .replacingOccurrences(of: "return id of n", with: "store's readID()")
        _ = try run(script, on: StoredNote(title: title, body: bodyHTML, folderID: TestStore.inboxID))
        guard !refusesWrites else { return try answer("") }
        return try answer(super.createNote(title: title, bodyHTML: bodyHTML, folder: folder, account: account))
    }

    override func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String {
        let script = NoteScriptBuilder.recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
            .replacingOccurrences(of: "make new note with .*", with: "store's makeNote()", options: .regularExpression)
            .replacingOccurrences(of: "set name of n to (.*)", with: "store's writeName($1)", options: .regularExpression)
            .replacingOccurrences(of: "return id of n", with: "store's readID()")
        _ = try run(script, on: StoredNote(title: "Groceries", body: bodyHTML, folderID: folderID))
        guard !refusesWrites else { return try answer("") }
        return try answer(super.recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID))
    }

    override func moveNote(id: String, toFolderID: String) throws {
        try super.moveNote(id: id, toFolderID: toFolderID)
        let script = NoteScriptBuilder.moveNote(id: id, toFolderID: toFolderID)
            .replacingOccurrences(of: "move note id .*", with: "", options: .regularExpression)
            .replacingOccurrences(of: "return id of note id .*", with: "store's readID()", options: .regularExpression)
            .replacingOccurrences(of: "return \"moved\"", with: "")
        _ = try run(script, on: try #require(notes[id]))
        _ = try answer(id)
    }
}

/// Notes says that a note is gone, and is not asked for the new one.
private final class NotesThatRefuseANewNote: FakeNotes, @unchecked Sendable {
    var refusesWith: NotesController.ControllerError?
    override func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String {
        if let refusesWith { throw refusesWith }
        return try super.recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
    }
}

/// Notes makes a note again and answers with an empty text.
private final class NotesThatGiveNoID: FakeNotes, @unchecked Sendable {
    override func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String {
        try NotesController { _ in NSAppleEventDescriptor(string: "") }
            .recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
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
    @Test(arguments: [-1712, -1728, -600, -1743], [true, false])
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

    // spectra-scenario: note-undo / Write ends in an error / title alone, and Notes does not tell the id
    @Test(arguments: ["New", "Groceries"])
    func `An update of the title and its undo do not need the id from Notes`(title: String) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let before = notes.notes
        notes.hidesID = true
        _ = try await server.executeToolCall(name: "update_note", arguments: ["id": .string(TestStore.noteID), "title": .string(title)])
        #expect(notes.notes[TestStore.noteID]?.title == title)
        #expect(try await undo(server)["undone"] as? Bool == true)
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Write ends in an error / new note without an id
    @Test(arguments: [
        ("create_note", ["title": "New"]),
        ("create_notes_batch", ["notes": [["title": "New"]]]),
    ] as [(String, [String: Value])], [-1712, -1728, -600, -1743])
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

    // spectra-scenario: note-undo / Write ends in an error / new note with an empty id
    @Test(arguments: [
        ("create_note", ["title": "New"]),
        ("create_notes_batch", ["notes": [["title": "New"]]]),
    ] as [(String, [String: Value])])
    func `An empty id of a new note does not get into the history`(tool: String, arguments: [String: Value]) async throws {
        let notes = NotesController { _ in NSAppleEventDescriptor(string: "") }
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let text = try await failure(server, tool, arguments)
        #expect(text.contains("Notes did not give the id of the new note"))
        #expect(text.contains("may have been"))
        #expect(!(try await server.executeToolCall(name: "undo_history", arguments: [:])).contains("error"), "Notes gave none")
        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("error") == false)
    }

    // spectra-scenario: note-undo / Undo meets an error / new note that Notes was not asked for
    @Test(arguments: [
        (.executionFailed(number: -1743, message: "No."), "-1743"), (.executionFailed(number: -600, message: "No."), "-600"),
        (.notCompiled("Expected end of line."), "Expected end of line."),
    ] as [(NotesController.ControllerError, String)])
    func `An undo that Notes did not get can be called again`(error: NotesController.ControllerError, reason: String) async throws {
        let notes = NotesThatRefuseANewNote()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "delete_note", arguments: ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil

        notes.refusesWith = error
        let text = try await failure(server, "undo", [:])
        #expect(text.contains(reason))
        #expect(!text.contains("may have been"))
        notes.refusesWith = nil
        #expect(try await undo(server)["undone"] as? Bool == true)
        #expect(notes.notes.count == 1)
    }

    // spectra-scenario: note-undo / Undo meets an error / note is made again with an empty id
    @Test func `An empty id of a note that is made again leaves the other steps as they are`() async throws {
        let notes = NotesThatGiveNoID()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "update_note", arguments: ["id": .string(TestStore.noteID), "title": "New"])
        _ = try await server.executeToolCall(name: "delete_note", arguments: ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil

        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("it is not known whether it was made") == true)
        #expect((answer["reason"] as? String)?.contains("error") == false)
        #expect(try await undo(server)["operation"] as? String == "updated note \(TestStore.noteID)")
    }

    // spectra-scenario: note-undo / Write ends in an error / nothing to write to
    @Test(arguments: [
        ("update_note", ["id": .string(TestStore.noteID), "title": "New", "body_html": "<div>bread</div>"]),
        ("update_note", ["id": .string(TestStore.noteID), "title": "New"]),
        ("update_note", ["id": .string(TestStore.noteID), "body_html": "<div>bread</div>"]),
        ("create_note", ["title": "New"]),
        ("create_notes_batch", ["notes": [["title": "New"]]]),
    ] as [(String, [String: Value])])
    func `A script whose first write is refused leaves no step`(tool: String, arguments: [String: Value]) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "create_note", arguments: ["title": "Older"])
        let before = notes.notes
        notes.refusesWrites = true
        let text = try await failure(server, tool, arguments)
        #expect(text.contains("AppleScript error -1728"))
        #expect(!text.contains("may have been"))
        #expect(notes.notes == before)
        #expect(try await undo(server)["operation"] as? String == "created note x-coredata://STORE-1/ICNote/p101")
    }

    // spectra-scenario: note-undo / Undo meets an error / undo is refused before it changes anything
    @Test(arguments: [["title": "New"], ["body_html": "<div>bread</div>"]] as [[String: Value]])
    func `An undo whose first write is refused gives the old content back`(changes: [String: Value]) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: changes.merging(["id": .string(TestStore.noteID)]) { $1 }
        )
        notes.refusesWrites = true
        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == false)
        #expect(answer["captured_title"] as? String == "Groceries")
        #expect(answer["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
        #expect(try await undo(server)["reason"] as? String == "stack empty")
    }

    // spectra-scenario: note-undo / Undo meets an error / new note stops the undo
    @Test(arguments: [-1712, -1728, -609], ["Groceries", "Shopping list"])
    func `An undo that stops after it made the note again makes no second one`(number: Int, title: String) async throws {
        let body = "<div>Groceries</div><div>milk</div>"
        notes.notes[TestStore.noteID]?.title = title
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: "delete_note", arguments: ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil

        notes.stopsWith = number
        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("AppleScript error") == true)
        #expect((answer["reason"] as? String)?.contains("\(number)") == true)
        #expect(answer["captured_title"] as? String == title)
        #expect(answer["captured_body_html"] as? String == body)

        notes.stopsWith = nil
        #expect(try await undo(server)["reason"] as? String == "stack empty")
        #expect(notes.notes.values.map(\.body) == [body])
    }

    // spectra-scenario: note-undo / Undo meets an error / moved note is not found under its old id
    @Test(arguments: [("move_note", ["folder": "Archive"]), ("delete_note", [:])] as [(String, [String: Value])])
    func `An undo that moved the note does not need its id from Notes`(tool: String, arguments: [String: Value]) async throws {
        let before = notes.notes
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(name: tool, arguments: arguments.merging(["id": .string(TestStore.noteID)]) { $1 })
        notes.hidesID = true
        let answer = try await undo(server)
        #expect(answer["undone"] as? Bool == true)
        #expect(answer["restored_as"] == nil)
        #expect(notes.notes == before)
    }
}
