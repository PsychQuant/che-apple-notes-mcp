import Foundation

/// What a note was like just before a write, for undo.
struct NoteSnapshot {
    let title: String
    /// nil for a locked note: Notes does not give its content.
    let bodyHTML: String?
    /// nil when Notes does not tell the folder.
    let folderID: String?
    /// nil when Notes does not tell.
    let isInRecentlyDeleted: Bool?
    let attachmentCount: Int
}

/// Why an operation cannot be undone, in words for the caller.
struct UndoUnavailable: Error {
    let reason: String
    /// The captured title and body when they were not put back. The history no
    /// longer has them, so this is the last copy.
    var content: (title: String, bodyHTML: String)?
}

/// What an undo did.
struct UndoOutcome {
    /// The id of the new note when a deleted note had to be made again.
    var newID: String?
    /// What may still be missing, in words for the caller.
    var limit: String?

    static let complete = UndoOutcome()

    /// Notes removes the attachments of a note when its body is replaced, and
    /// the body that it gives does not contain them.
    static func attachmentLimit(_ count: Int) -> String? {
        guard count > 0 else { return nil }
        return "The note had \(count) attachment\(count == 1 ? "" : "s") that undo may not bring back."
    }
}

extension NotesScripting {
    /// Read the note from Notes itself. The SQLite store can lag behind a write
    /// that was just made, and undo must not put back a state that is older than
    /// the one before the write.
    func snapshot(of id: String) throws -> NoteSnapshot {
        do {
            let note = try getNoteFull(id: id)
            return NoteSnapshot(
                title: note.title,
                bodyHTML: note.locked ? nil : note.bodyHTML,
                folderID: note.folderID.isEmpty ? nil : note.folderID,
                isInRecentlyDeleted: note.isInRecentlyDeleted,
                attachmentCount: note.attachmentCount
            )
        } catch {
            throw UndoUnavailable(reason: "the note could not be read before the change: \(error.localizedDescription)")
        }
    }

    /// Revert one operation.
    /// - Throws: `UndoUnavailable` when it can never work. Any other error is
    ///   from Notes and may go away.
    func revert(_ operation: UndoStack.Operation) throws -> UndoOutcome {
        do {
            switch operation {
            case .create(let id):
                // Deleting a note that is there already removes it for good.
                guard let isGone = try getNoteFull(id: id).isInRecentlyDeleted else {
                    throw UndoUnavailable(reason: "Notes did not say which folder the note is in; deleting it could be permanent")
                }
                if !isGone { try deleteNote(id: id) }
            case .update(let id, let oldTitle, let oldBodyHTML, _, let newBodyHTML, let attachments):
                let body = newBodyHTML == nil ? nil : oldBodyHTML
                try restoreNote(id: id, title: oldTitle, bodyHTML: body)
                return UndoOutcome(limit: body == nil ? nil : UndoOutcome.attachmentLimit(attachments))
            case .delete(let id, let title, let bodyHTML, let folderID, let attachments):
                let newID = try restoreDeletedNote(id: id, title: title, bodyHTML: bodyHTML, folderID: folderID)
                return UndoOutcome(newID: newID, limit: newID == nil ? nil : UndoOutcome.attachmentLimit(attachments))
            case .move(let id, let fromFolderID, _, _):
                _ = try moveNote(id: id, toFolderID: fromFolderID)
            case .notCaptured(_, let reason):
                throw UndoUnavailable(reason: reason)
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
            _ = try moveNote(id: id, toFolderID: folderID)
            return nil
        } catch let error as NotesController.ControllerError where error.isNoSuchObject {
            if try noteExists(id: id) {
                throw UndoUnavailable(reason: "the folder of the note no longer exists; the note is still in Recently Deleted")
            }
            guard let bodyHTML else {
                throw UndoUnavailable(reason: "the note is no longer in Recently Deleted and its content was not captured")
            }
            do {
                return try recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
            } catch let error as NotesController.ControllerError where error.isTimeout {
                throw UndoUnavailable(
                    reason: "Notes did not answer in time while the note was made again; look in its folder before you make it yourself",
                    content: (title, bodyHTML)
                )
            }
        }
    }
}

private extension UndoStack.Operation {
    /// The title and body from before the write, when both were captured.
    var oldContent: (title: String, bodyHTML: String)? {
        switch self {
        case .update(_, let title, let bodyHTML?, _, _, _), .delete(_, let title, let bodyHTML?, _, _):
            return (title, bodyHTML)
        default:
            return nil
        }
    }
}
