import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Read-only wrapper around Notes.app's `NoteStore.sqlite`. All public methods
/// throw on failure; typical call sites route to AppleScript fallback on throw.
/// `@unchecked`: `lock` guards `db`, and the rest is set before `init` returns.
final class NotesStoreReader: @unchecked Sendable {
    private var db: OpaquePointer?
    /// Calls arrive on several threads and share `db`, which SQLite does not
    /// guard (`SQLITE_OPEN_NOMUTEX`). A function that uses it holds the lock to
    /// its end, because `sqlite3_errmsg` tells the error of the last call on
    /// `db`, whichever thread made it. It must not call another function that
    /// takes the lock.
    private let lock: NSLock
    private let path: String
    private var entityIDs: [String: Int32] = [:]
    /// nil when the database does not say; ids then fall back to the note UUID.
    private(set) var storeUUID: String?

    init(at url: URL = Capabilities.noteStoreURL, lock: NSLock = NSLock()) throws {
        self.path = url.path
        self.lock = lock

        let uri = "file:\(url.path)?mode=ro&cache=shared"
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX
        do {
            let rc = sqlite3_open_v2(uri, &db, flags, nil)
            guard rc == SQLITE_OK else { throw NotesSQLiteError.cannotOpen(path: url.path, code: rc) }

            // Populate entity ID cache from Z_PRIMARYKEY.
            try loadEntityIDs()
            storeUUID = try loadStoreUUID()
        } catch {
            throw Self.isMissingPermission(code: sqlite3_errcode(db), path: path) ? NotesSQLiteError.fullDiskAccessDenied : error
        }
    }

    /// Whether SQLite gave this code because this program may not read the file.
    /// macOS makes SQLite say `SQLITE_AUTH` without Full Disk Access. The mode of
    /// the file gives `SQLITE_CANTOPEN`, as a missing file does.
    static func isMissingPermission(code: Int32, path: String) -> Bool {
        switch code {
        case SQLITE_AUTH, SQLITE_PERM: return true
        case SQLITE_CANTOPEN: return access(path, R_OK) != 0 && [EACCES, EPERM].contains(errno)
        default: return false
        }
    }

