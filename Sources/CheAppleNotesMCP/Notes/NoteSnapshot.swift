import Foundation

/// What a note contains, for a caller that may have to write it again.
struct NoteContent {
    let title: String
    /// nil for a locked note.
    let bodyHTML: String?

    /// The names that the answers of the tools have for it.
    var fields: [String: Any] {
        var fields = ["captured_title": title]
        fields["captured_body_html"] = bodyHTML
        return fields
    }
}

/// What a note was like just before a write, for undo.
struct NoteSnapshot {
    let title: String
    /// nil for a locked note: Notes does not give its content.
    let bodyHTML: String?
    /// nil when Notes does not tell the folder.
    let folderID: String?
    /// nil when Notes does not tell.
    let isInRecentlyDeleted: Bool?

    var content: NoteContent { .init(title: title, bodyHTML: bodyHTML) }
}

/// Why an operation cannot be undone, in words for the caller.
struct UndoUnavailable: Error {
    let reason: String
    /// The captured title and body when they were not put back. The history no
    /// longer has them, so this is the last copy.
    var content: NoteContent?
    /// Notes was asked to make the note again, and it is not known whether it did.
    var noteMayBeThere = false
}

/// What an undo did.
struct UndoOutcome {
    /// The id of the new note when a deleted note had to be made again.
    var newID: String?
    /// What may still be missing, in words for the caller.
    var limit: String?

    static let complete = UndoOutcome()

    /// Said with every write of a body, whether or not the note has attachments:
    /// the body that Notes gives does not contain them.
    static let attachmentLimit = "A note loses its attachments when its body is replaced or the note is made again, and undo does not bring them back."
}

extension NotesScripting {
    /// Read the note from Notes itself. The SQLite store can lag behind a write
    /// that was just made, and undo must not put back a state that is older than
    /// the one before the write.
    func snapshot(of id: String) throws -> NoteSnapshot {
        let note = try getNoteFull(id: id)
        return NoteSnapshot(
            title: note.title,
            bodyHTML: note.locked ? nil : note.bodyHTML,
            folderID: note.folderID.isEmpty ? nil : note.folderID,
            isInRecentlyDeleted: note.isInRecentlyDeleted
        )
    }

    /// Revert one operation.
    /// - Throws: `UndoUnavailable` when it can never work. Any other error is
    ///   from Notes and may go away.
    func revert(_ operation: UndoStack.Operation) throws -> UndoOutcome {
        do {
            switch operation {
            case .create(let id):
                switch try deleteNoteOutsideRecentlyDeleted(id: id) {
                case .deleted, .alreadyInRecentlyDeleted: break
                case .notAsked(let error): throw error
                case .folderNotTold:
                    throw NotesController.ControllerError.unexpectedResult(
                        "Notes did not say which folder the note is in. Nothing was deleted, because that could be permanent. undo can be called again."
                    )
                }
            case .update(let id, let oldTitle, let oldBodyHTML, _, let newBodyHTML):
                let body = newBodyHTML == nil ? nil : oldBodyHTML
                try restoreNote(id: id, title: oldTitle, bodyHTML: body)
                return UndoOutcome(limit: body == nil ? nil : UndoOutcome.attachmentLimit)
            case .delete(let id, let title, let bodyHTML, let folderID):
                let newID = try restoreDeletedNote(id: id, title: title, bodyHTML: bodyHTML, folderID: folderID)
                return UndoOutcome(newID: newID, limit: newID == nil ? nil : UndoOutcome.attachmentLimit)
            case .move(let id, let fromFolderID, _, _):
                try moveNote(id: id, toFolderID: fromFolderID)
            case .notCaptured(_, let reason, let old):
                throw UndoUnavailable(reason: reason, content: old)
            case .outcomeUnknown(_, let old):
                throw UndoUnavailable(
                    reason: "Notes answered this change with an error, so it is not known whether it was made. undo changed nothing; look at the note. The next undo reverts the change before this one.",
                    content: old
                )
            }
            return .complete
        } catch let error as NotesController.ControllerError where error.isNoSuchObject {
            throw UndoUnavailable(reason: "the note or its folder no longer exists in Notes", content: operation.oldContent)
        }
    }

    /// - Returns: the id of the new note, or nil when the note itself is back.
    private func restoreDeletedNote(
        id: String, title: String, bodyHTML: String?, folderID: String
    ) throws -> String? {
        do {
            try moveNote(id: id, toFolderID: folderID)
            return nil
        } catch let error as NotesController.ControllerError where error.isNoSuchObject {
            if try noteExists(id: id) {
                throw UndoUnavailable(reason: "the folder of the note no longer exists; the note itself still exists")
            }
            guard let bodyHTML else {
                throw UndoUnavailable(reason: "the note is no longer in Recently Deleted and its content was not captured")
            }
            do {
                return try recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
            } catch where NotesController.mayHaveBeenDone(error) {
                throw UndoUnavailable(
                    reason: "Notes answered with an error while the note was made again, so it is not known whether it was made; look in its folder before you make it yourself (\(error.localizedDescription))",
                    content: .init(title: title, bodyHTML: bodyHTML),
                    noteMayBeThere: true
                )
            }
        }
    }
}

extension UndoStack.Operation {
    /// What undo of this operation will not bring back, in words for the caller.
    var undoLimit: String? {
        switch self {
        case .update(_, _, _, _, _?): return UndoOutcome.attachmentLimit
        case .delete(_, _, nil, _):
            return "The note is locked, so its content could not be captured. undo works only while the note is in Recently Deleted."
        default: return nil
        }
    }
}

private extension UndoStack.Operation {
    /// The title and body from before the write, when both were captured.
    var oldContent: NoteContent? {
        switch self {
        case .update(_, let title, let bodyHTML?, _, _), .delete(_, let title, let bodyHTML?, _):
            return .init(title: title, bodyHTML: bodyHTML)
        default:
            return nil
        }
    }
}
