import Foundation

/// What a note was like just before a write, for undo.
struct NoteSnapshot {
    let title: String
    /// nil for a locked note: Notes does not give its content.
    let bodyHTML: String?
    /// nil when Notes does not tell the folder.
    let folderID: String?
}

/// Why an operation cannot be undone, in words for the caller.
struct UndoUnavailable: Error {
    let reason: String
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
                folderID: note.folderID.isEmpty ? nil : note.folderID
            )
        } catch {
            throw UndoUnavailable(reason: "the note could not be read before the change: \(error.localizedDescription)")
        }
    }

    /// Revert one operation.
    /// - Returns: the id of the new note when a deleted note had to be made
    ///   again, otherwise nil.
    /// - Throws: `UndoUnavailable` when it can never work. Any other error is
    ///   from Notes and may go away.
    func revert(_ operation: UndoStack.Operation) throws -> String? {
        do {
            switch operation {
            case .create(let id):
                try deleteNote(id: id)
            case .update(let id, let oldTitle, let oldBodyHTML, _, let newBodyHTML):
                try restoreNote(id: id, title: oldTitle, bodyHTML: newBodyHTML == nil ? nil : oldBodyHTML)
            case .delete(let id, let title, let bodyHTML, let folderID):
                return try restoreDeletedNote(id: id, title: title, bodyHTML: bodyHTML, folderID: folderID)
            case .move(let id, let fromFolderID, _, _):
                _ = try moveNote(id: id, toFolderID: fromFolderID)
            case .notCaptured(_, let reason):
                throw UndoUnavailable(reason: reason)
            }
            return nil
        } catch let error as NotesController.ControllerError where error.isNoSuchObject {
            throw UndoUnavailable(reason: "the note or its folder no longer exists in Notes")
        }
    }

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
            return try recreateNote(title: title, bodyHTML: bodyHTML, folderID: folderID)
        }
    }
}
