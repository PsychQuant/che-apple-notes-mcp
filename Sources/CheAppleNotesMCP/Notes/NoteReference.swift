import Foundation

/// The forms in which a caller can name a note.
enum NoteReference: Equatable {
    /// `ZIDENTIFIER` of the note, the `uuid` field of the read tools.
    case uuid(String)
    /// `x-coredata://<host>/<entity>/p<PK>`. Notes puts the store UUID in the
    /// host. `list_notes` up to v0.2.0 put the account identifier there.
    case coreData(host: String, entity: String, pk: Int64)
    /// An `x-coredata` URL of any other shape, with the entity it names, if any.
    case otherURL(entity: String?)

    private static let scheme = "x-coredata://"
    static let noteEntity = "ICNote"
    static let folderEntity = "ICFolder"

    init(_ id: String) {
        guard id.lowercased().hasPrefix(Self.scheme) else {
            self = .uuid(id)
            return
        }
        let parts = id.dropFirst(Self.scheme.count).split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[2].hasPrefix("p"), let pk = Int64(parts[2].dropFirst()) else {
            self = .otherURL(entity: parts.count > 1 ? String(parts[1]) : nil)
            return
        }
        self = .coreData(host: String(parts[0]), entity: String(parts[1]), pk: pk)
    }

    /// Folders and accounts of any kind: `ICFolder`, `IMAPFolder`, `ICAccount`.
    var namesFolderOrAccount: Bool {
        let entity: String
        switch self {
        case .coreData(_, let name, _), .otherURL(let name?): entity = name
        case .uuid, .otherURL(nil): return false
        }
        return entity.lowercased().hasSuffix("folder") || entity.lowercased().hasSuffix("account")
    }
}

/// Turns the id a caller gives into the id that Notes accepts.
final class NoteIDResolver {
    private let ask: () throws -> NotesStoreReader?
    /// Asked only for an id that has to be looked up, and once for all ids of a
    /// batch: two forms of one id must not be judged with and without the store.
    private lazy var store = Result { try ask() }

    init(store: @autoclosure @escaping () throws -> NotesStoreReader?) { ask = store }

    /// - Returns: the store-form id. An `x-coredata` id that the store does not
    ///   know as one of its notes is returned unchanged: accounts outside iCloud
    ///   use other stores and entity names, and only Notes can judge those.
    func resolve(_ id: String) throws -> String {
        // AppleScript leaves some characters out, so Notes would get another id
        // than the one that is checked here.
        guard id.unicodeScalars.allSatisfy({ (" "..."~").contains($0) }) else {
            throw NotesServerError.invalidArgument("the id has a character that no note id has")
        }
        let reference = NoteReference(id)
        if reference.namesFolderOrAccount {
            throw NotesServerError.invalidArgument("\(id) is the id of a folder or an account, not of a note")
        }
        switch reference {
        case .uuid:
            guard let store = try store.get() else {
                throw NotesServerError.featureRequiresSQLite("note lookup by UUID")
            }
            guard let note = try store.getNote(identifier: id, includeBody: false) else {
                throw NotesServerError.invalidArgument("No note with id \(id)")
            }
            return note.appleScriptID
        case .coreData(let host, _, _):
            guard let store = try store.get(), host != store.storeUUID else { return id }
            // The id goes to Notes as it is only when the store was read and does
            // not have the note. After a read that failed nobody knows that, and
            // a batch would change its first notes before Notes refuses this one.
            let note = try store.getNote(identifier: id, includeBody: false)
            return note?.appleScriptID ?? id
        case .otherURL:
            return id
        }
    }
}

/// Turns the id of a folder that a caller gives into the id that Notes accepts.
struct FolderIDResolver {
    /// Asked only for an id that has to be looked up.
    private let store: () throws -> NotesStoreReader?

    init(store: @autoclosure @escaping () throws -> NotesStoreReader?) { self.store = store }

    /// - Returns: the store-form id. An `x-coredata` id is returned unchanged:
    ///   only Notes can judge it, and it refuses the id of a note or an account.
    func resolve(_ id: String) throws -> String {
        guard case .uuid = NoteReference(id) else { return id }
        guard let store = try store() else {
            throw NotesServerError.featureRequiresSQLite("folder lookup by UUID")
        }
        let folders = try store.listFolders().filter { $0.identifier == id }
        guard let folder = folders.first else {
            throw NotesServerError.invalidArgument("folder not found: no folder has the id \(id)")
        }
        let storeForm = store.storeUUID.flatMap { uuid in
            uuid.isEmpty ? nil : { (folder: Folder) in "x-coredata://\(uuid)/\(NoteReference.folderEntity)/p\(folder.pk)" }
        }
        guard folders.count == 1 else {
            throw NotesServerError.invalidArgument(Self.severalFolders(folders, id: id, storeForm: storeForm))
        }
        return storeForm?(folder) ?? id
    }

    private static func severalFolders(_ folders: [Folder], id: String, storeForm: ((Folder) -> String)?) -> String {
        let accounts = folders.map { "\"\($0.accountName ?? "")\"" }
        guard let storeForm else {
            return "\(folders.count) folders have the id \(id), in the accounts \(accounts.joined(separator: " and ")). Nothing was done. "
                + "The store does not tell its own id, so there is no other id to give for them."
        }
        let choices = zip(folders, accounts).map { "\(storeForm($0)) (account \($1))" }.joined(separator: ", ")
        return "\(folders.count) folders have the id \(id). Nothing was done. Give one of these instead: \(choices)"
    }
}
