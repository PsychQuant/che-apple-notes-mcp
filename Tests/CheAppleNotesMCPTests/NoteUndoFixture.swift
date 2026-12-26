import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// Holds the databases of one test and deletes them with it.
final class TemporaryDirectory {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("note-undo-\(UUID().uuidString)")

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }
}

/// The test store of `openspec/specs/note-undo/spec.md`: store UUID `STORE-1`,
/// account `ACCT-1`, folders `Inbox` (PK 2) and `Archive` (PK 4), and note PK 3
/// with UUID `NOTE-3` in `Inbox`.
enum TestStore {
    static let noteID = "x-coredata://STORE-1/ICNote/p3"
    static let inboxID = "x-coredata://STORE-1/ICFolder/p2"
    static let archiveID = "x-coredata://STORE-1/ICFolder/p4"

    static func makeReader(in directory: TemporaryDirectory, storeUUID: String? = "STORE-1", dated: Bool = false) throws -> NotesStoreReader {
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        try build(at: url, storeUUID: storeUUID, dated: dated)
        return try NotesStoreReader(at: url)
    }

    private static func build(at url: URL, storeUUID: String?, dated: Bool) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }

        var statements = [
            "CREATE TABLE Z_PRIMARYKEY (Z_ENT INTEGER, Z_NAME VARCHAR)",
            "INSERT INTO Z_PRIMARYKEY VALUES (12, 'ICNote'), (14, 'ICAccount'), (15, 'ICFolder')",
            """
            CREATE TABLE ZICCLOUDSYNCINGOBJECT (
                Z_PK INTEGER PRIMARY KEY, Z_ENT INTEGER, ZIDENTIFIER VARCHAR,
                ZTITLE VARCHAR, ZTITLE1 VARCHAR, ZTITLE2 VARCHAR, ZNAME VARCHAR,
                ZFOLDER INTEGER, ZOWNER INTEGER,
                ZCREATIONDATE TIMESTAMP, ZCREATIONDATE1 TIMESTAMP,
                ZCREATIONDATE2 TIMESTAMP, ZCREATIONDATE3 TIMESTAMP,
                ZMODIFICATIONDATE TIMESTAMP, ZMODIFICATIONDATE1 TIMESTAMP,
                ZISPINNED INTEGER, ZISPASSWORDPROTECTED INTEGER, ZSNIPPET VARCHAR,
                ZSERVERSHAREDATA BLOB, ZZONEOWNERNAME VARCHAR, ZMARKEDFORDELETION INTEGER
            )
            """,
            "CREATE TABLE ZICNOTEDATA (Z_PK INTEGER PRIMARY KEY, ZNOTE INTEGER, ZDATA BLOB, ZCRYPTOTAG BLOB)",
            "INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZNAME) VALUES (1, 14, 'ACCT-1', 'Home')",
            """
            INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE2, ZOWNER)
            VALUES (2, 15, 'FOLDER-2', 'Inbox', 1), (4, 15, 'FOLDER-4', 'Archive', 1)
            """,
            """
            INSERT INTO ZICCLOUDSYNCINGOBJECT (Z_PK, Z_ENT, ZIDENTIFIER, ZTITLE1, ZFOLDER, ZISPASSWORDPROTECTED)
            VALUES (3, 12, 'NOTE-3', 'Groceries', 2, 0)
            """,
            """
            CREATE TABLE ZICINVITATION (
                Z_PK INTEGER PRIMARY KEY, ZROOTOBJECT INTEGER, ZROOTOBJECTTYPE VARCHAR, ZTITLE VARCHAR,
                ZSNIPPET VARCHAR, ZSHAREURL VARCHAR, ZNOTECOUNT INTEGER, ZSUBFOLDERCOUNT INTEGER,
                ZRECEIVEDDATE TIMESTAMP, ZSERVERSHAREDATA BLOB
            )
            """,
            "INSERT INTO ZICINVITATION (Z_PK, ZROOTOBJECT, ZTITLE) VALUES (1, 3, 'Groceries')"
        ]
        if dated {
            statements.append("UPDATE ZICCLOUDSYNCINGOBJECT SET ZCREATIONDATE1 = 1000, ZMODIFICATIONDATE1 = 2000 WHERE Z_PK = 3")
            statements.append("ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZPARENT INTEGER")
            statements.append("ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN ZSORTORDER INTEGER")
        }
        if let storeUUID {
            statements.append("CREATE TABLE Z_METADATA (Z_VERSION INTEGER PRIMARY KEY, Z_UUID VARCHAR, Z_PLIST BLOB)")
            statements.append("INSERT INTO Z_METADATA (Z_VERSION, Z_UUID) VALUES (1, '\(storeUUID)')")
        }
        for sql in statements {
            try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK, "\(String(cString: sqlite3_errmsg(db)))")
        }
    }
}

