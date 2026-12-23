import AppKit
import Foundation

/// Dispatches AppleScript sources to Notes.app and unpacks results.
///
/// All write operations go through here. Read fallbacks (when FDA is not
/// granted) also use this class.
final class NotesController {

    enum ControllerError: LocalizedError {
        case executionFailed(number: Int, message: String)
        case unexpectedResult(String)

        var errorDescription: String? {
            switch self {
            case .executionFailed(let number, let message):
                return "AppleScript error \(number): \(message)"
            case .unexpectedResult(let detail):
                return "Unexpected AppleScript result: \(detail)"
            }
        }

        /// Notes says that the note or folder does not exist ("Can't get …").
        /// Other errors, a timeout for example, can go away by themselves.
        var isNoSuchObject: Bool {
            if case .executionFailed(number: -1728, _) = self { return true }
            return false
        }
    }

    /// Notes can fail after it did what was asked, so every error leaves a doubt
    /// except that there is no such note or folder.
    static func mayHaveBeenDone(_ error: Error) -> Bool {
        (error as? ControllerError)?.isNoSuchObject != true
    }

    // MARK: - Run

    private let runScript: (String) throws -> NSAppleEventDescriptor

    /// - Parameter runScript: how a script is executed. Tests give their own.
    init(runScript: @escaping (String) throws -> NSAppleEventDescriptor = NotesController.execute) {
        self.runScript = runScript
    }

    /// Run AppleScript on the main thread. The server handles tool calls on the
    /// Swift concurrency pool; an Apple event sent from there gets its reply many
    /// seconds late, or not before the timeout, although Notes answers at once.
    static func onMainThread<T>(_ work: () throws -> T) rethrows -> T {
        if Thread.isMainThread { return try work() }
        return try DispatchQueue.main.sync(execute: work)
    }

    @discardableResult
    func run(_ source: String) throws -> NSAppleEventDescriptor {
        try Self.onMainThread { try runScript(source) }
    }

