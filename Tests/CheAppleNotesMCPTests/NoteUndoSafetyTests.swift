import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// The SDK handles every request in a task of its own, so calls can overlap.
private struct ConcurrentClient: @unchecked Sendable {
    let server: CheAppleNotesMCPServer

    func call(_ tool: String, _ args: [String: Value] = [:]) async throws -> String {
        try await server.executeToolCall(name: tool, arguments: args)
    }
}

/// Examples of `openspec/specs/note-undo/spec.md` about calls that overlap,
/// notes that are already in Recently Deleted, and writes that undo can revert
/// only in part.
@Suite struct NoteUndoSafetyTests {
    private let notes = FakeNotes()
    private let directory: TemporaryDirectory

    init() throws { directory = try TemporaryDirectory() }

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ args: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: args)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    private func makeServer(keepsUndoHistory: Bool = true) async -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: keepsUndoHistory)
    }

    private func update(_ server: CheAppleNotesMCPServer, _ changes: [String: Value]) async throws -> [String: Any] {
        try await call(server, "update_note", changes.merging(["id": .string(TestStore.noteID)]) { $1 })
    }

    // MARK: - Calls that overlap

    // spectra-scenario: note-undo / Calls overlap / two undo calls at once
    @Test func `Two undo calls at once revert two operations`() async throws {
        let server = await makeServer()
        let before = notes.notes
        _ = try await update(server, ["title": .string("Changed")])
        _ = try await call(server, "move_note", ["id": .string(TestStore.noteID), "folder": .string("Archive")])
        notes.writeDelay = 0.1

        let client = ConcurrentClient(server: server)
        async let first = client.call("undo")
        async let second = client.call("undo")
        let answers = try await [first, second]

        #expect(answers.allSatisfy { $0.contains("\"undone\" : true") })
        #expect(answers[0] != answers[1])
        #expect(notes.notes == before)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Calls overlap / write during an undo
    @Test func `A write during an undo keeps its own place in the history`() async throws {
        let server = await makeServer()
        _ = try await call(server, "move_note", ["id": .string(TestStore.noteID), "folder": .string("Archive")])
        notes.writeDelay = 0.5

        let client = ConcurrentClient(server: server)
        async let undo = client.call("undo")
        try await Task.sleep(for: .milliseconds(100))
        async let create = client.call("create_note", ["title": .string("New"), "body_text": .string("x")])
        _ = try await [undo, create]
        while try await call(server, "undo_history")["undo_depth"] as? Int != 0 {
            _ = try await call(server, "undo")
        }

        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
        let created = notes.notes.filter { $0.key != TestStore.noteID }
        #expect(created.map(\.value.folderID) == [FakeNotes.trashID])
    }

    // MARK: - Ids

    // spectra-scenario: note-undo / Share metadata is read by a list id / share metadata by list id
    @Test func `get_share_metadata takes the id of a listed note`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: notes)
        let list = try await server.executeToolCall(name: "list_notes", arguments: [:])
        let rows = try #require(try JSONSerialization.jsonObject(with: Data(list.utf8)) as? [[String: Any]])
        let id = try #require(rows.first?["id"] as? String)

        let metadata = try await call(server, "get_share_metadata", ["identifier": .string(id)])
        #expect(metadata["isShared"] as? Bool == true)
        let upperCase = try await call(server, "get_share_metadata", ["identifier": .string("X-COREDATA://STORE-1/ICNote/p3")])
        #expect(upperCase["isShared"] as? Bool == true)
        await #expect(throws: NotesServerError.self) {
            try await server.executeToolCall(
                name: "get_share_metadata", arguments: ["identifier": .string("x-coredata://OTHER/ICNote/p3")]
            )
        }
    }

    // MARK: - Create

    // spectra-scenario: note-undo / Create is undone / created note is already in Recently Deleted
    @Test func `Undo of a create leaves a note in Recently Deleted alone`() async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("New"), "body_text": .string("x")])
        let id = try #require(created["id"] as? String)
        _ = try await call(server, "delete_notes_batch", ["ids": .array([.string(id)])])
        let writes = notes.writes

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.writes == writes)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Create is undone / folder is not known
    @Test func `Undo of a create waits until Notes tells the folder`() async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("New"), "body_text": .string("x")])
        let id = try #require(created["id"] as? String)
        let writes = notes.writes
        notes.hidesFolder = true

        await #expect(throws: NotesController.ControllerError.self) { _ = try await call(server, "undo") }
        #expect(notes.writes == writes)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 1)

        notes.hidesFolder = false
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Create is undone / notes made by create_notes_batch
    @Test func `Undo of create_notes_batch takes one note at a time`() async throws {
        let server = await makeServer()
        let entry = { (title: String) in Value.object(["title": .string(title), "body_text": .string("x")]) }
        let created = try await call(server, "create_notes_batch", ["notes": .array([entry("One"), entry("Two")])])
        let ids = try #require(created["ids"] as? [String])
        let inTrash = { ids.filter { notes.notes[$0]?.folderID == FakeNotes.trashID } }

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(inTrash() == [ids[1]])
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(inTrash() == ids)
    }

    @Test func `A folder inside another one is not Recently Deleted, whatever its name`() async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("New"), "body_text": .string("x")])
        let id = try #require(created["id"] as? String)
        notes.notes[id]?.folderID = FakeNotes.nestedID

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)

        notes.notes[TestStore.noteID]?.folderID = FakeNotes.nestedID
        let deleted = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(deleted["undo_available"] as? Bool == true)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.nestedID)
    }

    // spectra-scenario: note-undo / Create is undone / refused redo
    @Test func `A refused redo leaves nothing to undo`() async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("New"), "body_text": .string("x")])
        let id = try #require(created["id"] as? String)
        _ = try await call(server, "move_note", ["id": .string(id), "folder": .string("Archive")])
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)

        #expect(try await call(server, "redo")["redone"] as? Bool == false)
        #expect(try await call(server, "redo")["redone"] as? Bool == false)
        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Redo meets an error / redo does not answer in time
    @Test func `A redo whose outcome is not known is not passed over`() async throws {
        let server = await makeServer()
        let before = notes.notes
        for title in ["One", "Two"] { _ = try await update(server, ["title": .string(title)]) }
        for _ in 1...2 { _ = try await call(server, "undo") }

        notes.writeError = FakeNotes.timedOut
        await #expect(throws: OutcomeUnknown.self) { _ = try await call(server, "redo") }
        notes.writeError = nil

        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 1)
        #expect(history["redo_depth"] as? Int == 0)
        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(notes.notes == before)
        try await expectEmptyHistory(server)
    }

    // MARK: - Redo of a delete

    /// The note is deleted and the delete is undone, so that `redo` would delete it again.
    private func undoDelete(_ server: CheAppleNotesMCPServer) async throws {
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
    }

    private func expectEmptyHistory(_ server: CheAppleNotesMCPServer) async throws {
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 0)
        #expect(history["redo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Delete is redone / note is back in its folder
    @Test func `Redo of a delete moves the note to Recently Deleted again`() async throws {
        let server = await makeServer()
        let before = notes.notes
        try await undoDelete(server)

        #expect(try await call(server, "redo")["redone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes == before)
    }

    // spectra-scenario: note-undo / Delete is redone / note was deleted again
    @Test func `Redo of a delete leaves a note in Recently Deleted alone`() async throws {
        let server = await makeServer()
        try await undoDelete(server)
        _ = try await call(server, "delete_notes_batch", ["ids": .array([.string(TestStore.noteID)])])
        let writes = notes.writes

        let redone = try await call(server, "redo")
        #expect(redone["redone"] as? Bool == false)
        #expect((redone["reason"] as? String)?.contains("already in Recently Deleted") == true)
        #expect(notes.writes == writes)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
        try await expectEmptyHistory(server)
    }

    // spectra-scenario: note-undo / Delete is redone / Notes does not tell the folder
    @Test func `Redo of a delete is refused when Notes does not tell the folder`() async throws {
        let server = await makeServer()
        try await undoDelete(server)
        let writes = notes.writes
        notes.hidesFolder = true

        let redone = try await call(server, "redo")
        #expect(redone["redone"] as? Bool == false)
        #expect((redone["reason"] as? String)?.contains("did not say which folder") == true)
        #expect(notes.writes == writes)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.inboxID)
        try await expectEmptyHistory(server)
    }

    // spectra-scenario: note-undo / Delete is redone / note was created and deleted
    @Test func `Redo after an undone create never deletes the note`() async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("New"), "body_text": .string("x")])
        let id = try #require(created["id"] as? String)
        _ = try await call(server, "delete_note", ["id": .string(id)])
        for _ in 1...2 { #expect(try await call(server, "undo")["undone"] as? Bool == true) }
        let writes = notes.writes

        for _ in 1...2 { #expect(try await call(server, "redo")["redone"] as? Bool == false) }
        #expect(notes.writes == writes)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    @Test func `Redo deletes a note in a folder inside another one that is named Recently Deleted`() async throws {
        let server = await makeServer()
        try await undoDelete(server)
        notes.notes[TestStore.noteID]?.folderID = FakeNotes.nestedID

        #expect(try await call(server, "redo")["redone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.nestedID)
    }

    /// The script that deletes looks again, so a wrong answer here would not be seen in what a tool does.
    @Test(arguments: [
        ("Recently Deleted", true, true), ("Recently Deleted", false, false), ("Recently Deleted", nil, nil),
        ("Inbox", true, false), ("Inbox", nil, false), ("", nil, nil),
    ] as [(String, Bool?, Bool?)])
    func `A note is in Recently Deleted only when Notes says what the folder is in`(folder: String, isTopLevel: Bool?, expected: Bool?) {
        let note = NotesController.ASNoteFull(
            title: "", bodyHTML: "", creationDate: nil, modificationDate: nil, folderName: folder, accountName: "", shared: false,
            folderID: "", locked: false, folderIsTopLevel: isTopLevel
        )
        #expect(note.isInRecentlyDeleted == expected)
    }

    enum LookResult: CaseIterable { case inRecentlyDeleted, lockedInRecentlyDeleted, folderNotTold, levelNotTold, readFails }

    /// The note is in Recently Deleted each time, so a delete that gets through loses it.
    @Test(arguments: LookResult.allCases)
    func `Redo of a delete that is not sure of the folder deletes nothing`(look: LookResult) async throws {
        let server = await makeServer()
        let created = try await call(server, "create_note", ["title": .string("Other"), "body_text": .string("x")])
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        _ = try await call(server, "update_note", ["id": .string(try #require(created["id"] as? String)), "title": .string("Later")])
        for _ in 1...2 { #expect(try await call(server, "undo")["undone"] as? Bool == true) }
        notes.notes[TestStore.noteID]?.folderID = FakeNotes.trashID
        let writes = notes.writes
        let deletesWithLook = notes.deletesWithLook

        switch look {
        case .inRecentlyDeleted: break
        case .lockedInRecentlyDeleted: notes.notes[TestStore.noteID]?.locked = true
        case .folderNotTold: notes.hidesFolder = true
        case .levelNotTold: notes.hidesLevel = true
        case .readFails: notes.readError = FakeNotes.timedOut
        }
        let before = notes.notes
        if look == .readFails {
            await #expect(throws: NotesController.ControllerError.self) { _ = try await call(server, "redo") }
        } else {
            #expect(try await call(server, "redo")["redone"] as? Bool == false)
        }

        #expect(notes.deletesWithLook == deletesWithLook, "the first look is enough, so Notes gets no script that deletes")
        #expect(notes.writes == writes)
        #expect(notes.notes == before)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 1)
        #expect(history["redo_depth"] as? Int == 0)
    }

    // MARK: - Limits of undo

    // spectra-scenario: note-undo / Undo could restore less than the caller expects / note is already in Recently Deleted
    @Test(arguments: [false, true])
    func `Deleting a note in Recently Deleted has no undo`(hidesFolderID: Bool) async throws {
        notes.notes[TestStore.noteID]?.folderID = FakeNotes.trashID
        notes.hidesFolderID = hidesFolderID
        let server = await makeServer()

        let deleted = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(deleted["deleted"] as? Bool == true)
        #expect(deleted["undo_available"] as? Bool == false)
        #expect((deleted["undo_unavailable_reason"] as? String)?.contains("permanent") == true)

        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(notes.notes.isEmpty)
    }

    // spectra-scenario: note-undo / Undo could restore less than the caller expects / attachments
    @Test func `Every answer that replaces a body speaks of attachments`() async throws {
        let server = await makeServer()
        let limit = { (answer: [String: Any]) in answer["undo_limit"] as? String }
        #expect(limit(try await update(server, ["title": .string("Changed")])) == nil)
        #expect(limit(try await call(server, "undo")) == nil)
        #expect(limit(try await call(server, "redo")) == nil)

        let updated = try await update(server, ["body_html": .string("<div>x</div>")])
        #expect(updated["undo_available"] as? Bool == true)
        #expect(limit(updated)?.contains("attachments") == true)
        #expect(limit(try await call(server, "undo")) == limit(updated))
        #expect(limit(try await call(server, "redo")) == limit(updated))
    }

    @Test func `A note that is made again speaks of attachments`() async throws {
        let server = await makeServer()
        #expect(try await call(server, "delete_note", ["id": .string(TestStore.noteID)])["undo_limit"] == nil)
        notes.notes[TestStore.noteID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["restored_as"] != nil)
        #expect((undone["undo_limit"] as? String)?.contains("attachments") == true)
    }

    // spectra-scenario: note-undo / Undo could restore less than the caller expects / one process per call
    @Test func `Without a history the tools do not promise an undo`() async throws {
        let server = await makeServer(keepsUndoHistory: false)
        let updated = try await update(server, ["title": .string("Changed")])
        #expect(notes.notes[TestStore.noteID]?.title == "Changed")
        #expect(updated["undo_available"] as? Bool == false)
        #expect((updated["undo_unavailable_reason"] as? String)?.contains("--cli") == true)
    }

    // MARK: - Undo that cannot work

    // spectra-scenario: note-undo / Undo meets an error / note and folder are gone
    @Test func `A body that cannot be put back is returned`() async throws {
        let server = await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil
        notes.folders[TestStore.inboxID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == false)
        #expect((undone["reason"] as? String)?.contains("no longer exists") == true)
        #expect(undone["captured_title"] as? String == "Groceries")
        #expect(undone["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
    }

    @Test func `A recovered note is not said to be in Recently Deleted`() async throws {
        let server = await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID]?.folderID = TestStore.archiveID
        notes.folders[TestStore.inboxID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == false)
        #expect((undone["reason"] as? String)?.contains("folder of the note no longer exists") == true)
        #expect((undone["reason"] as? String)?.contains("Recently Deleted") == false)
        #expect(notes.notes[TestStore.noteID]?.folderID == TestStore.archiveID)
    }

    @Test func `The old content is returned when an updated note is gone`() async throws {
        let server = await makeServer()
        _ = try await update(server, ["title": .string("Changed")])
        notes.notes[TestStore.noteID] = nil

        let undone = try await call(server, "undo")
        #expect(undone["undone"] as? Bool == false)
        #expect(undone["captured_title"] as? String == "Groceries")
        #expect(undone["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
    }

    // spectra-scenario: note-undo / Undo meets an error / new note does not answer in time
    @Test func `A note is not made twice when the answer comes too late`() async throws {
        let server = await makeServer()
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        notes.notes[TestStore.noteID] = nil
        notes.recreateError = FakeNotes.timedOut

        let first = try await call(server, "undo")
        let second = try await call(server, "undo")
        #expect(first["undone"] as? Bool == false)
        #expect(first["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
        #expect(second["undone"] as? Bool == false)
        #expect(notes.notes.count == 1)
    }

    /// Deletes the note, moves it out of Recently Deleted to `folder`, deletes it
    /// again, and takes it out of Recently Deleted.
    private func deleteTwice(_ server: CheAppleNotesMCPServer, folder: String) async throws {
        let id = Value.string(TestStore.noteID)
        _ = try await call(server, "delete_note", ["id": id])
        _ = try await call(server, "move_note", ["id": id, "folder": .string(folder)])
        _ = try await call(server, "delete_note", ["id": id])
        notes.notes[TestStore.noteID] = nil
    }

    // spectra-scenario: note-undo / Undo meets an error / older delete after a new note that may be there
    @Test(arguments: [-1712, -609])
    func `An older delete does not make a note again that may be there`(number: Int) async throws {
        let server = await makeServer()
        try await deleteTwice(server, folder: "Inbox")
        notes.recreateError = NotesController.ControllerError.executionFailed(number: number, message: "no answer")
        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        notes.recreateError = nil
        #expect(try await call(server, "undo")["undone"] as? Bool == false)

        let last = try await call(server, "undo")
        #expect(last["undone"] as? Bool == false)
        #expect((last["reason"] as? String)?.contains("may have made the note again") == true)
        #expect(last["captured_title"] as? String == "Groceries")
        #expect(last["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
        #expect(notes.notes.count == 1)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Undo meets an error / older delete from another folder
    @Test func `An older delete names the folder where the note may be`() async throws {
        let server = await makeServer()
        try await deleteTwice(server, folder: "Archive")
        notes.recreateError = NotesController.ControllerError.executionFailed(number: -609, message: "no answer")
        for _ in 1...2 { #expect(try await call(server, "undo")["undone"] as? Bool == false) }

        let last = try await call(server, "undo")
        #expect(last["undone"] as? Bool == false)
        #expect((last["reason"] as? String)?.contains("in the folder from which that later delete took it") == true)
        #expect(notes.notes.values.map(\.folderID) == [TestStore.archiveID])
    }

    // spectra-scenario: note-undo / Undo meets an error / older delete and a new id for another note
    @Test func `An older delete keeps its content when another note gets a new id`() async throws {
        let server = await makeServer()
        let id = Value.string(TestStore.noteID)
        let other = try #require(try await call(server, "create_note", ["title": "Other"])["id"] as? String)
        _ = try await call(server, "delete_note", ["id": id])
        _ = try await call(server, "delete_note", ["id": .string(other)])
        _ = try await call(server, "move_note", ["id": id, "folder": "Inbox"])
        _ = try await call(server, "delete_note", ["id": id])
        notes.notes = [:]
        notes.recreateError = FakeNotes.timedOut
        for _ in 1...2 { #expect(try await call(server, "undo")["undone"] as? Bool == false) }
        notes.recreateError = nil
        #expect(try await call(server, "undo")["restored_as"] != nil)

        let last = try await call(server, "undo")
        #expect(last["undone"] as? Bool == false)
        #expect((last["operation"] as? String)?.contains("deleted note \(TestStore.noteID) ") == true)
        #expect(last["captured_title"] as? String == "Groceries")
        #expect(last["captured_body_html"] as? String == "<div>Groceries</div><div>milk</div>")
    }

    // spectra-scenario: note-undo / Undo meets an error / older delete after a new note that was not made
    @Test func `An older delete still makes a note again that was not made`() async throws {
        let server = await makeServer()
        try await deleteTwice(server, folder: "Archive")
        notes.folders[TestStore.archiveID] = nil
        #expect(try await call(server, "undo")["undone"] as? Bool == false)
        #expect(try await call(server, "undo")["undone"] as? Bool == false)

        let last = try await call(server, "undo")
        #expect(last["undone"] as? Bool == true)
        #expect(last["restored_as"] != nil)
        #expect(notes.notes.values.map(\.folderID) == [TestStore.inboxID])
    }

    // MARK: - get_note without the store

    // spectra-scenario: note-undo / Store is not readable / locked note without the store
    @Test func `A locked note does not look like an empty one`() async throws {
        notes.notes[TestStore.noteID]?.locked = true
        notes.notes[TestStore.noteID]?.body = ""
        let note = try await call(await makeServer(), "get_note", ["id": .string(TestStore.noteID)])
        #expect(note["locked"] as? Bool == true)
        #expect(note["title"] as? String == "Groceries")
        #expect(note["body_html"] == nil)
        #expect(note["body_text"] == nil)
    }

    /// The controller gets the list that the script returns, so its own reading of
    /// the fields is tested too.
    // spectra-scenario: note-undo / Store is not readable / body with a tab
    @Test func `A body with a tab is returned as it is`() async throws {
        let body = "<div>a\tb</div>"
        let fields = ["Groceries", body, "", "", "Inbox", "Home", "false", TestStore.inboxID, "false", "true"]
        let controller = NotesController { _ in
            try NotesController.execute("return {\(fields.map(AppleScriptEscape.quote).joined(separator: ", "))}")
        }
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: controller)
        let note = try await call(server, "get_note", ["id": .string(TestStore.noteID)])
        #expect(note["locked"] as? Bool == false)
        #expect(note["body_html"] as? String == body)
        #expect(note["folder"] as? String == "Inbox")
    }

    /// Runs the script itself. A script object without `properties` and without
    /// `container` takes the place of the note, so asking for them is error -1728.
    // spectra-scenario: note-undo / Store is not readable / folder cannot be read
    @Test func `A note whose folder cannot be read is still returned`() async throws {
        let store = """
        script store
            property name : "Groceries"
            property body : "<div>Groceries</div>"
            property isProtected : false
            property madeOn : ""
            property changedOn : ""
            property isShared : false
        end script

        """
        let names = [
            ("tell application \"Notes\"", "tell store"), ("note id \"\(TestStore.noteID)\"", "store"),
            ("password protected", "isProtected"), ("creation date", "madeOn"), ("modification date", "changedOn"),
            ("shared", "isShared")
        ]
        let controller = NotesController { source in
            try NotesController.execute(store + names.reduce(source) { $0.replacingOccurrences(of: $1.0, with: $1.1) })
        }
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: controller)
        let note = try await call(server, "get_note", ["id": .string(TestStore.noteID)])
        #expect(note["title"] as? String == "Groceries")
        #expect(note["folder"] as? String == "")
        #expect(note["account"] as? String == "")
    }
}