/// Stands in for Notes.app. It behaves the way Notes 27.4 did when it was tried
/// on test notes: only store-form ids exist (anything else is error -1728), a
/// deleted note stays under the same id in Recently Deleted, deleting it there
/// removes it for good, no note can be made there, and writing the body sets the
/// title to the first line.
class FakeNotes: NotesScripting, @unchecked Sendable {
    struct StoredNote: Equatable {
        var title: String
        var body: String
        var folderID: String
        var locked = false
    }

    static let trashID = "x-coredata://STORE-1/ICFolder/p9"
    /// A folder inside another one can have any name, also this one.
    static let nestedID = "x-coredata://STORE-1/ICFolder/p10"
    static let timedOut = NotesController.ControllerError.executionFailed(number: -1712, message: "AppleEvent timed out.")
    static let noSuchObject = NotesController.ControllerError.executionFailed(number: -1728, message: "Can't get object.")

    var notes: [String: StoredNote] = [
        TestStore.noteID: StoredNote(
            title: "Groceries", body: "<div>Groceries</div><div>milk</div>", folderID: TestStore.inboxID
        )
    ]
    var folders = [TestStore.inboxID: "Inbox", TestStore.archiveID: "Archive", FakeNotes.trashID: "Recently Deleted", FakeNotes.nestedID: "Recently Deleted"]
    /// Notes answers, but does not tell the folder of a note.
    var hidesFolder = false
    /// Notes tells the name of the folder, but not its id.
    var hidesFolderID = false
    /// Notes tells the name of the folder, but not what the folder is in.
    var hidesLevel = false

    /// Every id handed over by a write tool or by undo, in order.
    private(set) var writes: [String] = []
    /// Every script that `list_notes` would have sent, in order.
    private(set) var listingScripts: [String] = []
    private(set) var bodyWrites = 0
    private(set) var reads = 0
    /// Scripts that look at the folder and then delete, also those that deleted nothing.
    private(set) var deletesWithLook = 0
    var readError: NotesController.ControllerError?
    /// Runs when Notes has answered a read, as a change by hand or by sync would.
    var afterRead: (() -> Void)?
    var writeError: Error?
    /// How long Notes takes for a write that is not a create.
    var writeDelay: TimeInterval = 0
    /// Notes makes the note again, but answers with this error.
    var recreateError: Error?
    /// Notes does what a tool asks for, but its answer comes too late.
    var answersLate = false

    /// Notes never gives an id a second time.
    private var made = 0
    private func newID() -> String {
        made += 1
        return "x-coredata://STORE-1/ICNote/p\(100 + made)"
    }

    private func note(_ id: String) throws -> StoredNote {
        guard let note = notes[id] else { throw Self.noSuchObject }
        return note
    }

    private func write(_ call: String) throws {
        writes.append(call)
        if writeDelay > 0, call != "create" { Thread.sleep(forTimeInterval: writeDelay) }
        if let writeError { throw writeError }
    }

    private func answer() throws {
        if answersLate { throw Self.timedOut }
    }

    private func setBody(_ body: String, of id: String) {
        bodyWrites += 1
        notes[id]?.body = body
        let firstLine = body.components(separatedBy: "</div>")[0]
        notes[id]?.title = firstLine.replacingOccurrences(of: "<div>", with: "")
    }

    func updateNote(id: String, newTitle: String?, newBodyHTML: String?) throws -> String {
        try write("update \(id)")
        let title = try note(id).title
        if let newBodyHTML { setBody(newBodyHTML, of: id) }
        notes[id]?.title = newTitle ?? title
        try answer()
        return id
    }

