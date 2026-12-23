import Foundation
import SQLite3

/// The store that Notes had before `NoteStore.sqlite`. Notes still keeps the
/// accounts of the kinds IMAP and Exchange there, and `NotesStoreReader` does
/// not read it. Only its accounts are read here, so that an answer can say
/// what it does not have without waiting for Notes.
enum OlderNotesStore {
    static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Containers/com.apple.Notes/Data/Library/Notes")

    /// Notes does not list the account that is only on this Mac, or one that is
    /// turned off. It gives an account the name that comes first here.
    /// The older store can keep the row of an account that Notes moved to the new one, and marks it so.
    /// `ZPARENTACACCOUNTIDENTIFIER` is the identifier of the account in the system, and the only one that a row has.
    private static let accounts = """
        SELECT UPPER(COALESCE(a.ZPARENTACACCOUNTIDENTIFIER, '')), COALESCE(NULLIF(a.ZACCOUNTDESCRIPTION, ''), NULLIF(a.ZFULLNAME, ''), NULLIF(a.ZEMAILADDRESS, ''), '(unnamed)')
        FROM ZACCOUNT a JOIN Z_PRIMARYKEY p ON p.Z_ENT = a.Z_ENT
        WHERE p.Z_NAME <> 'LocalAccount' AND COALESCE(a.ZENABLED, 1) <> 0 AND COALESCE(a.ZDIDCHOOSETOMIGRATE, 0) = 0
        """

    /// - Parameter identifiers: the accounts that the new store has. The names of the two stores can differ.
    /// - Returns: nothing when there is no such store.
    static func accountNames(in directory: URL = directory, except identifiers: Set<String>) throws -> [String] {
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        // `NotesV7.storedata`: the number is the version of its schema.
        let versions = try FileManager.default.contentsOfDirectory(atPath: directory.path).compactMap { file -> (Int, String)? in
            guard file.hasPrefix("NotesV"), file.hasSuffix(".storedata"),
                  let version = Int(file.dropFirst("NotesV".count).dropLast(".storedata".count)) else { return nil }
            return (version, file)
        }
        guard let newest = versions.max(by: { $0.0 < $1.0 })?.1 else { return [] }

        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        let path = directory.appendingPathComponent(newest).path
        let rc = sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil)
        guard rc == SQLITE_OK else { throw NotesSQLiteError.stepFailed(code: rc, message: String(cString: sqlite3_errstr(rc))) }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        var step = sqlite3_prepare_v2(db, accounts, -1, &statement, nil)
        var found: [String] = []
        let known = Set(identifiers.map { $0.uppercased() }).subtracting([""])
        if step == SQLITE_OK {
            step = sqlite3_step(statement)
            while step == SQLITE_ROW {
                if !known.contains(String(cString: sqlite3_column_text(statement, 0))) {
                    found.append(String(cString: sqlite3_column_text(statement, 1)))
                }
                step = sqlite3_step(statement)
            }
            if step == SQLITE_DONE { return found.sorted() }
        }
        throw NotesSQLiteError.stepFailed(code: step, message: String(cString: sqlite3_errmsg(db)))
    }
}
