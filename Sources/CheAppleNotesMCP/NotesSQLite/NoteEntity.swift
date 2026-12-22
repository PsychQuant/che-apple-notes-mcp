import Foundation

/// UUID of a note, persisted in the SQLite column ZIDENTIFIER. AppleScript does
/// not know it; see `Note.appleScriptID` for the id that write tools need.
typealias NoteID = String

struct Account {
    let pk: Int64           // Z_PK
    let name: String        // ZNAME
    let identifier: String  // ZIDENTIFIER (e.g., "LocalAccount", "<icloud-uuid>")
}

struct Folder {
    let pk: Int64
    let identifier: String  // ZIDENTIFIER
    let title: String       // ZTITLE2 or ZTITLE
    let accountPK: Int64?   // ZACCOUNT4 or similar FK
    let accountName: String?
    let parentPK: Int64?    // ZPARENT FK for nested folders
    let isHiddenContainer: Bool
    let sortOrder: Int?
    /// True when the folder participates in a CloudKit share — either the user
    /// owns it (ZSERVERSHAREDATA present) or it was shared with them
    /// (ZZONEOWNERNAME present). AppleScript `shared of folder` is preferred
    /// when available; SQLite heuristic is a fallback.
    let shared: Bool
}

struct Note {
    let pk: Int64
    let identifier: NoteID  // ZIDENTIFIER (UUID only)
    let title: String
    let folderPK: Int64?
    let folderName: String?
    let accountName: String?
    let accountIdentifier: String?  // ZIDENTIFIER of the account
    let creationDate: Date?
    let modificationDate: Date?
    let isPinned: Bool
    let isPasswordProtected: Bool
    let snippet: String?  // ZSNIPPET from SQLite (preview line)
    /// True when this note (or its enclosing folder) participates in a CloudKit
    /// share. See `Folder.shared` for the heuristic.
    let shared: Bool

    /// Construct the AppleScript `note id "..."` URL form. Needed because
    /// Notes.app's AppleScript dictionary expects `x-coredata://<store-uuid>/ICNote/p<Z_PK>`
    /// while SQLite ZIDENTIFIER stores just the note UUID.
    var appleScriptID: String {
        guard let storeUUID, !storeUUID.isEmpty else {
            return identifier  // fallback — write ops may fail
        }
        return "x-coredata://\(storeUUID)/\(NoteReference.noteEntity)/p\(pk)"
    }

    /// UUID of the store the note was read from (`Z_METADATA.Z_UUID`).
    var storeUUID: String?

    /// Optional body payload. Populated by `get_note` or `list_notes` with
    /// `include_body=true`. nil means not requested; empty string means empty note.
    var bodyText: String?
    var bodyHTML: String?

    /// Set to true when the note is locked (body is AES-encrypted and we didn't
    /// attempt decode) or when protobuf decode failed. Callers may fall back to
    /// AppleScript for body.
    var bodyDecodeError: Bool = false
}

struct Attachment {
    let pk: Int64
    let identifier: String
    let filename: String?
    let typeUTI: String?
    let parentNotePK: Int64?
    /// Local path inside `~/Library/Group Containers/group.com.apple.notes/Accounts/<acct>/Media/<attach>/`.
    /// Requires FDA to read.
    var localPath: String?
}
