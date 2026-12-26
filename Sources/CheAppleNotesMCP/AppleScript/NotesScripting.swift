import Foundation

/// What the server needs from Notes.app. `NotesController` implements it with
/// AppleScript; unit tests use a stand-in, so that delete, undo and the like
/// can be tested without touching real notes.
protocol NotesScripting: AnyObject, Sendable {
    // Folders
    func listFolders() throws -> [NotesController.ASFolderRow]
    func createFolder(title: String, account: String?) throws -> String
    func renameFolder(id: String, newTitle: String) throws -> String
    func deleteFolder(id: String) throws

    // Notes
    func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String
    func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String
    func deleteNote(id: String) throws
    /// Deletes the note only when that does not remove it for good. An error
    /// that is thrown comes from the delete, not from the look before it.
    func deleteNoteOutsideRecentlyDeleted(id: String) throws -> NotesController.DeleteOutcome
    func moveNote(id: String, toFolderName: String, account: String?) throws
    func listNotesInFolder(_ folderName: String, account: String?, limit: Int?) throws -> [NotesController.ASNoteRow]
    func getNoteBody(id: String) throws -> String
    func getNoteFull(id: String) throws -> NotesController.ASNoteFull

    // Undo
    func noteExists(id: String) throws -> Bool
    /// Also takes a note out of Recently Deleted. The note keeps its id.
    func moveNote(id: String, toFolderID: String) throws
    /// Writes the body first and the title after it, because writing the body
    /// makes Notes take the title from the first line.
    func restoreNote(id: String, title: String, bodyHTML: String?) throws
    /// Makes a note from a body that `getNoteFull` returned. Returns its id.
    func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String

    // Share workflow
    func prepareShareNote(id: String) throws
    func prepareShareFolder(id: String) throws
}

extension NotesController: NotesScripting {}
