import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Notes removes a note for good when it is deleted while it is in Recently
/// Deleted. A note can go there, by hand or by sync, just after it was read.
@Suite struct DeleteRaceTests {
    private let notes = FakeNotes()

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]
    ) async throws -> [String: Any] {
        let text = try await server.executeToolCall(name: tool, arguments: arguments)
        return try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    /// From now on the note goes to Recently Deleted as soon as Notes has answered a read.
    private func moveToRecentlyDeletedAfterARead(_ id: String) {
        notes.afterRead = { [notes] in notes.notes[id]?.folderID = FakeNotes.trashID }
    }

    // spectra-scenario: note-undo / Note goes to Recently Deleted meanwhile / undo of a create
    @Test func `Undo of a create does not lose a note that is deleted meanwhile`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let id = try #require(try await call(server, "create_note", ["title": "New"])["id"] as? String)
        moveToRecentlyDeletedAfterARead(id)

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[id]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Note goes to Recently Deleted meanwhile / redo of a delete
    @Test func `Redo of a delete does not lose a note that is deleted meanwhile`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        let writes = notes.writes
        moveToRecentlyDeletedAfterARead(TestStore.noteID)

        let answer = try await call(server, "redo")
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
        #expect(answer["redone"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("already in Recently Deleted") == true)
        #expect(notes.writes == writes)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == 0)
        #expect(history["redo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Note goes to Recently Deleted meanwhile / delete_notes_batch
    @Test func `A batch does not lose a note that is deleted meanwhile`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        moveToRecentlyDeletedAfterARead(TestStore.noteID)

        _ = try await call(server, "delete_notes_batch", ["ids": [.string(TestStore.noteID)]])
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Note goes to Recently Deleted meanwhile / delete_note
    @Test func `delete_note does not lose a note that is deleted meanwhile`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await call(server, "create_note", ["title": "Older"])
        let writes = notes.writes
        moveToRecentlyDeletedAfterARead(TestStore.noteID)

        let answer = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        #expect(notes.notes[TestStore.noteID]?.folderID == FakeNotes.trashID)
        #expect(answer["deleted"] as? Bool == false)
        #expect((answer["reason"] as? String)?.contains("Recently Deleted") == true)
        #expect((answer["reason"] as? String)?.contains("Another delete_note would delete it permanently") == true)
        #expect(answer["undo_available"] as? Bool == false)
        #expect((answer["undo_unavailable_reason"] as? String)?.isEmpty == false)
        #expect(notes.writes == writes)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 1)
    }

    // spectra-scenario: note-undo / Look does not allow the delete / failed look before the delete of undo and redo
    @Test(arguments: [
        ("undo", FakeNotes.timedOut, "-1712", 1),
        ("undo", FakeNotes.noSuchObject, "undone: false", 0),
        ("redo", nil, "redone: false", 0),
        ("redo", FakeNotes.timedOut, "-1712", 0),
        ("redo", FakeNotes.noSuchObject, "-1728", 0),
    ] as [(String, NotesController.ControllerError?, String, Int)])
    func `A failed look is not reported as a delete`(
        tool: String, error: NotesController.ControllerError?, answer: String, depth: Int
    ) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        // `undo` reads nothing before its script; `redo` reads the note first, and that read is answered.
        let fail = { [notes] in
            notes.readError = error
            notes.hidesFolder = error == nil
        }
        if tool == "undo" {
            _ = try await call(server, "create_note", ["title": "New"])
            fail()
        } else {
            _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
            _ = try await call(server, "undo")
            notes.afterRead = fail
        }
        let (stored, writes) = (notes.notes, notes.writes)

        do {
            let result = try await call(server, tool)
            #expect(answer == (tool == "undo" ? "undone: false" : "redone: false"))
            #expect(result[tool == "undo" ? "undone" : "redone"] as? Bool == false)
            #expect((result["reason"] as? String)?.isEmpty == false)
        } catch {
            #expect(error.localizedDescription.contains(answer))
            #expect(!error.localizedDescription.contains("all the same"))
        }
        #expect(notes.notes == stored)
        #expect(notes.writes == writes)
        let history = try await call(server, "undo_history")
        #expect(history["undo_depth"] as? Int == depth)
        #expect(history["redo_depth"] as? Int == 0)
    }

    // spectra-scenario: note-undo / Look does not allow the delete / failed look before the delete of delete_note
    @Test(arguments: [
        (nil, "which folder", true), (FakeNotes.timedOut, "-1712", true), (FakeNotes.noSuchObject, "-1728", false),
    ] as [(NotesController.ControllerError?, String, Bool)])
    func `delete_note does not say that a note may be deleted when the look failed`(
        error: NotesController.ControllerError?, answer: String, warns: Bool
    ) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        notes.afterRead = { [notes] in
            notes.readError = error
            notes.hidesFolder = error == nil
        }
        let stored = notes.notes

        let thrown = await #expect(throws: (any Error).self) {
            _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        }
        let text = try #require(thrown).localizedDescription
        #expect(text.contains(answer))
        #expect(text.contains("Nothing was deleted") == warns)
        #expect(text.contains("another delete_note could delete it permanently") == warns)
        #expect(!text.contains("all the same"))
        #expect(notes.notes == stored)
        #expect(notes.writes.isEmpty)
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 0)
    }

    enum Place: CaseIterable { case readFails, otherAnswer, folderNotTold, levelNotTold, folderIDNotTold, noSuchNote, notCompiled }

    /// The note is in Recently Deleted, so a delete that gets through loses it. In the case without the id of the folder it stays in `Inbox`.
    // spectra-scenario: note-undo / Look does not allow the delete / delete_note does not know where the note is
    @Test(arguments: Place.allCases, [true, false])
    func `delete_note deletes nothing when it cannot find out where the note is`(place: Place, keepsUndoHistory: Bool) async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: keepsUndoHistory)
        _ = try await call(server, "create_note", ["title": "Older"])
        if place != .folderIDNotTold { notes.notes[TestStore.noteID]?.folderID = FakeNotes.trashID }
        let (stored, writes) = (notes.notes, notes.writes)

        let answer: String
        switch place {
        case .readFails: (notes.readError, answer) = (FakeNotes.timedOut, "-1712")
        case .otherAnswer: (notes.readError, answer) = (.unexpectedResult("No list"), "No list. Nothing")
        case .folderNotTold: (notes.hidesFolder, answer) = (true, "did not say which folder")
        case .levelNotTold: (notes.hidesLevel, answer) = (true, "did not say which folder")
        case .folderIDNotTold: (notes.hidesFolderID, answer) = (true, "did not give the id of the folder")
        case .noSuchNote: (notes.readError, answer) = (FakeNotes.noSuchObject, "-1728")
        case .notCompiled: (notes.readError, answer) = (.notCompiled("No."), "nothing was done")
        }
        let thrown = await #expect(throws: (any Error).self) {
            _ = try await call(server, "delete_note", ["id": .string(TestStore.noteID)])
        }
        let text = try #require(thrown).localizedDescription
        #expect(text.contains(answer))
        for part in ["Nothing was deleted", "Look in Notes where it is, then try again later or delete it there", "another delete_note could delete it permanently"] {
            #expect(text.contains(part) == ![.noSuchNote, .notCompiled].contains(place))
        }
        #expect(!text.contains("all the same"))
        #expect(notes.notes == stored)
        #expect(notes.writes == writes)
        #expect(notes.deletesWithLook == 0, "the read is enough, so Notes gets no script that deletes")
        #expect(try await call(server, "undo_history")["undo_depth"] as? Int == 1)
    }

    // spectra-scenario: note-undo / Look does not allow the delete / folder that is not told to a batch
    @Test func `A batch does not say that a note may be deleted when its folder is not told`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        notes.hidesFolder = true

        let error = await #expect(throws: (any Error).self) {
            _ = try await call(server, "delete_notes_batch", ["ids": [.string(TestStore.noteID)]])
        }
        let text = try #require(error).localizedDescription
        #expect(text.contains("did not say which folder"))
        #expect(!text.contains("all the same"))
        #expect(notes.writes.isEmpty)
    }

    /// What Notes tells the script about the note, and what the script then does.
    struct Look: CustomTestStringConvertible {
        var folder = "{name:\"Inbox\", container:\"an account\"}"
        /// Statements that run when Notes is asked whether the note exists, or for its folder.
        var exists = "return true"
        var askFolder = ""
        var delete = ""
        let outcome: String
        var asksToDelete = false
        var testDescription: String { "\(folder) \(exists) \(askFolder) \(delete)" }
    }

    // spectra-scenario: note-undo / Script looks at the folder / what the script does
    @Test(arguments: [
        Look(outcome: "deleted", asksToDelete: true),
        Look(folder: "{name:\"Recently Deleted\", container:\"an account\"}", outcome: "alreadyInRecentlyDeleted"),
        Look(folder: "{name:\"Recently Deleted\", container:{name:\"a folder\"}}", outcome: "deleted", asksToDelete: true),
        Look(folder: "{name:\"recently deleted\", container:\"an account\"}", outcome: "deleted", asksToDelete: true),
        Look(folder: "{name:\"\", container:\"an account\"}", outcome: "folderNotTold"),
        Look(folder: "{name:\"Recently Deleted\"}", outcome: "folderNotTold"),
        Look(folder: "{name:\"Recently Deleted\", container:missing value}", outcome: "folderNotTold"),
        Look(askFolder: "error \"no folder\" number -1728", outcome: "folderNotTold"),
        Look(askFolder: "error \"too late\" number -1712", outcome: "folderNotTold"),
        Look(exists: "return false", outcome: "not asked -1728"),
        Look(exists: "error \"too late\" number -1712", outcome: "not asked -1712"),
        Look(delete: "error \"too late\" number -1712", outcome: "error -1712", asksToDelete: true),
        Look(delete: "error \"gone\" number -1728", outcome: "error -1728", asksToDelete: true),
    ])
    func `The script deletes only a note that is in another folder`(look: Look) throws {
        // A script object takes the place of the note. A record is a folder, and a text is an account.
        nonisolated(unsafe) var wasAsked: Bool?  // the script runs before the call returns
        let controller = NotesController { source in
            let script = source
                .replacingOccurrences(of: "tell application \"Notes\"", with: "tell store")
                .replacingOccurrences(of: "exists note id \"n1\"", with: "store's isThere()")
                .replacingOccurrences(of: "set c to container of note id \"n1\"", with: "set c to store's folderOfNote()")
                .replacingOccurrences(of: "properties of c", with: "c")
                .replacingOccurrences(of: "class of a is not folder", with: "class of a is not record")
                .replacingOccurrences(of: "delete note id \"n1\"", with: "store's remove()")
            #expect(!script.contains("note id"))
            let result = try NotesController.execute("""
                property wasAsked : false
                script store
                    on isThere()
                        \(look.exists)
                    end isThere
                    on folderOfNote()
                        \(look.askFolder)
                        return \(look.folder)
                    end folderOfNote
                    on remove()
                        set wasAsked to true
                        \(look.delete)
                    end remove
                end script
                on look()
                    \(script)
                end look
                try
                    set answer to look()
                    return {wasAsked as string, answer}
                on error m number e
                    return {wasAsked as string, "error", {m, e as string}}
                end try
                """)
            wasAsked = result.atIndex(1)?.stringValue == "true"
            let answer = try #require(result.atIndex(2))
            if answer.stringValue == "error" {
                let answer = try #require(result.atIndex(3))
                throw NotesController.ControllerError.executionFailed(
                    number: Int(answer.atIndex(2)?.stringValue ?? "") ?? 0, message: answer.atIndex(1)?.stringValue ?? ""
                )
            }
            return answer
        }
        var outcome: String
        do {
            switch try controller.deleteNoteOutsideRecentlyDeleted(id: "n1") {
            case .notAsked(.executionFailed(let number, _)): outcome = "not asked \(number)"
            case let other: outcome = "\(other)"
            }
        } catch NotesController.ControllerError.executionFailed(let number, _) {
            outcome = "error \(number)"
        }
        #expect(outcome == look.outcome)
        #expect(wasAsked == look.asksToDelete)
    }
}