    static func execute(_ source: String) throws -> NSAppleEventDescriptor {
        guard let script = NSAppleScript(source: source) else {
            throw ControllerError.unexpectedResult("failed to compile AppleScript")
        }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            let number = (error[NSAppleScript.errorNumber] as? Int) ?? -1
            let message = (error[NSAppleScript.errorMessage] as? String) ?? "unknown"
            throw ControllerError.executionFailed(number: number, message: message)
        }
        return result
    }

    func runReturningString(_ source: String) throws -> String {
        let desc = try run(source)
        return desc.stringValue ?? ""
    }

    func runReturningList(_ source: String) throws -> [String] {
        let desc = try run(source)
        guard desc.descriptorType == typeAEList else {
            // Single-element return — wrap
            if let str = desc.stringValue { return [str] }
            return []
        }
        var out: [String] = []
        // AppleScript lists are 1-indexed. `1...0` would stop the process, so no range for an empty list.
        for i in stride(from: 1, through: desc.numberOfItems, by: 1) {
            if let item = desc.atIndex(i), let str = item.stringValue {
                out.append(str)
            }
        }
        return out
    }

    // MARK: - Folders

    struct ASFolderRow {
        let accountName: String
        let folderName: String
        let folderID: String
        let shared: Bool
    }

    func listFolders() throws -> [ASFolderRow] {
        let lines = try runReturningList(NoteScriptBuilder.listFolders())
        return lines.compactMap { line in
            let parts = line.components(separatedBy: "\t")
            guard parts.count == 4 else { return nil }
            return ASFolderRow(
                accountName: parts[0],
                folderName: parts[1],
                folderID: parts[2],
                shared: parts[3] == "true"
            )
        }
    }

    func createFolder(title: String, account: String?) throws -> String {
        try runReturningString(NoteScriptBuilder.createFolder(title: title, account: account))
    }

    func renameFolder(id: String, newTitle: String) throws -> String {
        try runReturningString(NoteScriptBuilder.renameFolder(id: id, newTitle: newTitle))
    }

    func deleteFolder(id: String) throws {
        _ = try runReturningString(NoteScriptBuilder.deleteFolder(id: id))
    }

    // MARK: - Notes (write)

    func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String {
        try runReturningString(NoteScriptBuilder.createNote(
            title: title, bodyHTML: bodyHTML, folderName: folder, account: account
        ))
    }

    func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String {
        try runReturningString(NoteScriptBuilder.updateNote(
            id: id, newTitle: newTitle, newBodyHTML: newBodyHTML
        ))
    }

    func deleteNote(id: String) throws {
        _ = try runReturningString(NoteScriptBuilder.deleteNote(id: id))
    }

    /// What came of a delete that must not be permanent.
    enum DeleteOutcome {
        case deleted
        case alreadyInRecentlyDeleted
        /// Notes did not say which folder the note is in, and was not asked to delete it.
        case folderNotTold
        /// The look at the folder failed, and Notes was not asked to delete the note.
        case notAsked(ControllerError)
    }

    func deleteNoteOutsideRecentlyDeleted(id: String) throws -> DeleteOutcome {
        let answer = try runReturningList(NoteScriptBuilder.deleteNoteOutsideRecentlyDeleted(id: id))
        switch answer.first {
        case "deleted": return .deleted
        case "in Recently Deleted": return .alreadyInRecentlyDeleted
        case "folder not told": return .folderNotTold
        case "not asked" where answer.count == 3:
            return .notAsked(.executionFailed(number: Int(answer[2]) ?? -1, message: answer[1]))
        default: throw ControllerError.unexpectedResult("the delete was answered with \(answer)")
        }
    }

    func moveNote(id: String, toFolderName: String, account: String?) throws {
        _ = try runReturningString(NoteScriptBuilder.moveNote(
            id: id, toFolderName: toFolderName, account: account
        ))
    }

    // MARK: - Notes (read fallback)

    struct ASNoteRow {
        let id: String
        let title: String
        let creationDate: String
        let modificationDate: String
        let shared: Bool
    }

    func listNotesInFolder(_ folderName: String, account: String?, limit: Int?) throws -> [ASNoteRow] {
        let lines = try runReturningList(NoteScriptBuilder.listNotesInFolder(
            folderName: folderName, account: account, limit: limit
        ))
        return lines.compactMap { line in
            let parts = line.components(separatedBy: "\t")
            guard parts.count == 5 else { return nil }
            return ASNoteRow(
                id: parts[0], title: parts[1],
                creationDate: parts[2], modificationDate: parts[3],
                shared: parts[4] == "true"
            )
        }
    }

    func getNoteBody(id: String) throws -> String {
        try runReturningString(NoteScriptBuilder.getNoteBody(id: id))
    }

    struct ASNoteFull {
        let title: String
        let bodyHTML: String
        let creationDate: String
        let modificationDate: String
        let folderName: String
        let accountName: String
        let shared: Bool
        /// Empty when Notes does not tell the folder of the note.
        let folderID: String
        /// `bodyHTML` is empty for a locked note.
        let locked: Bool
        /// Whether the folder is directly in the account; nil when Notes does not tell.
        let folderIsTopLevel: Bool?

        /// nil when Notes does not tell. The name does not depend on the language
        /// of the system. Notes refuses a second folder of that name directly in
        /// an account, but not inside another folder.
        var isInRecentlyDeleted: Bool? {
            guard !folderName.isEmpty else { return nil }
            return folderName == "Recently Deleted" ? folderIsTopLevel : false
        }
    }

    /// Fetch full note metadata + body in one AppleScript roundtrip.
    /// Used when SQLite is unavailable (FDA not granted), and to capture the
    /// state of a note before it is changed. Throws when the note cannot be
    /// found or the response is malformed.
    func getNoteFull(id: String) throws -> ASNoteFull {
        let parts = try runReturningList(NoteScriptBuilder.getNoteFull(id: id))
        guard parts.count == 10 else {
            throw ControllerError.unexpectedResult("getNoteFull returned \(parts.count) fields, expected 10")
        }
        return ASNoteFull(
            title: parts[0],
            bodyHTML: parts[1],
            creationDate: parts[2],
            modificationDate: parts[3],
            folderName: parts[4],
            accountName: parts[5],
            shared: parts[6] == "true",
            folderID: parts[7],
            locked: parts[8] == "true",
            folderIsTopLevel: parts[9].isEmpty ? nil : parts[9] == "true"
        )
    }

    // MARK: - Notes (undo)

    func noteExists(id: String) throws -> Bool {
        try runReturningString(NoteScriptBuilder.noteExists(id: id)) == "true"
    }

    func moveNote(id: String, toFolderID: String) throws {
        _ = try runReturningString(NoteScriptBuilder.moveNote(id: id, toFolderID: toFolderID))
    }

    func restoreNote(id: String, title: String, bodyHTML: String?) throws {
        _ = try runReturningString(NoteScriptBuilder.restoreNote(id: id, title: title, bodyHTML: bodyHTML))
    }

    func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String {
        try runReturningString(NoteScriptBuilder.recreateNote(
            title: title, bodyHTML: bodyHTML, folderID: folderID
        ))
    }

    // MARK: - Share workflow helpers (#4)

    /// Activate Notes.app and trigger `File → Share Note...` so the user
    /// can complete the share invitation manually. Throws on any step that
    /// fails — caller maps the AppleScript error message to the tool's
    /// JSON error response.
    func prepareShareNote(id: String) throws {
        _ = try runReturningString(NoteScriptBuilder.prepareShareNote(id: id))
    }

    /// Folder variant: activate Notes.app and trigger `File → Share Folder...`.
    func prepareShareFolder(id: String) throws {
        _ = try runReturningString(NoteScriptBuilder.prepareShareFolder(id: id))
    }
}