    private func loadStoreUUID() throws -> String? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, SQLQueries.storeUUID, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        guard try nextRow(stmt) else { return nil }
        return columnText(stmt, 0)
    }

    deinit {
        if let db { sqlite3_close(db) }
    }

    // MARK: - Entity ID resolution

    private func loadEntityIDs() throws {
        var stmt: OpaquePointer?
        // The first read of the file: a locked or damaged store fails here.
        guard sqlite3_prepare_v2(db, SQLQueries.entityIDsQuery, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.stepFailed(code: sqlite3_errcode(db), message: String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }

        while try nextRow(stmt) {
            let ent = sqlite3_column_int(stmt, 0)
            if let namePtr = sqlite3_column_text(stmt, 1) {
                let name = String(cString: namePtr)
                entityIDs[name] = ent
            }
        }
    }

    func entityID(for name: String) throws -> Int32 {
        guard let id = entityIDs[name] else {
            throw NotesSQLiteError.entityNotFound(name)
        }
        return id
    }

    // MARK: - Checkpoint

    /// Force a passive WAL checkpoint. Call after AppleScript writes to pick up
    /// latest changes without waiting for Notes.app's idle flush.
    func checkpoint() {
        lock.lock()
        defer { lock.unlock() }
        sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_PASSIVE, nil, nil)
    }

    // MARK: - Accounts

    func listAccounts() throws -> [Account] {
        lock.lock()
        defer { lock.unlock() }
        let accountEnt = try entityID(for: "ICAccount")
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, SQLQueries.listAccounts, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: SQLQueries.listAccounts,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }

        try bind(stmt: stmt, name: ":entityID", value: Int64(accountEnt))

        var results: [Account] = []
        while try nextRow(stmt) {
            let pk = sqlite3_column_int64(stmt, 0)
            let name = columnText(stmt, 1) ?? "(unnamed)"
            let ident = columnText(stmt, 2) ?? ""
            results.append(Account(pk: pk, name: name, identifier: ident))
        }
        return results
    }

    // MARK: - Folders

    /// List folders with an optional shared filter.
    /// - Parameter sharedOnly: nil → all folders; true → only shared; false → only unshared.
    func listFolders(sharedOnly: Bool? = nil) throws -> [Folder] {
        lock.lock()
        defer { lock.unlock() }
        let folderEnt = try entityID(for: "ICFolder")
        let accountEnt = try entityID(for: "ICAccount")

        // Compose from base + order suffix so we can splice a filter predicate
        // between them without relying on a string-search anchor. If
        // SQLQueries.listFolders ever drifts from this composition, the
        // listFoldersIsComposableFromBaseAndOrderSuffix test catches it.
        var sql = try lacksHiddenFolderColumn()
            ? SQLQueries.listFoldersBaseWithoutHiddenColumn
            : SQLQueries.listFoldersBase
        if let sharedOnly {
            let sharedPredicate = sharedOnly
                ? "(f.ZSERVERSHAREDATA IS NOT NULL OR f.ZZONEOWNERNAME IS NOT NULL)"
                : "(f.ZSERVERSHAREDATA IS NULL AND f.ZZONEOWNERNAME IS NULL)"
            sql += "\n  AND \(sharedPredicate)"
        }
        sql += "\n" + SQLQueries.listFoldersOrderSuffix

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: sql,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }

        try bind(stmt: stmt, name: ":folderEntityID", value: Int64(folderEnt))
        try bind(stmt: stmt, name: ":accountEntityID", value: Int64(accountEnt))

        var results: [Folder] = []
        while try nextRow(stmt) {
            results.append(Folder(
                pk: sqlite3_column_int64(stmt, 0),
                identifier: columnText(stmt, 1) ?? "",
                title: columnText(stmt, 2) ?? "(untitled)",
                accountPK: columnInt64Optional(stmt, 3),
                accountName: columnText(stmt, 7),
                parentPK: columnInt64Optional(stmt, 4),
                isHiddenContainer: sqlite3_column_int(stmt, 5) != 0,
                sortOrder: columnIntOptional(stmt, 6),
                shared: sqlite3_column_int(stmt, 8) != 0
            ))
        }
        return results
    }

    /// SQLITE_ERROR is SQLite's answer for a column that is not there. With any
    /// other error the query that names the column runs and reports it.
    private func lacksHiddenFolderColumn() throws -> Bool {
        try refreshSchema()
        return sqlite3_table_column_metadata(
            db, nil, "ZICCLOUDSYNCINGOBJECT", SQLQueries.hiddenFolderColumn, nil, nil, nil, nil, nil
        ) == SQLITE_ERROR
    }

    /// SQLite sees that another connection changed the schema only when a
    /// statement runs. Until then the column metadata is that of the old schema.
    private func refreshSchema() throws {
        let sql = "SELECT 1 FROM sqlite_master LIMIT 1"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(sql: sql, message: String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(stmt) }
        _ = try nextRow(stmt)
    }

    // MARK: - Notes

    struct NoteListOptions {
        var folderIdentifier: String? = nil
        /// Notes of any of these folders; nil: no such filter.
        var folderPKs: [Int64]? = nil
        var accountName: String? = nil
        var pinned: Bool? = nil
        var locked: Bool? = nil
        var createdAfter: Date? = nil
        var createdBefore: Date? = nil
        var modifiedAfter: Date? = nil
        var modifiedBefore: Date? = nil
        var limit: Int? = nil
        var sortDescending: Bool = true  // newest first by default
        var includeBody: Bool = false
        /// nil: no share filter. true: only shared items. false: only unshared.
        /// Heuristic: `ZSERVERSHAREDATA IS NOT NULL OR ZZONEOWNERNAME IS NOT NULL`.
        var sharedOnly: Bool? = nil
        var notePK: Int64? = nil
        var noteUUID: String? = nil
    }

    /// The tools give the time of a note without its fraction of a second, so a
    /// range that ends at such a time has to have the whole second.
    private static func endOfSecond(_ date: Date) -> Double {
        date.timeIntervalSinceReferenceDate + 1
    }

    func listNotes(options: NoteListOptions = NoteListOptions()) throws -> [Note] {
        lock.lock()
        defer { lock.unlock() }
        let noteEnt = try entityID(for: "ICNote")
        let folderEnt = try entityID(for: "ICFolder")
        let accountEnt = try entityID(for: "ICAccount")

        var sql = SQLQueries.listNotes
        var extras: [String] = []

        // folder_id may arrive as either a bare ZIDENTIFIER UUID or the
        // AppleScript URL form `x-coredata://<store-uuid>/ICFolder/p<PK>`.
        // Extract the PK and filter on ZFOLDER when the URL form is given.
        let folderPKFromURL = Self.extractCoreDataPK(options.folderIdentifier)
        if folderPKFromURL != nil {
            extras.append("n.ZFOLDER = :folderPK")
        } else if options.folderIdentifier != nil {
            extras.append("f.ZIDENTIFIER = :folderIdent")
        }
        if let pks = options.folderPKs {
            extras.append("n.ZFOLDER IN (\(pks.map(String.init).joined(separator: ", ")))")
        }
        if options.notePK != nil {
            extras.append("n.Z_PK = :notePK")
        }
        if options.noteUUID != nil {
            extras.append("n.ZIDENTIFIER = :noteUUID")
        }
        if options.accountName != nil {
            extras.append("a.ZNAME = :accountName")
        }
        if let pinned = options.pinned {
            extras.append("COALESCE(n.ZISPINNED, 0) = \(pinned ? 1 : 0)")
        }
        if let locked = options.locked {
            extras.append("COALESCE(n.ZISPASSWORDPROTECTED, 0) = \(locked ? 1 : 0)")
        }
        if options.createdAfter != nil {
            extras.append("COALESCE(n.ZCREATIONDATE3, n.ZCREATIONDATE2, n.ZCREATIONDATE1, n.ZCREATIONDATE) >= :createdAfter")
        }
        if options.createdBefore != nil {
            extras.append("COALESCE(n.ZCREATIONDATE3, n.ZCREATIONDATE2, n.ZCREATIONDATE1, n.ZCREATIONDATE) < :createdBefore")
        }
        if options.modifiedAfter != nil {
            extras.append("COALESCE(n.ZMODIFICATIONDATE1, n.ZMODIFICATIONDATE) >= :modifiedAfter")
        }
        if options.modifiedBefore != nil {
            extras.append("COALESCE(n.ZMODIFICATIONDATE1, n.ZMODIFICATIONDATE) < :modifiedBefore")
        }
        if let sharedOnly = options.sharedOnly {
            if sharedOnly {
                extras.append("(n.ZSERVERSHAREDATA IS NOT NULL OR n.ZZONEOWNERNAME IS NOT NULL)")
            } else {
                extras.append("(n.ZSERVERSHAREDATA IS NULL AND n.ZZONEOWNERNAME IS NULL)")
            }
        }

        if !extras.isEmpty {
            sql += "\n  AND " + extras.joined(separator: "\n  AND ")
        }
        sql += "\nORDER BY modification_date \(options.sortDescending ? "DESC" : "ASC")"
        if let limit = options.limit {
            sql += "\nLIMIT \(limit)"
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: sql,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }

        try bind(stmt: stmt, name: ":noteEntityID", value: Int64(noteEnt))
        try bind(stmt: stmt, name: ":folderEntityID", value: Int64(folderEnt))
        try bind(stmt: stmt, name: ":accountEntityID", value: Int64(accountEnt))
        if let pk = folderPKFromURL {
            try bind(stmt: stmt, name: ":folderPK", value: pk)
        } else if let ident = options.folderIdentifier {
            try bind(stmt: stmt, name: ":folderIdent", value: ident)
        }
        if let pk = options.notePK {
            try bind(stmt: stmt, name: ":notePK", value: pk)
        }
        if let uuid = options.noteUUID {
            try bind(stmt: stmt, name: ":noteUUID", value: uuid)
        }
        if let name = options.accountName {
            try bind(stmt: stmt, name: ":accountName", value: name)
        }
        if let d = options.createdAfter {
            try bind(stmt: stmt, name: ":createdAfter", value: d.timeIntervalSinceReferenceDate)
        }
        if let d = options.createdBefore {
            try bind(stmt: stmt, name: ":createdBefore", value: Self.endOfSecond(d))
        }
        if let d = options.modifiedAfter {
            try bind(stmt: stmt, name: ":modifiedAfter", value: d.timeIntervalSinceReferenceDate)
        }
        if let d = options.modifiedBefore {
            try bind(stmt: stmt, name: ":modifiedBefore", value: Self.endOfSecond(d))
        }

        var notes: [Note] = []
        while try nextRow(stmt) {
            var note = Note(
                pk: sqlite3_column_int64(stmt, 0),
                identifier: columnText(stmt, 1) ?? "",
                title: columnText(stmt, 2) ?? "(untitled)",
                folderPK: columnInt64Optional(stmt, 3),
                folderName: columnText(stmt, 4),
                accountName: columnText(stmt, 5),
                accountIdentifier: columnText(stmt, 6),
                creationDate: SQLQueries.coreDataDate(columnDoubleOptional(stmt, 7)),
                modificationDate: SQLQueries.coreDataDate(columnDoubleOptional(stmt, 8)),
                isPinned: sqlite3_column_int(stmt, 9) != 0,
                isPasswordProtected: sqlite3_column_int(stmt, 10) != 0,
                snippet: columnText(stmt, 11),
                shared: sqlite3_column_int(stmt, 12) != 0,
                bodyText: nil,
                bodyHTML: nil
            )

            note.storeUUID = storeUUID
            if options.includeBody {
                try attachBody(to: &note)
            }
            notes.append(note)
        }
        return notes
    }

    /// Find one note by its UUID, by the id that Notes uses, or by the id that
    /// `list_notes` returned up to v0.2.0, which had the account identifier in
    /// the host. The PK alone never decides: in another store the same PK is
    /// another note.
    func getNote(identifier: String, includeBody: Bool = true) throws -> Note? {
        var options = NoteListOptions()
        options.includeBody = includeBody
        switch NoteReference(identifier) {
        case .uuid(let uuid):
            options.noteUUID = uuid
            return try listNotes(options: options).first
        case .coreData(let host, NoteReference.noteEntity, let pk):
            options.notePK = pk
            return try listNotes(options: options).first {
                host == storeUUID || host == $0.accountIdentifier
            }
        case .coreData, .otherURL:
            return nil
        }
    }

    // MARK: - Share metadata

    /// Resolve share metadata for a note or folder by its `ZIDENTIFIER`.
    ///
    /// Two-stage lookup:
    /// 1. Query `ZICINVITATION` joined to `ZICCLOUDSYNCINGOBJECT` via ZROOTOBJECT.
    ///    If a row exists, return full metadata.
    /// 2. Fall back to heuristic on the root item itself (ZSERVERSHAREDATA /
    ///    ZZONEOWNERNAME). A hit yields `{isShared: true}` with other fields
    ///    nil — the item is shared but lacks a dedicated invitation record.
    /// 3. Neither hits → `ShareMetadata.notShared`.
    func getShareMetadata(identifier: String) throws -> ShareMetadata {
        lock.lock()
        defer { lock.unlock() }
        if let fromInvitation = try shareMetadataFromInvitation(identifier: identifier) {
            return fromInvitation
        }
        if let heuristic = try rootObjectSharedHeuristic(identifier: identifier), heuristic.shared {
            return ShareMetadata(
                isShared: true,
                rootObjectType: nil,
                title: nil,
                snippet: nil,
                shareURL: nil,
                noteCount: nil,
                subfolderCount: nil,
                receivedDate: nil,
                serverShareDataPresent: heuristic.serverShareDataPresent
            )
        }
        return .notShared
    }

    private func shareMetadataFromInvitation(identifier: String) throws -> ShareMetadata? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, SQLQueries.shareMetadataByRootIdentifier, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: SQLQueries.shareMetadataByRootIdentifier,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }
        try bind(stmt: stmt, name: ":rootIdentifier", value: identifier)

        guard try nextRow(stmt) else { return nil }

        return ShareMetadata(
            isShared: true,
            rootObjectType: columnText(stmt, 0),
            title: columnText(stmt, 1),
            snippet: columnText(stmt, 2),
            shareURL: columnText(stmt, 3),
            noteCount: columnIntOptional(stmt, 4),
            subfolderCount: columnIntOptional(stmt, 5),
            receivedDate: SQLQueries.coreDataDate(columnDoubleOptional(stmt, 6)),
            serverShareDataPresent: sqlite3_column_int(stmt, 7) != 0
        )
    }

    private struct HeuristicRow {
        let shared: Bool
        let serverShareDataPresent: Bool
    }

    private func rootObjectSharedHeuristic(identifier: String) throws -> HeuristicRow? {
        let noteEnt = try entityID(for: "ICNote")
        let folderEnt = try entityID(for: "ICFolder")

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, SQLQueries.sharedRootObjectHeuristic, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: SQLQueries.sharedRootObjectHeuristic,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }
        try bind(stmt: stmt, name: ":rootIdentifier", value: identifier)
        try bind(stmt: stmt, name: ":noteEntityID", value: Int64(noteEnt))
        try bind(stmt: stmt, name: ":folderEntityID", value: Int64(folderEnt))

        guard try nextRow(stmt) else { return nil }
        return HeuristicRow(
            shared: sqlite3_column_int(stmt, 0) != 0,
            serverShareDataPresent: sqlite3_column_int(stmt, 1) != 0
        )
    }

    // MARK: - Search

    func searchNotes(
        keywords: [String],
        matchAll: Bool = false,
        limit: Int? = nil,
        sharedOnly: Bool? = nil
    ) throws -> [Note] {
        guard !keywords.isEmpty else { return [] }
        lock.lock()
        defer { lock.unlock() }

        let noteEnt = try entityID(for: "ICNote")
        let folderEnt = try entityID(for: "ICFolder")
        let accountEnt = try entityID(for: "ICAccount")

        let joiner = matchAll ? " AND " : " OR "
        let conds = (0..<keywords.count).map { i in
            "(LOWER(COALESCE(n.ZTITLE1, n.ZTITLE, '')) LIKE :kw\(i) OR LOWER(COALESCE(n.ZSNIPPET, '')) LIKE :kw\(i))"
        }.joined(separator: joiner)

        var sql = SQLQueries.listNotes + "\n  AND (\(conds))"
        if let sharedOnly {
            sql += sharedOnly
                ? "\n  AND (n.ZSERVERSHAREDATA IS NOT NULL OR n.ZZONEOWNERNAME IS NOT NULL)"
                : "\n  AND (n.ZSERVERSHAREDATA IS NULL AND n.ZZONEOWNERNAME IS NULL)"
        }
        sql += "\nORDER BY modification_date DESC"
        if let limit { sql += "\nLIMIT \(limit)" }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: sql,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }

        try bind(stmt: stmt, name: ":noteEntityID", value: Int64(noteEnt))
        try bind(stmt: stmt, name: ":folderEntityID", value: Int64(folderEnt))
        try bind(stmt: stmt, name: ":accountEntityID", value: Int64(accountEnt))
        for (i, kw) in keywords.enumerated() {
            try bind(stmt: stmt, name: ":kw\(i)", value: "%\(kw.lowercased())%")
        }

        var results: [Note] = []
        while try nextRow(stmt) {
            var note = Note(
                pk: sqlite3_column_int64(stmt, 0),
                identifier: columnText(stmt, 1) ?? "",
                title: columnText(stmt, 2) ?? "(untitled)",
                folderPK: columnInt64Optional(stmt, 3),
                folderName: columnText(stmt, 4),
                accountName: columnText(stmt, 5),
                accountIdentifier: columnText(stmt, 6),
                creationDate: SQLQueries.coreDataDate(columnDoubleOptional(stmt, 7)),
                modificationDate: SQLQueries.coreDataDate(columnDoubleOptional(stmt, 8)),
                isPinned: sqlite3_column_int(stmt, 9) != 0,
                isPasswordProtected: sqlite3_column_int(stmt, 10) != 0,
                snippet: columnText(stmt, 11),
                shared: sqlite3_column_int(stmt, 12) != 0,
                bodyText: nil,
                bodyHTML: nil
            )
            note.storeUUID = storeUUID
            results.append(note)
        }
        return results
    }

    // MARK: - Body blob

    /// A body that cannot be decoded is marked in the note. A read that fails
    /// is an error, as it is for the note itself.
    private func attachBody(to note: inout Note) throws {
        if note.isPasswordProtected {
            note.bodyDecodeError = false
            return  // locked → keep body* nil
        }
        do {
            guard let blob = try fetchBodyBlob(notePK: note.pk) else {
                note.bodyDecodeError = false
                return
            }
            if blob.encrypted {
                note.bodyDecodeError = false
                return
            }
            let (text, html) = try NoteProtobufDecoder.decode(blob.data)
            note.bodyText = text
            note.bodyHTML = html
        } catch {
            if case NotesSQLiteError.stepFailed = error { throw error }
            note.bodyDecodeError = true
        }
    }

    private struct BodyBlob {
        let data: Data
        let encrypted: Bool
    }

    private func fetchBodyBlob(notePK: Int64) throws -> BodyBlob? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, SQLQueries.noteBodyBlob, -1, &stmt, nil) == SQLITE_OK else {
            throw NotesSQLiteError.prepareFailed(
                sql: SQLQueries.noteBodyBlob,
                message: String(cString: sqlite3_errmsg(db))
            )
        }
        defer { sqlite3_finalize(stmt) }
        try bind(stmt: stmt, name: ":notePK", value: notePK)

        guard try nextRow(stmt) else { return nil }
        guard let blobPtr = sqlite3_column_blob(stmt, 0) else { return nil }
        let length = sqlite3_column_bytes(stmt, 0)
        let data = Data(bytes: blobPtr, count: Int(length))
        let encrypted = sqlite3_column_int(stmt, 1) != 0
        return BodyBlob(data: data, encrypted: encrypted)
    }

    // MARK: - Helpers

    /// Parse `x-coredata://<store-uuid>/ICFolder/p<N>` (or ICNote) and return N,
    /// or nil if the input is a bare UUID / unrecognized form.
    static func extractCoreDataPK(_ id: String?) -> Int64? {
        guard let id, id.hasPrefix("x-coredata://") else { return nil }
        guard let pRange = id.range(of: "/p", options: .backwards) else { return nil }
        let pkStr = id[pRange.upperBound...]
        return Int64(pkStr)
    }

    /// True when the statement has another row, false after the last one. Any
    /// other result is a read that failed, and not the end of the rows.
    private func nextRow(_ stmt: OpaquePointer?) throws -> Bool {
        let code = sqlite3_step(stmt)
        guard code == SQLITE_ROW || code == SQLITE_DONE else {
            throw NotesSQLiteError.stepFailed(code: code, message: String(cString: sqlite3_errmsg(db)))
        }
        return code == SQLITE_ROW
    }

    // MARK: - Named parameter binding helpers

    private func bind(stmt: OpaquePointer?, name: String, value: Int64) throws {
        let idx = sqlite3_bind_parameter_index(stmt, name)
        guard idx > 0 else { return }
        let rc = sqlite3_bind_int64(stmt, idx, value)
        guard rc == SQLITE_OK else {
            throw NotesSQLiteError.stepFailed(code: rc, message: "bind \(name)")
        }
    }

    private func bind(stmt: OpaquePointer?, name: String, value: Double) throws {
        let idx = sqlite3_bind_parameter_index(stmt, name)
        guard idx > 0 else { return }
        let rc = sqlite3_bind_double(stmt, idx, value)
        guard rc == SQLITE_OK else {
            throw NotesSQLiteError.stepFailed(code: rc, message: "bind \(name)")
        }
    }

    private func bind(stmt: OpaquePointer?, name: String, value: String) throws {
        let idx = sqlite3_bind_parameter_index(stmt, name)
        guard idx > 0 else { return }
        let rc = sqlite3_bind_text(stmt, idx, value, -1, SQLITE_TRANSIENT)
        guard rc == SQLITE_OK else {
            throw NotesSQLiteError.stepFailed(code: rc, message: "bind \(name)")
        }
    }

    private func columnText(_ stmt: OpaquePointer?, _ i: Int32) -> String? {
        guard let p = sqlite3_column_text(stmt, i) else { return nil }
        return String(cString: p)
    }

    private func columnInt64Optional(_ stmt: OpaquePointer?, _ i: Int32) -> Int64? {
        if sqlite3_column_type(stmt, i) == SQLITE_NULL { return nil }
        return sqlite3_column_int64(stmt, i)
    }

    private func columnIntOptional(_ stmt: OpaquePointer?, _ i: Int32) -> Int? {
        if sqlite3_column_type(stmt, i) == SQLITE_NULL { return nil }
        return Int(sqlite3_column_int(stmt, i))
    }

    private func columnDoubleOptional(_ stmt: OpaquePointer?, _ i: Int32) -> Double? {
        if sqlite3_column_type(stmt, i) == SQLITE_NULL { return nil }
        return sqlite3_column_double(stmt, i)
    }
}
