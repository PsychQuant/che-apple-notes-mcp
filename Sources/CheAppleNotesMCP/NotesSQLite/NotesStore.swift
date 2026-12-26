import Foundation

/// The Notes store of a server. It is opened when a call first needs it, and
/// stays open. After a failure the next call tries again: a store that is
/// locked for a moment is not a store without permission.
/// `@unchecked`: `lock` guards what changes.
final class NotesStore: @unchecked Sendable {
    private let open: @Sendable () throws -> NotesStoreReader?
    /// The names of the accounts that Notes has and this store does not, given the identifiers of those that it has.
    let accountsOutside: @Sendable (Set<String>) throws -> [String]
    /// Calls overlap, and only one of them may open the store.
    private let lock = NSLock()
    private var opened: NotesStoreReader?

    /// - Parameter accountsOutside: none by default, so that a test does not read the files of this Mac.
    init(
        open: @escaping @Sendable () throws -> NotesStoreReader? = { try NotesStoreReader() },
        accountsOutside: @escaping @Sendable (Set<String>) throws -> [String] = { _ in [] }
    ) {
        self.open = open
        self.accountsOutside = accountsOutside
    }

    /// - Returns: nil only when the permission to read the store is missing.
    /// - Throws: the reason of any other failure.
    func reader() throws -> NotesStoreReader? {
        lock.lock()
        defer { lock.unlock() }
        if let opened { return opened }
        do {
            opened = try open()
        } catch NotesSQLiteError.fullDiskAccessDenied {
            return nil
        }
        return opened
    }

    /// Does nothing when no call has opened the store: the next one reads it as it is then.
    func checkpoint() {
        lock.lock()
        let reader = opened
        lock.unlock()
        reader?.checkpoint()
    }
}
