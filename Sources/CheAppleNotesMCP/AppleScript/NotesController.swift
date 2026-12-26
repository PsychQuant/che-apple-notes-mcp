import AppKit
import Foundation

/// Dispatches AppleScript sources to Notes.app and unpacks results.
///
/// All write operations go through here. Read fallbacks (when FDA is not
/// granted) also use this class.
final class NotesController: Sendable {

    enum ControllerError: LocalizedError {
        case executionFailed(number: Int, message: String)
        case unexpectedResult(String)
        /// The script has an error of its own, so none of it was run.
        case notCompiled(String)

        var errorDescription: String? {
            switch self {
            case .executionFailed(let number, let message):
                return "AppleScript error \(number): \(message)"
            case .unexpectedResult(let detail):
                return "Unexpected AppleScript result: \(detail)"
            case .notCompiled(let message):
                return "AppleScript did not compile, and nothing was done: \(message)"
            }
        }

        /// Notes says that the note or folder does not exist ("Can't get …").
        /// Other errors, a timeout for example, can go away by themselves.
        var isNoSuchObject: Bool {
            if case .executionFailed(number: -1728, _) = self { return true }
            return false
        }
    }

    /// The errors that a request can have only when Notes did not do it: there is
    /// no such note or folder, macOS does not let this process ask Notes, Notes is
    /// not running. A script that did a part already ends in another error.
    static let errorsBeforeAnyChange: Set = [-1728, -1743, -600]

    /// Notes can fail after it did what was asked, so every other error leaves a doubt.
    static func mayHaveBeenDone(_ error: Error) -> Bool {
        switch error as? ControllerError {
        case .notCompiled: return false
        case .executionFailed(let number, _): return !errorsBeforeAnyChange.contains(number)
        case .unexpectedResult, nil: return true
        }
    }

    // MARK: - Run

    private let runScript: @Sendable (String) throws -> NSAppleEventDescriptor

    /// - Parameter runScript: how a script is executed. Tests give their own.
    init(runScript: @escaping @Sendable (String) throws -> NSAppleEventDescriptor = NotesController.execute) {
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
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source), script.compileAndReturnError(&error) else {
            throw ControllerError.notCompiled((error?[NSAppleScript.errorMessage] as? String) ?? "unknown")
        }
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
        return Self.items(of: desc).compactMap(\.stringValue)
    }

    private static func items(of list: NSAppleEventDescriptor) -> [NSAppleEventDescriptor] {
        // AppleScript lists are 1-indexed. `1...0` would stop the process, so no range for an empty list.
        stride(from: 1, through: list.numberOfItems, by: 1).compactMap(list.atIndex)
    }

    /// The answer to a script that lists something: a list with a list for each
    /// row. The fields are not one text with something between them, because a
    /// name can have any character. A row that cannot be read is an error; left
    /// out, it would look as if Notes did not have it.
    private func runReturningRows<Row>(_ source: String, fields: Int, _ read: ([NSAppleEventDescriptor]) -> Row?) throws -> [Row] {
        try Self.items(of: run(source)).map { row in
            let items = Self.items(of: row)
            guard row.descriptorType == typeAEList, items.count == fields, let row = read(items) else {
                throw ControllerError.unexpectedResult("a row of the list cannot be read")
            }
            return row
        }
    }

    // MARK: - Folders

    struct ASFolderRow {
        let accountName: String
        let folderName: String
        let folderID: String
        let shared: Bool
    }

    func listFolders() throws -> [ASFolderRow] {
        try runReturningRows(NoteScriptBuilder.listFolders(), fields: 4) { items in
            guard let account = items[0].stringValue, let name = items[1].stringValue, let id = items[2].stringValue else { return nil }
            return ASFolderRow(accountName: account, folderName: name, folderID: id, shared: items[3].booleanValue)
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

    /// An empty id names no note, and a step of the undo history with it could
    /// never be undone. The note is there, so this is not a note that was not made.
    private func newNoteID(_ source: String) throws -> String {
        let id = try runReturningString(source)
        guard !id.isEmpty else { throw ControllerError.unexpectedResult("Notes did not give the id of the new note") }
        return id
    }

    func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String {
        try newNoteID(NoteScriptBuilder.createNote(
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
        /// nil when Notes does not tell it.
        let creationDate: Date?
        let modificationDate: Date?
        let shared: Bool
    }

    func listNotesInFolder(_ folderName: String, account: String?, limit: Int?) throws -> [ASNoteRow] {
        let script = NoteScriptBuilder.listNotesInFolder(folderName: folderName, account: account, limit: limit)
        return try runReturningRows(script, fields: 5) { items in
            guard let id = items[0].stringValue, let title = items[1].stringValue else { return nil }
            return ASNoteRow(
                id: id, title: title,
                creationDate: items[2].dateValue, modificationDate: items[3].dateValue,
                shared: items[4].booleanValue
            )
        }
    }

    func getNoteBody(id: String) throws -> String {
        try runReturningString(NoteScriptBuilder.getNoteBody(id: id))
    }

    struct ASNoteFull {
        let title: String
        let bodyHTML: String
        /// nil when Notes does not tell it.
        let creationDate: Date?
        let modificationDate: Date?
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
        let items = try Self.items(of: run(NoteScriptBuilder.getNoteFull(id: id)))
        // The dates are not text; every other field is.
        let parts = items.indices.compactMap { [2, 3].contains($0) ? "" : items[$0].stringValue }
        guard parts.count == 10 else {
            throw ControllerError.unexpectedResult("getNoteFull returned \(parts.count) fields, expected 10")
        }
        return ASNoteFull(
            title: parts[0],
            bodyHTML: parts[1],
            creationDate: items[2].dateValue,
            modificationDate: items[3].dateValue,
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
        try newNoteID(NoteScriptBuilder.recreateNote(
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