    func deleteNote(id: String) throws {
        try write("delete \(id)")
        if try note(id).folderID == Self.trashID {
            notes[id] = nil
        } else {
            notes[id]?.folderID = Self.trashID
        }
        try answer()
    }

    func deleteNoteOutsideRecentlyDeleted(id: String) throws -> NotesController.DeleteOutcome {
        deletesWithLook += 1
        if let readError { return .notAsked(readError) }
        guard let folderID = notes[id]?.folderID else { return .notAsked(Self.noSuchObject) }
        if hidesFolder || hidesLevel && folders[folderID] == "Recently Deleted" { return .folderNotTold }
        if folderID == Self.trashID { return .alreadyInRecentlyDeleted }
        try deleteNote(id: id)
        return .deleted
    }

    func moveNote(id: String, toFolderName: String, account: String?) throws {
        try write("move \(id)")
        _ = try note(id)
        guard let folder = folders.first(where: { $0.value == toFolderName }) else { throw Self.noSuchObject }
        notes[id]?.folderID = folder.key
        try answer()
    }

    func moveNote(id: String, toFolderID: String) throws {
        try write("move \(id) to \(toFolderID)")
        _ = try note(id)
        guard folders[toFolderID] != nil else { throw Self.noSuchObject }
        notes[id]?.folderID = toFolderID
    }

    func noteExists(id: String) throws -> Bool { notes[id] != nil }

    func restoreNote(id: String, title: String, bodyHTML: String?) throws {
        try write("restore \(id)")
        _ = try note(id)
        if let bodyHTML { setBody(bodyHTML, of: id) }
        notes[id]?.title = title
    }

    func recreateNote(title: String, bodyHTML: String, folderID: String) throws -> String {
        try write("recreate in \(folderID)")
        guard folders[folderID] != nil else { throw Self.noSuchObject }
        guard folderID != Self.trashID else {
            throw NotesController.ControllerError.executionFailed(number: -1700, message: "Can't make a note there.")
        }
        let id = newID()
        notes[id] = StoredNote(title: title, body: bodyHTML, folderID: folderID)
        if let recreateError { throw recreateError }
        return id
    }

    func getNoteFull(id: String) throws -> NotesController.ASNoteFull {
        reads += 1
        if let readError { throw readError }
        let note = try note(id)
        defer { afterRead?() }
        return .init(
            title: note.title, bodyHTML: note.body, creationDate: nil, modificationDate: nil,
            folderName: hidesFolder ? "" : folders[note.folderID] ?? "", accountName: "Home", shared: false,
            folderID: hidesFolder || hidesFolderID ? "" : note.folderID, locked: note.locked,
            folderIsTopLevel: hidesFolder || hidesLevel ? nil : note.folderID != Self.nestedID
        )
    }

    func getNoteBody(id: String) throws -> String { try note(id).body }

    func prepareShareNote(id: String) throws { try write("share \(id)") }

    private func change(_ call: String, folder id: String) throws {
        try write("\(call) \(id)")
        guard folders[id] != nil else { throw Self.noSuchObject }
    }

    func renameFolder(id: String, newTitle: String) throws -> String {
        try change("rename folder", folder: id)
        folders[id] = newTitle
        return id
    }

    func deleteFolder(id: String) throws {
        try change("delete folder", folder: id)
        folders[id] = nil
    }

    func prepareShareFolder(id: String) throws { try change("share folder", folder: id) }

    // Not used by the note-undo tests.
    func listFolders() throws -> [NotesController.ASFolderRow] { [] }
    func createFolder(title: String, account: String?) throws -> String { "" }
    func createNote(title: String, bodyHTML: String, folder: String?, account: String?) throws -> String {
        try write("create")
        guard let folderID = folders.first(where: { $0.value == folder ?? "Inbox" })?.key else { throw Self.noSuchObject }
        let id = newID()
        notes[id] = StoredNote(title: title, body: bodyHTML, folderID: folderID)
        try answer()
        return id
    }
    func listNotesInFolder(_ folderName: String, account: String?, limit: Int?) throws -> [NotesController.ASNoteRow] {
        listingScripts.append(NoteScriptBuilder.listNotesInFolder(folderName: folderName, account: account, limit: limit))
        return []
    }
}
