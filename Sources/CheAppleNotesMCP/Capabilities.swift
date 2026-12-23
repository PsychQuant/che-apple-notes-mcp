import Foundation

/// What `--setup` looks at. The server itself does not decide anything at its
/// start: `NotesStore` opens the store when a call needs it.
enum Capabilities {
    static let noteStoreURL: URL = {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home
            .appendingPathComponent("Library/Group Containers/group.com.apple.notes/NoteStore.sqlite")
    }()

    enum StoreAccess: Equatable {
        case granted
        /// The permission is missing.
        case denied
        /// The store cannot be read for another reason, which can be gone in a moment.
        case failed(String)
    }

    /// Opens and reads the store as the server does.
    static func probeSQLiteAccess(at url: URL = noteStoreURL) -> StoreAccess {
        do {
            _ = try NotesStoreReader(at: url)
            return .granted
        } catch NotesSQLiteError.fullDiskAccessDenied {
            return .denied
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Dispatch a trivial AppleScript to Notes.app. First call triggers the macOS
    /// Automation consent dialog. Returns true if the script ran to completion.
    static func probeAppleScriptAccess() -> Bool {
        let source = """
        tell application "Notes"
            count of folders
        end tell
        """
        guard let script = NSAppleScript(source: source) else { return false }
        var error: NSDictionary?
        _ = script.executeAndReturnError(&error)
        return error == nil
    }
}
