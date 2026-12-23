import Foundation

/// What the server needs from Notes.app. `NotesController` implements it with
/// AppleScript; unit tests use a stand-in, so that delete, undo and the like
/// can be tested without touching real notes.
protocol NotesScripting: AnyObject {
    // Folders
    func listFolders() throws -> [NotesController.ASFolderRow]
    func createFolder(title: String, account: String?) throws -> String
    func renameFolder(id: String, newTitle: String) throws -> String
    func deleteFolder(id: String) throws

    // Notes
    func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String
    func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String
    func deleteNote(id: String) throws
    func moveNote(id: String, toFolderName: String, account: String?) throws -> String
    func listNotesInFolder(_ folderName: String, account: String?, limit: Int?) throws -> [NotesController.ASNoteRow]
    func getNoteBody(id: String) throws -> String
    func getNoteFull(id: String) throws -> NotesController.ASNoteFull

    // Undo
    func noteExists(id: String) throws -> Bool
    /// Also takes a note out of Recently Deleted. Returns the note's id.
    func moveNote(id: String, toFolderID: String) throws -> String
    /// Writes the body first and the title after it, because writing the body
    /// makes Notes take the title from the first line.
    func restoreNote(id: String, title: String, bodyHTML: String?) throws
    /// Makes a note from a body that `getNoteFull` returned. Returns its id.
    func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String

    // Batch
    func createNotesBatch(_ entries: [(title: String, bodyHTML: String, folder: String?, account: String?)]) throws -> [String]
    func deleteNotesBatch(_ ids: [String]) throws
    func moveNotesBatch(_ ids: [String], toFolderName: String, account: String?) throws

    // Share workflow
    func prepareShareNote(id: String) throws
    func prepareShareFolder(id: String) throws
}

extension NotesController: NotesScripting {}
