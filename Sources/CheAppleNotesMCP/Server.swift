import AppKit
import Foundation
import MCP

/// MCP server for Apple Notes.app. Routes read tools to `NotesStoreReader`
/// (SQLite fast path, with AppleScript fallback) and write tools to
/// `NotesController` (AppleScript).
final class CheAppleNotesMCPServer {
    private let server: Server
    private let transport: StdioTransport
    let tools: [Tool]

    private let store: NotesStore
    private let applescript: any NotesScripting
    private let undoStack = UndoStack()
    private let keepsUndoHistory: Bool

    private let iso8601: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    convenience init(keepsUndoHistory: Bool = true) async throws {
        await self.init(store: NotesStore(accountsOutside: { try OlderNotesStore.accountNames(except: $0) }), notes: NotesController(), keepsUndoHistory: keepsUndoHistory)
    }

    /// Test-only constructor — lets unit tests inject a nil or pre-built
    /// `NotesStoreReader` so they can exercise the AppleScript-fallback and
    /// `featureRequiresSQLite` error paths without touching the real Notes
    /// store on disk. Not used by production (`main.swift` always calls `init()`).
    ///
    /// The `sqlite` parameter is applied verbatim — passing `nil` forces the
    /// FDA-missing code path regardless of the host's real capabilities.
    /// `notes` stands in for Notes.app, so write tools can be tested without it.
    convenience init(
        sqlite: NotesStoreReader?, notes: any NotesScripting = NotesController(), keepsUndoHistory: Bool = true
    ) async {
        await self.init(store: NotesStore(open: { sqlite }), notes: notes, keepsUndoHistory: keepsUndoHistory)
    }

    init(store: NotesStore, notes: any NotesScripting, keepsUndoHistory: Bool = true) async {
        self.keepsUndoHistory = keepsUndoHistory
        self.applescript = notes
        self.store = store
        self.tools = Self.defineTools()
        self.server = Server(
            name: AppVersion.name,
            version: AppVersion.current,
            capabilities: .init(tools: .init())
        )
        self.transport = StdioTransport()
        await registerHandlers()
    }

    func run() async throws {
        try await server.start(transport: transport)
        await server.waitUntilCompleted()
    }

    // MARK: - Tool definitions

    private static func defineTools() -> [Tool] {
        [
            // Folders
            Tool(
                name: "list_folders",
                description: "List all note folders of the accounts in the Notes store. Returns hierarchy with account name, folder title, folder id, and whether folder is hidden. A second text names the accounts that Notes keeps outside the store (IMAP, Exchange). Without Full Disk Access Notes gives the list, and missing_fields names what it lacks.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "account": .object([
                            "type": .string("string"),
                            "description": .string("Optional account filter (e.g., 'iCloud', 'On My Mac')")
                        ]),
                        "shared": .object([
                            "type": .string("boolean"),
                            "description": .string("Filter by shared status. true: only shared folders. false: only unshared. Omit for no filter.")
                        ])
                    ])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),
            Tool(
                name: "create_folder",
                description: "Create a new note folder. Account is optional; defaults to default account when omitted.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "title": .object(["type": .string("string"), "description": .string("Folder name")]),
                        "account": .object(["type": .string("string"), "description": .string("Account name (iCloud / On My Mac). Optional.")])
                    ]),
                    "required": .array([.string("title")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "update_folder",
                description: "Rename an existing folder.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Folder id, as list_folders or create_folder returns it")]),
                        "title": .object(["type": .string("string"), "description": .string("New folder name")])
                    ]),
                    "required": .array([.string("id"), .string("title")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "delete_folder",
                description: "Delete an empty folder. A folder that has notes or another folder in it is an error, and nothing is deleted.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Folder id, as list_folders or create_folder returns it")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: true, openWorldHint: false)
            ),

            // Notes
            Tool(
                name: "list_notes",
                description: "List notes with optional filters (folder, account, pinned, locked, date range). Without Full Disk Access Notes gives the list: then only folder (default Notes), account and limit work, any other filter is an error, and missing_fields names what a note lacks. With it, a second text names the accounts that are not in the Notes store.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "folder": .object(["type": .string("string"), "description": .string("Folder name to filter by. The notes of every folder with this name are listed; account narrows it to one account. With Full Disk Access, folder_id counts instead when both are given.")]),
                        "folder_id": .object(["type": .string("string"), "description": .string("Folder id (exact match)")]),
                        "account": .object(["type": .string("string"), "description": .string("Account name filter")]),
                        "pinned": .object(["type": .string("boolean"), "description": .string("Only pinned (true) or only unpinned (false)")]),
                        "locked": .object(["type": .string("boolean"), "description": .string("Only locked / only unlocked")]),
                        "created_after": .object(["type": .string("string"), "description": .string("ISO 8601 date with a time and a time zone, for example 2030-01-01T00:00:00Z (created on or after)")]),
                        "created_before": .object(["type": .string("string"), "description": .string("ISO 8601 date with a time and a time zone, for example 2030-01-01T00:00:00Z (created on or before, to the end of that second)")]),
                        "modified_after": .object(["type": .string("string"), "description": .string("ISO 8601 date with a time and a time zone, for example 2030-01-01T00:00:00Z (modified on or after)")]),
                        "modified_before": .object(["type": .string("string"), "description": .string("ISO 8601 date with a time and a time zone, for example 2030-01-01T00:00:00Z (modified on or before, to the end of that second)")]),
                        "include_body": .object(["type": .string("boolean"), "description": .string("Include body_text + body_html. Default false (metadata only).")]),
                        "limit": .object(["type": .string("integer"), "minimum": .int(0), "description": .string("Max rows to return, 0 or more")]),
                        "sort": .object(["type": .string("string"), "enum": .array([.string("asc"), .string("desc")]), "description": .string("Sort by modification date (default desc)")]),
                        "shared": .object(["type": .string("boolean"), "description": .string("Filter by shared status. true: only shared notes. false: only unshared. Omit for no filter.")])
                    ])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),
            Tool(
                name: "list_notes_quick",
                description: "Common preset ranges: 'recent' (last 30d), 'today', 'this_week', 'pinned'. A second text names the accounts that Notes keeps outside the store (IMAP, Exchange).",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "range": .object([
                            "type": .string("string"),
                            "enum": .array([.string("recent"), .string("today"), .string("this_week"), .string("pinned")]),
                            "description": .string("Preset range")
                        ]),
                        "limit": .object(["type": .string("integer"), "minimum": .int(0), "description": .string("Max rows, 0 or more")]),
                        "include_body": .object(["type": .string("boolean"), "description": .string("Include body")])
                    ]),
                    "required": .array([.string("range")])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),
            Tool(
                name: "get_note",
                description: "Fetch a single note by id with full body (text + HTML) and metadata. Locked notes return metadata only. When SQLite is available, body_html is an approximation without formatting, lists or images, and can lag a few seconds behind a write; do not write it back with update_note if the formatting matters.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Note id, as returned by list_notes, get_note or create_note. The note's uuid also works when SQLite is available.")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),
            Tool(
                name: "create_note",
                description: "Create a new note. Provide body_text OR body_html (not both). Folder and account are optional — defaults to the default folder of the default account.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "title": .object(["type": .string("string"), "description": .string("Note title")]),
                        "body_text": .object(["type": .string("string"), "description": .string("Plain text body (will be wrapped in <div>). Mutually exclusive with body_html.")]),
                        "body_html": .object(["type": .string("string"), "description": .string("HTML body. Mutually exclusive with body_text.")]),
                        "folder": .object(["type": .string("string"), "description": .string("Folder name")]),
                        "account": .object(["type": .string("string"), "description": .string("Account name (iCloud / On My Mac)")])
                    ]),
                    "required": .array([.string("title")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "update_note",
                description: "Update a note's title and/or body. Only fields provided are changed: with a body alone the note keeps its title, also when the first line of the body is another text. Replacing the body removes the attachments of the note, and undo does not bring them back. The result says whether undo can restore the old values (undo_available) and what it may not bring back (undo_limit).",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Note id, as returned by list_notes, get_note or create_note. The note's uuid also works when SQLite is available.")]),
                        "title": .object(["type": .string("string"), "description": .string("New title (optional)")]),
                        "body_text": .object(["type": .string("string"), "description": .string("New plaintext body")]),
                        "body_html": .object(["type": .string("string"), "description": .string("New HTML body")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "delete_note",
                description: "Move a note to Recently Deleted. undo puts it back in the folder it was in. A note that is already in Recently Deleted is deleted permanently. A note that goes there by itself during the call stays there, and the answer has deleted: false. When the server cannot find out where the note is, nothing is deleted and the call is an error.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Note id, as returned by list_notes, get_note or create_note. The note's uuid also works when SQLite is available.")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: true, openWorldHint: false)
            ),
            Tool(
                name: "move_note",
                description: "Move a note to a different folder.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Note id, as returned by list_notes, get_note or create_note. The note's uuid also works when SQLite is available.")]),
                        "folder": .object(["type": .string("string"), "description": .string("Destination folder name")]),
                        "account": .object(["type": .string("string"), "description": .string("Destination account (optional)")])
                    ]),
                    "required": .array([.string("id"), .string("folder")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),

            // Search
            Tool(
                name: "search_notes",
                description: "Search notes by keyword(s). Matches in title and snippet. Use match_mode='all' to require all keywords. A second text names the accounts that Notes keeps outside the store (IMAP, Exchange).",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "keyword": .object(["type": .string("string"), "description": .string("Single keyword")]),
                        "keywords": .object(["type": .string("array"), "description": .string("Multiple keywords")]),
                        "match_mode": .object(["type": .string("string"), "enum": .array([.string("any"), .string("all")]), "description": .string("any (OR) or all (AND). Default any.")]),
                        "limit": .object(["type": .string("integer"), "minimum": .int(0), "description": .string("Max rows, 0 or more")]),
                        "shared": .object(["type": .string("boolean"), "description": .string("Filter by shared status. true: only shared notes. false: only unshared. Omit for no filter.")])
                    ])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),

            // Share workflow (#4 Phase 3)
            Tool(
                name: "prepare_share_note",
                description: "Activate Notes.app, show the specified note, and open the File → Share Note... menu so the user can complete the invitation manually. This tool DOES NOT auto-fill invitees, select permissions, or send — those steps are the user's responsibility. Returns {prepared: true, id}.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Note id, as returned by list_notes, get_note or create_note. The note's uuid also works when SQLite is available.")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: true)
            ),
            Tool(
                name: "prepare_share_folder",
                description: "Folder variant of prepare_share_note: activate Notes.app, show the folder, and open the File → Share Folder... menu. User completes the invitation manually. Returns {prepared: true, id}.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "id": .object(["type": .string("string"), "description": .string("Folder id, as list_folders or create_folder returns it")])
                    ]),
                    "required": .array([.string("id")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: true)
            ),

            // Share metadata
            Tool(
                name: "get_share_metadata",
                description: "Read CloudKit share metadata for a note or folder from ZICINVITATION. Returns {isShared: false} when the item is not shared. Requires Full Disk Access (SQLite only — no AppleScript fallback per spec).",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "identifier": .object(["type": .string("string"), "description": .string("Id or uuid of a note, as returned by list_notes or get_note, or the UUID of a folder")])
                    ]),
                    "required": .array([.string("identifier")])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),

            // Batch
            Tool(
                name: "create_notes_batch",
                description: "Create multiple notes, in the order given. If one fails, the tool stops there; the error says which notes were made (ids) and which entry of notes failed (failed_index, counted from 0), and the notes that were made stay. undo reverts them one at a time, up to the last 50.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "notes": .object([
                            "type": .string("array"),
                            "description": .string("Array of {title, body_text?, body_html?, folder?, account?}")
                        ])
                    ]),
                    "required": .array([.string("notes")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "move_notes_batch",
                description: "Move multiple notes to the same destination folder, in the order given. If one fails, the tool stops there, and the error says which notes were moved, which one failed and which were not tried. undo does not cover this tool.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "ids": .object(["type": .string("array"), "description": .string("Array of note ids, in the forms that delete_note takes")]),
                        "folder": .object(["type": .string("string"), "description": .string("Destination folder")]),
                        "account": .object(["type": .string("string"), "description": .string("Destination account")])
                    ]),
                    "required": .array([.string("ids"), .string("folder")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "delete_notes_batch",
                description: "Delete multiple notes, in the order given. Notes moves them to Recently Deleted; an account that has none, such as one outside iCloud, deletes them permanently. A note that is already in Recently Deleted stays there and is named in already_in_recently_deleted; a note that is named twice counts once. If one fails, the tool stops there, and the error says which notes were deleted, which one failed and which were not tried. undo does not cover this tool.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([
                        "ids": .object(["type": .string("array"), "description": .string("Array of note ids, in the forms that delete_note takes")])
                    ]),
                    "required": .array([.string("ids")])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: true, openWorldHint: false)
            ),

            // Undo/redo
            Tool(
                name: "undo",
                description: "Undo the most recent create_note, update_note, delete_note or move_note of this server process. create_notes_batch counts as one create for each note, so undo reverts one of its notes at a time. Undo of update_note writes the old title and body over any later edit of them. undone is false, with a reason, when Notes cannot restore the old state, and for a change that Notes did not confirm, because it is not known whether that change was made.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([:])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "redo",
                description: "Redo the most recently undone operation. The next undo restores the note as it was just before the redo. When Notes does not tell what that is, nothing is changed: redone is false with a reason, or the call is an error. The redo of a delete is also refused when the note is already in Recently Deleted, because deleting it there would be permanent. After an error, or a redo that is refused, there is nothing left to redo.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([:])
                ]),
                annotations: .init(readOnlyHint: false, destructiveHint: false, openWorldHint: false)
            ),
            Tool(
                name: "undo_history",
                description: "List the in-memory undo history.",
                inputSchema: .object([
                    "type": .string("object"),
                    "properties": .object([:])
                ]),
                annotations: .init(readOnlyHint: true, openWorldHint: false)
            ),
        ]
    }

    /// The arguments that the schema of the tool declares as text.
    func textArguments(of tool: String) -> Set<String> {
        Set(argumentTypes(of: tool).filter { $0.value == "string" }.keys)
    }

    /// The fields of an entry of `notes` of `create_notes_batch`; all of them are text.
    static let noteEntryFields: Set = ["title", "body_text", "body_html", "folder", "account"]

    /// The names of the arguments that the tool has, or nil when there is no such tool.
    func argumentNames(of tool: String) -> Set<String>? {
        declaredArguments(of: tool).map { Set($0.keys) }
    }

    private func declaredArguments(of tool: String) -> [String: Value]? {
        guard let tool = tools.first(where: { $0.name == tool }) else { return nil }
        guard case .object(let schema) = tool.inputSchema, case .object(let properties)? = schema["properties"] else { return [:] }
        return properties
    }

    /// The types that the schema of the tool declares for its arguments.
    private func argumentTypes(of tool: String) -> [String: String] {
        (declaredArguments(of: tool) ?? [:]).compactMapValues { property in
            guard case .object(let fields) = property, case .string(let type)? = fields["type"] else { return nil }
            return type
        }
    }

    // MARK: - Handler wiring

    private func registerHandlers() async {
        await server.withMethodHandler(ListTools.self) { [tools] _ in
            ListTools.Result(tools: tools)
        }
        await server.withMethodHandler(CallTool.self) { [weak self] params in
            guard let self else {
                return CallTool.Result(content: [.text("Server unavailable")], isError: true)
            }
            return await self.handleToolCall(name: params.name, arguments: params.arguments ?? [:])
        }
    }

    func handleToolCall(name: String, arguments: [String: Value]) async -> CallTool.Result {
        do {
            let result = try await executeToolCall(name: name, arguments: arguments)
            return CallTool.Result(content: [.text(result)] + (notice(after: name, arguments: arguments).map { [.text($0)] } ?? []))
        } catch {
            return CallTool.Result(content: [.text("Error: \(error.localizedDescription)")], isError: true)
        }
    }

    /// What the list that a tool just gave from the store does not have. It is not
    /// a part of the list, whose form is as it was.
    func notice(after tool: String, arguments: [String: Value]) -> String? {
        guard ["list_folders", "list_notes", "list_notes_quick", "search_notes"].contains(tool) else { return nil }
        // A name that the tool does not have changed nothing in the list, so it changes nothing here.
        let own = textArguments(of: tool)
        let given = arguments.filter { own.contains($0.key) }.compactMapValues(\.stringValue)
        guard given["folder_id"] == nil, (try? store.reader()) != nil else { return nil }
        return accountsNotRead(for: given["account"])
    }

    /// Notes has some accounts outside the store. Asking Notes for their folders
    /// would make every list wait for it, so an answer names the accounts.
    private func accountsNotRead(for account: String?) -> String? {
        do {
            let names = try store.accountsOutside(Set(store.reader()?.listAccounts().map(\.identifier) ?? []))
            guard !names.isEmpty, account.map(names.contains) ?? true else { return nil }
            return "Notes keeps other accounts outside the store that this server reads, and this answer has no folders and no notes of them: \(names.joined(separator: ", "))."
        } catch {
            return "Notes can have accounts that are not in the store that this server reads, and it could not be checked: \(error.localizedDescription)"
        }
    }

    func executeToolCall(name: String, arguments: [String: Value]) async throws -> String {
        // The MCP library decodes a text such as "data: 5, 6" as data. The text cannot be made again from that,
        // and `stringValue` is nil for it, so the tools would take it as not given.
        if let lost = Value.object(arguments).pathOfData() {
            throw NotesServerError.invalidArgument(
                "\(lost) looks like a data URL (data:…,…), and such a text does not arrive as it was sent. Nothing was done. A text that does not begin with \"data:\" arrives."
            )
        }
        try Self.refuseNotText(textArguments(of: name), in: arguments)
        try Self.refuseWrongType(argumentTypes(of: name), in: arguments)
        try refuseTooSmall(of: name, in: arguments)
        try refuseOtherChoices(of: name, in: arguments)
        switch name {
        case "list_folders":       return try handleListFolders(arguments)
        case "list_notes":         return try handleListNotes(arguments)
        case "list_notes_quick":   return try handleListNotesQuick(arguments)
        case "get_note":           return try handleGetNote(arguments)
        case "search_notes":       return try handleSearchNotes(arguments)
        case "get_share_metadata": return try handleGetShareMetadata(arguments)
        case "prepare_share_note": return try handlePrepareShareNote(arguments)
        case "prepare_share_folder": return try handlePrepareShareFolder(arguments)
        default:
            // Calls can overlap: the SDK handles every request in a task of its
            // own. The main thread takes one of these at a time, so that no other
            // write or undo changes the undo history while one waits for Notes.
            return try NotesController.onMainThread { try executeChange(name: name, arguments: arguments) }
        }
    }

    /// The tools that change notes or folders, and those that use the undo history.
    private func executeChange(name: String, arguments: [String: Value]) throws -> String {
        switch name {
        case "create_folder":      return try handleCreateFolder(arguments)
        case "update_folder":      return try handleUpdateFolder(arguments)
        case "delete_folder":      return try handleDeleteFolder(arguments)
        case "create_note":        return try handleCreateNote(arguments)
        case "update_note":        return try handleUpdateNote(arguments)
        case "delete_note":        return try handleDeleteNote(arguments)
        case "move_note":          return try handleMoveNote(arguments)
        case "create_notes_batch": return try handleCreateNotesBatch(arguments)
        case "move_notes_batch":   return try handleMoveNotesBatch(arguments)
        case "delete_notes_batch": return try handleDeleteNotesBatch(arguments)
        case "undo":               return try handleUndo()
        case "redo":               return try handleRedo()
        case "undo_history":       return handleUndoHistory()
        default:
            throw NotesServerError.unknownTool(name)
        }
    }

    // MARK: - Handlers: folders

    private func handleListFolders(_ args: [String: Value]) throws -> String {
        let accountFilter = args["account"]?.stringValue
        var sharedOnly: Bool? = nil
        if case .bool(let b)? = args["shared"] { sharedOnly = b }

        if let sqlite = try store.reader() {
            let folders = try sqlite.listFolders(sharedOnly: sharedOnly)
                .filter { accountFilter == nil || $0.accountName == accountFilter }
            return jsonify(folders.map(folderToDict))
        }
        // AppleScript fallback — refuse to silently drop the shared filter.
        // The heuristic lives in SQLite; without FDA we cannot honor it.
        if sharedOnly != nil {
            throw NotesServerError.featureRequiresSQLite("list_folders shared filter")
        }
        let rows = try applescript.listFolders()
            .filter { accountFilter == nil || $0.accountName == accountFilter }
        let dicts = rows.map { row -> [String: Any] in
            [
                "id": row.folderID,
                "title": row.folderName,
                "account_name": row.accountName,
                "shared": row.shared,
                "source": "applescript",
                "missing_fields": ["is_hidden", "parent_pk", "sort_order"]
            ]
        }
        return jsonify(dicts)
    }

    private func handleCreateFolder(_ args: [String: Value]) throws -> String {
        let title = try requireString(args, "title")
        let account = args["account"]?.stringValue
        let id = try applescript.createFolder(title: title, account: account)
        store.checkpoint()
        return jsonify(["id": id, "title": title, "account": account ?? ""])
    }

    private func handleUpdateFolder(_ args: [String: Value]) throws -> String {
        let id = try requireString(args, "id")
        let title = try requireString(args, "title")
        _ = try applescript.renameFolder(id: folderIDForNotes(id), newTitle: title)
        store.checkpoint()
        return jsonify(["id": id, "title": title])
    }

    private func handleDeleteFolder(_ args: [String: Value]) throws -> String {
        let id = try requireString(args, "id")
        try applescript.deleteFolder(id: folderIDForNotes(id))
        store.checkpoint()
        return jsonify(["id": id, "deleted": true])
    }

    // MARK: - Handlers: notes

    private func handleListNotes(_ args: [String: Value]) throws -> String {
        var options = NotesStoreReader.NoteListOptions()
        options.folderIdentifier = args["folder_id"]?.stringValue
        options.accountName = args["account"]?.stringValue
        if case .bool(let b)? = args["pinned"] { options.pinned = b }
        if case .bool(let b)? = args["locked"] { options.locked = b }
        options.createdAfter = try dateFilter(args, "created_after")
        options.createdBefore = try dateFilter(args, "created_before")
        options.modifiedAfter = try dateFilter(args, "modified_after")
        options.modifiedBefore = try dateFilter(args, "modified_before")
        if case .int(let n)? = args["limit"] { options.limit = n }
        if case .bool(let b)? = args["include_body"] { options.includeBody = b }
        if args["sort"]?.stringValue == "asc" { options.sortDescending = false }
        if case .bool(let b)? = args["shared"] { options.sharedOnly = b }

        // Asked once: the permission can be given while the call runs.
        let sqlite = try store.reader()
        // Several folders can have the name, in other accounts or inside other folders.
        if let folderName = args["folder"]?.stringValue, options.folderIdentifier == nil {
            if let sqlite {
                let matches = try sqlite.listFolders().filter {
                    $0.title == folderName
                        && (options.accountName == nil || $0.accountName == options.accountName)
                }
                // Without a folder there is no filter, and the answer would have the notes of every folder.
                guard !matches.isEmpty else {
                    let account = options.accountName.map { " in the account \"\($0)\"" } ?? ""
                    let notRead = accountsNotRead(for: options.accountName).map { " " + $0 } ?? ""
                    throw NotesServerError.invalidArgument("There is no folder named \"\(folderName)\"\(account).\(notRead)")
                }
                options.folderPKs = matches.map(\.pk)
            }
        }

        if let sqlite {
            let notes = try sqlite.listNotes(options: options)
            return jsonify(notes.map(noteToDict))
        }

        // The list from Notes cannot honour these. Without them it would answer a wider question.
        for name in Self.needsStore where args[name] != nil && args[name] != .null {
            throw NotesServerError.featureRequiresSQLite("list_notes \(name) filter")
        }
        if options.includeBody { throw NotesServerError.featureRequiresSQLite("list_notes include_body") }
        let folder = args["folder"]?.stringValue ?? "Notes"
        let rows = try applescript.listNotesInFolder(
            folder, account: options.accountName, limit: options.limit
        )
        return jsonify(rows.map { row -> [String: Any] in
            fromNotes(
                ["id": row.id, "title": row.title, "folder": folder, "shared": row.shared],
                created: row.creationDate, modified: row.modificationDate,
                missing: ["account", "locked", "pinned", "snippet", "uuid"]
            )
        })
    }

    /// The arguments of `list_notes` that only the store can honour, and `include_body`.
    private static let needsStore = [
        "folder_id", "pinned", "locked", "created_after", "created_before", "modified_after", "modified_before", "shared", "sort"
    ]

    /// A note that Notes gave, with the names that `noteToDict` has for its fields and
    /// a list of those that an answer from the store has and this one does not.
    private func fromNotes(_ fields: [String: Any], created: Date?, modified: Date?, missing: [String]) -> [String: Any] {
        var dict = fields
        var missing = missing
        for (name, date) in [("created_at", created), ("modified_at", modified)] {
            if let date { dict[name] = time(date) } else { missing.append(name) }
        }
        dict["source"] = "applescript"
        dict["missing_fields"] = missing.sorted()
        return dict
    }

    private func handleListNotesQuick(_ args: [String: Value]) throws -> String {
        let range = try requireString(args, "range")
        var options = NotesStoreReader.NoteListOptions()
        if case .int(let n)? = args["limit"] { options.limit = n }
        if case .bool(let b)? = args["include_body"] { options.includeBody = b }

        let now = Date()
        let cal = Calendar.current
        switch range {
        case "recent":
            options.modifiedAfter = cal.date(byAdding: .day, value: -30, to: now)
        case "today":
            options.modifiedAfter = cal.startOfDay(for: now)
        case "this_week":
            options.modifiedAfter = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
        case "pinned":
            options.pinned = true
        default:
            throw NotesServerError.invalidArgument("range must be recent/today/this_week/pinned")
        }

        if let sqlite = try store.reader() {
            let notes = try sqlite.listNotes(options: options)
            return jsonify(notes.map(noteToDict))
        }
        throw NotesServerError.featureRequiresSQLite("list_notes_quick")
    }

    private func handleGetNote(_ args: [String: Value]) throws -> String {
        let id = try requireNoteID(args)
        if let sqlite = try store.reader(), let note = try sqlite.getNote(identifier: id) {
            var dict = noteToDict(note)
            // If body decode failed, fill via AppleScript
            if note.bodyDecodeError {
                if let html = try? applescript.getNoteBody(id: id) {
                    dict["body_html"] = html
                    dict["body_text"] = BodyHTMLRenderer.htmlToPlaintext(html)
                    dict["body_decode_error"] = false
                    dict["body_source"] = "applescript_fallback"
                }
            }
            return jsonify(dict)
        }
        // AppleScript fallback — fetch title + metadata + body in one roundtrip.
        let full = try applescript.getNoteFull(id: id)
        var result = fromNotes(
            [
                "id": id, "title": full.title, "folder": full.folderName, "account": full.accountName,
                "shared": full.shared, "locked": full.locked
            ],
            created: full.creationDate, modified: full.modificationDate, missing: ["pinned", "snippet", "uuid"]
        )
        if !full.locked {
            result["body_html"] = full.bodyHTML
            result["body_text"] = BodyHTMLRenderer.htmlToPlaintext(full.bodyHTML)
        }
        return jsonify(result)
    }

    private func handleCreateNote(_ args: [String: Value]) throws -> String {
        let title = try requireString(args, "title")
        let bodyHTML = try BodyFormatter.resolve(
            bodyText: args["body_text"]?.stringValue,
            bodyHTML: args["body_html"]?.stringValue
        )
        let folder = args["folder"]?.stringValue
        let account = args["account"]?.stringValue

        let id = try change(.unnamedCreate, old: nil) {
            try applescript.createNote(title: title, bodyHTML: bodyHTML, folder: folder, account: account)
        }
        undoStack.record(.create(id: id))
        store.checkpoint()
        return jsonify([
            "id": id, "title": title, "folder": folder ?? "", "account": account ?? ""
        ] as [String: Any])
    }

    private func handleUpdateNote(_ args: [String: Value]) throws -> String {
        let id = try requireNoteID(args)
        let newTitle = args["title"]?.stringValue
        let bodyText = args["body_text"]?.stringValue
        let bodyHTML = args["body_html"]?.stringValue

        var newBodyHTML: String? = nil
        if bodyText != nil || bodyHTML != nil {
            newBodyHTML = try BodyFormatter.resolve(bodyText: bodyText, bodyHTML: bodyHTML)
        }
        guard newTitle != nil || newBodyHTML != nil else {
            throw NotesServerError.invalidArgument("update_note needs a title, body_text or body_html")
        }

        let before = readBeforeWrite(id)
        _ = try change(.updated(id), old: before) {
            try applescript.updateNote(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML)
        }
        return finishWrite(
            updateOperation(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML, before: before),
            result: ["id": id, "updated": true]
        )
    }

    private func updateOperation(
        id: String, newTitle: String?, newBodyHTML: String?, before: Result<NoteSnapshot, Error>
    ) -> UndoStack.Operation {
        undoable(.updated(id), before) { before in
            if newBodyHTML != nil && before.bodyHTML == nil {
                throw UndoUnavailable(reason: "the note is locked, so its content could not be read before the change")
            }
            return .update(
                id: id, oldTitle: before.title, oldBodyHTML: before.bodyHTML,
                newTitle: newTitle, newBodyHTML: newBodyHTML
            )
        }
    }

    private func handleDeleteNote(_ args: [String: Value]) throws -> String {
        let id = try requireNoteID(args)
        let before: NoteSnapshot
        do { before = try applescript.snapshot(of: id) } catch { throw Self.notDeleted(error) }
        guard let isGone = before.isInRecentlyDeleted else { throw Self.notDeleted(Self.folderNotTold) }
        guard isGone || before.folderID != nil else { throw Self.notDeleted(Self.folderIDNotTold) }
        var outcome = NotesController.DeleteOutcome.deleted
        try change(.deleted(id), old: .success(before)) {
            // Deleting a note that is in Recently Deleted is permanent. That is done only
            // when the note was read there.
            if isGone {
                try applescript.deleteNote(id: id)
            } else {
                outcome = try applescript.deleteNoteOutsideRecentlyDeleted(id: id)
            }
        }
        switch outcome {
        case .deleted: break
        case .alreadyInRecentlyDeleted:
            return jsonify([
                "id": id, "deleted": false,
                "reason": "the note went to Recently Deleted just after it was read, so nothing was deleted. Another delete_note would delete it permanently.",
                "undo_available": false, "undo_unavailable_reason": "delete_note changed nothing"
            ] as [String: Any])
        case .folderNotTold: throw Self.notDeleted(Self.folderNotTold)
        case .notAsked(let error): throw Self.notDeleted(error)
        }
        return finishWrite(deleteOperation(id: id, before: .success(before)), result: ["id": id, "deleted": true])
    }

    private static let folderNotTold = NotesController.ControllerError.unexpectedResult("Notes did not say which folder the note is in.")
    private static let folderIDNotTold = NotesController.ControllerError.unexpectedResult("Notes did not give the id of the folder the note is in.")

    /// The error of a `delete_note` that could not find out where the note is and sent no delete.
    private static func notDeleted(_ error: Error) -> Error {
        func advised(_ text: String) -> String {
            "\(text)\(text.hasSuffix(".") ? "" : ".") Nothing was deleted, because the note could be in Recently Deleted, where a delete is permanent. Look in Notes where it is, then try again later or delete it there: another delete_note could delete it permanently."
        }
        switch error as? NotesController.ControllerError {
        case .executionFailed(let number, let message) where number != -1728:
            return NotesController.ControllerError.executionFailed(number: number, message: advised(message))
        case .unexpectedResult(let detail): return NotesController.ControllerError.unexpectedResult(advised(detail))
        // There is no such note, or the script has an error of its own and says that nothing was done.
        case .executionFailed, .notCompiled, nil: return error
        }
    }

    private func deleteOperation(id: String, before: Result<NoteSnapshot, Error>) -> UndoStack.Operation {
        undoable(.deleted(id), before) { before in
            if before.isInRecentlyDeleted == true { throw Self.alreadyGone }
            guard let folderID = before.folderID, before.isInRecentlyDeleted != nil else { throw Self.folderUnknown }
            return .delete(
                id: id, title: before.title, bodyHTML: before.bodyHTML, folderID: folderID
            )
        }
    }

    private func handleMoveNote(_ args: [String: Value]) throws -> String {
        let id = try requireNoteID(args)
        let folder = try requireString(args, "folder")
        let account = args["account"]?.stringValue

        let description = UndoStack.Description.moved(id, to: folder)
        // A move loses no content, so the note is read only for undo.
        let operation = !keepsUndoHistory ? .notCaptured(description: description, reason: Self.noHistory)
            : moveOperation(id: id, toFolder: folder, account: account, before: readBeforeWrite(id))
        try change(description, old: nil) { try applescript.moveNote(id: id, toFolderName: folder, account: account) }
        return finishWrite(operation, result: ["id": id, "moved_to": folder])
    }

    private func moveOperation(
        id: String, toFolder folder: String, account: String?, before: Result<NoteSnapshot, Error>
    ) -> UndoStack.Operation {
        undoable(.moved(id, to: folder), before) { before in
            guard let folderID = before.folderID else { throw Self.folderUnknown }
            return .move(id: id, fromFolderID: folderID, toFolder: folder, toAccount: account)
        }
    }

    private static let alreadyGone = UndoUnavailable(reason: "the note was already in Recently Deleted, so deleting it is permanent")

    private static let folderUnknown = UndoUnavailable(reason: "Notes did not say which folder the note is in")

    private static let noHistory = "each --cli call is a process of its own, and the undo history ends with it"

    /// What the note is like now. A read that fails does not stop the write.
    private func readBeforeWrite(_ id: String) -> Result<NoteSnapshot, Error> {
        Result { try applescript.snapshot(of: id) }
    }

    /// Build the operation that undo needs from what the note was like before
    /// the write, or record why undo is not available.
    private func undoable(
        _ description: UndoStack.Description, _ before: Result<NoteSnapshot, Error>, _ make: (NoteSnapshot) throws -> UndoStack.Operation
    ) -> UndoStack.Operation {
        do {
            return try make(before.get())
        } catch let error as UndoUnavailable {
            return .notCaptured(description: description, reason: error.reason)
        } catch {
            let reason = "the note could not be read before the change: \(error.localizedDescription)"
            return .notCaptured(description: description, reason: reason)
        }
    }

    /// Ask Notes for one change. When it does not confirm it, the change may
    /// have been made: the history then keeps a step for it, so that undo does
    /// not pass over it to an older change, and the error says so.
    /// - Parameter old: the note before the change; nil when the change cannot lose its content.
    private func change<T>(
        _ description: UndoStack.Description, old: Result<NoteSnapshot, Error>?, _ write: () throws -> T
    ) throws -> T {
        do {
            return try write()
        } catch where NotesController.mayHaveBeenDone(error) {
            let content = try? old?.get().content
            undoStack.record(.outcomeUnknown(description: description, old: content))
            store.checkpoint()
            throw OutcomeUnknown(cause: error, details: content.map { jsonify($0.fields) })
        }
    }

    /// Record a write that worked, and tell the caller whether undo can revert it.
    private func finishWrite(_ operation: UndoStack.Operation, result: [String: Any]) -> String {
        undoStack.record(operation)
        store.checkpoint()
        var unavailable: String?
        if case .notCaptured(_, let reason, _) = operation { unavailable = reason }
        if !keepsUndoHistory { unavailable = Self.noHistory }

        var result = result
        result["undo_available"] = unavailable == nil
        result["undo_unavailable_reason"] = unavailable
        if unavailable == nil { result["undo_limit"] = operation.undoLimit }
        return jsonify(result)
    }

    // MARK: - Handlers: search

    private func handleSearchNotes(_ args: [String: Value]) throws -> String {
        var keywords: [String] = []
        if let single = args["keyword"]?.stringValue, !single.isEmpty {
            keywords.append(single)
        }
        if case .array(let arr)? = args["keywords"] {
            for (index, entry) in arr.enumerated() where entry != .null {
                // Without this keyword the search would be another one.
                guard let text = entry.stringValue else {
                    throw NotesServerError.invalidArgument("keywords[\(index)] is not text. Nothing was done.")
                }
                keywords.append(text)
            }
        }
        guard !keywords.isEmpty else {
            throw NotesServerError.invalidArgument("provide 'keyword' or 'keywords'")
        }
        let matchAll = args["match_mode"]?.stringValue == "all"
        var limit: Int? = nil
        if case .int(let n)? = args["limit"] { limit = n }
        var sharedOnly: Bool? = nil
        if case .bool(let b)? = args["shared"] { sharedOnly = b }

        if let sqlite = try store.reader() {
            let results = try sqlite.searchNotes(
                keywords: keywords,
                matchAll: matchAll,
                limit: limit,
                sharedOnly: sharedOnly
            )
            return jsonify(results.map(noteToDict))
        }
        throw NotesServerError.featureRequiresSQLite("search_notes")
    }

    // MARK: - Handlers: share metadata

    private func handleGetShareMetadata(_ args: [String: Value]) throws -> String {
        let identifier = try requireString(args, "identifier")
        guard let sqlite = try store.reader() else {
            throw NotesServerError.featureRequiresSQLite("get_share_metadata")
        }
        // ZICINVITATION.ZROOTOBJECT joins by ZIDENTIFIER (UUID). An x-coredata://
        // URL is translated when it names a note in the store. Any other URL is
        // refused: answering {isShared:false} for a shared item would be a false
        // negative; be loud.
        if identifier.lowercased().hasPrefix("x-coredata://") {
            if let note = try sqlite.getNote(identifier: identifier, includeBody: false) {
                return jsonify(try sqlite.getShareMetadata(identifier: note.identifier).asDictionary())
            }
            throw NotesServerError.invalidArgument(
                "get_share_metadata requires the id or uuid of a note as list_notes/get_note return them, or the raw ZIDENTIFIER UUID of a folder; no note in the store has the x-coredata:// URL \(identifier)"
            )
        }
        let metadata = try sqlite.getShareMetadata(identifier: identifier)
        return jsonify(metadata.asDictionary())
    }

    // MARK: - Handlers: share workflow (#4)

    private func handlePrepareShareNote(_ args: [String: Value]) throws -> String {
        let id = try requireString(args, "id")
        try applescript.prepareShareNote(id: requireNoteID(args))
        return jsonify(["prepared": true, "id": id] as [String: Any])
    }

    private func handlePrepareShareFolder(_ args: [String: Value]) throws -> String {
        let id = try requireString(args, "id")
        try applescript.prepareShareFolder(id: folderIDForNotes(id))
        return jsonify(["prepared": true, "id": id] as [String: Any])
    }

    // MARK: - Handlers: batch

    private func handleCreateNotesBatch(_ args: [String: Value]) throws -> String {
        guard case .array(let notesArr)? = args["notes"] else {
            throw NotesServerError.invalidArgument("notes must be an array")
        }
        var entries: [(title: String, bodyHTML: String, folder: String?, account: String?)] = []
        for v in notesArr {
            guard case .object(let obj) = v else {
                throw NotesServerError.invalidArgument("notes[] must contain objects")
            }
            try Self.refuseNotText(Self.noteEntryFields, in: obj, at: "notes[\(entries.count)].")
            let title = obj["title"]?.stringValue ?? "Untitled"
            let bodyHTML = try BodyFormatter.resolve(
                bodyText: obj["body_text"]?.stringValue,
                bodyHTML: obj["body_html"]?.stringValue
            )
            entries.append((
                title: title, bodyHTML: bodyHTML,
                folder: obj["folder"]?.stringValue,
                account: obj["account"]?.stringValue
            ))
        }
        defer { store.checkpoint() }
        var ids: [String] = []
        for (index, entry) in entries.enumerated() {
            do {
                let id = try applescript.createNote(
                    title: entry.title, bodyHTML: entry.bodyHTML, folder: entry.folder, account: entry.account
                )
                undoStack.record(.create(id: id))
                ids.append(id)
            } catch {
                if NotesController.mayHaveBeenDone(error) { undoStack.record(.outcomeUnknown(description: .unnamedCreate, old: nil)) }
                throw stopped(
                    "create_notes_batch", at: "notes[\(index)]", error,
                    ["ids": ids, "count": ids.count, "failed_index": index]
                )
            }
        }
        return jsonify(["ids": ids, "count": ids.count] as [String: Any])
    }

    private func handleMoveNotesBatch(_ args: [String: Value]) throws -> String {
        guard case .array(let idsArr)? = args["ids"] else {
            throw NotesServerError.invalidArgument("ids must be an array")
        }
        let ids = try resolveNoteIDs(idsArr)
        let folder = try requireString(args, "folder")
        let account = args["account"]?.stringValue

        defer { store.checkpoint() }
        for (index, id) in ids.enumerated() {
            do {
                try applescript.moveNote(id: id, toFolderName: folder, account: account)
            } catch {
                throw stopped(
                    "move_notes_batch", at: id, error,
                    ["moved": Array(ids[..<index]), "failed": id, "not_tried": Array(ids[(index + 1)...])]
                )
            }
        }
        return jsonify(["moved_count": ids.count, "destination": folder] as [String: Any])
    }

    private func handleDeleteNotesBatch(_ args: [String: Value]) throws -> String {
        guard case .array(let idsArr)? = args["ids"] else {
            throw NotesServerError.invalidArgument("ids must be an array")
        }
        let ids = try resolveNoteIDs(idsArr)
        defer { store.checkpoint() }
        var deleted: [String] = []
        var alreadyThere: [String] = []
        for (index, id) in ids.enumerated() {
            var asked = true
            do {
                switch try applescript.deleteNoteOutsideRecentlyDeleted(id: id) {
                case .deleted: deleted.append(id)
                case .alreadyInRecentlyDeleted: alreadyThere.append(id)
                case .notAsked(let error):
                    asked = false
                    throw error
                case .folderNotTold:
                    asked = false
                    throw NotesController.ControllerError.unexpectedResult(
                        "Notes did not say which folder the note is in. It was not deleted, because that could be permanent."
                    )
                }
            } catch {
                throw stopped(
                    "delete_notes_batch", at: id, error, asked: asked,
                    [
                        "deleted": deleted, "already_in_recently_deleted": alreadyThere,
                        "failed": id, "not_tried": Array(ids[(index + 1)...])
                    ]
                )
            }
        }
        var result: [String: Any] = ["deleted_count": deleted.count]
        if !alreadyThere.isEmpty { result["already_in_recently_deleted"] = alreadyThere }
        return jsonify(result)
    }

    /// - Parameter asked: whether Notes was asked to do the item, not only to tell about it.
    private func stopped(
        _ tool: String, at item: String, _ error: Error, asked: Bool = true, _ done: [String: Any]
    ) -> BatchStopped {
        BatchStopped(
            tool: tool, item: item, cause: error,
            mayHaveBeenDone: asked && NotesController.mayHaveBeenDone(error), details: jsonify(done)
        )
    }

    // MARK: - Handlers: undo/redo

    private func handleUndo() throws -> String {
        guard let op = undoStack.nextUndo() else {
            return jsonify(["undone": false, "reason": "stack empty"] as [String: Any])
        }
        do {
            let outcome = try applescript.revert(op)
            if let id = op.noteID, let newID = outcome.newID { undoStack.replaceNote(id, with: newID) }
            undoStack.completeUndo()
            store.checkpoint()
            var result: [String: Any] = ["undone": true, "operation": op.humanDescription]
            if let newID = outcome.newID { result["restored_as"] = newID }
            if let limit = outcome.limit { result["undo_limit"] = limit }
            return jsonify(result)
        } catch let error as UndoUnavailable {
            undoStack.discardUndo()
            if let id = op.noteID, error.noteMayBeThere { undoStack.noteMayBeThereAgain(id) }
            var result: [String: Any] = ["undone": false, "operation": op.humanDescription, "reason": error.reason]
            result.merge(error.content?.fields ?? [:]) { $1 }
            return jsonify(result)
        }
    }

    private func handleRedo() throws -> String {
        guard let op = undoStack.popForRedo() else {
            return jsonify(["redone": false, "reason": "stack empty"] as [String: Any])
        }
        // A redo is a write of its own: undo has to restore what the note is like now.
        let redone: UndoStack.Operation
        do {
            switch op {
            case .create(let id):
                // Can't recreate a deleted id — report failure
                undoStack.abandonRedo()
                return jsonify(["redone": false, "reason": "create redo requires new create call", "id": id] as [String: Any])
            case .update(let id, _, _, let newTitle, let newBodyHTML):
                let before = try applescript.snapshot(of: id)
                redone = updateOperation(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML, before: .success(before))
                try changeAgain(redone, old: before) {
                    _ = try applescript.updateNote(id: id, newTitle: newTitle, newBodyHTML: newBodyHTML)
                }
            case .delete(let id, _, _, _):
                let before = try applescript.snapshot(of: id)
                redone = deleteOperation(id: id, before: .success(before))
                var outcome = NotesController.DeleteOutcome.deleted
                try changeAgain(redone, old: before) {
                    outcome = try applescript.deleteNoteOutsideRecentlyDeleted(id: id)
                }
                // The note can have gone to Recently Deleted since it was read.
                switch outcome {
                case .deleted: break
                case .alreadyInRecentlyDeleted: throw Self.nothingRedone(Self.alreadyGone)
                case .folderNotTold: throw Self.nothingRedone(Self.folderUnknown)
                case .notAsked(let error): throw error
                }
            case .move(let id, _, let toFolder, let account):
                let before = try applescript.snapshot(of: id)
                redone = moveOperation(id: id, toFolder: toFolder, account: account, before: .success(before))
                try changeAgain(redone, old: nil) {
                    try applescript.moveNote(id: id, toFolderName: toFolder, account: account)
                }
            case .notCaptured, .outcomeUnknown:
                // Never undone, so it never reaches the redo stack.
                return jsonify(["redone": false, "reason": op.humanDescription] as [String: Any])
            }
        } catch let error as UndoUnavailable {
            undoStack.abandonRedo()
            return jsonify(["redone": false, "reason": error.reason, "id": op.noteID ?? ""] as [String: Any])
        } catch {
            undoStack.abandonRedo()
            throw error
        }
        undoStack.completeRedo(redone)
        store.checkpoint()
        var result: [String: Any] = ["redone": true, "operation": op.humanDescription]
        result["undo_limit"] = redone.undoLimit
        return jsonify(result)
    }

    /// Ask Notes for a change again, but only when undo could revert it. The
    /// delete of a note in Recently Deleted, which is permanent, is refused too.
    private func changeAgain(_ operation: UndoStack.Operation, old: NoteSnapshot?, _ write: () throws -> Void) throws {
        if case .notCaptured(_, let reason, _) = operation {
            throw Self.nothingRedone(UndoUnavailable(reason: reason))
        }
        try change(operation.description, old: old.map { .success($0) }, write)
    }

    private static func nothingRedone(_ cause: UndoUnavailable) -> UndoUnavailable {
        UndoUnavailable(reason: "\(cause.reason). Nothing was changed, because undo could not bring back what the note is like now.")
    }

    private func handleUndoHistory() -> String {
        jsonify([
            "undo_depth": undoStack.undoDepth(),
            "redo_depth": undoStack.redoDepth(),
            "history": undoStack.history()
        ] as [String: Any])
    }

    // MARK: - Formatters

    private func folderToDict(_ f: Folder) -> [String: Any] {
        [
            "id": f.identifier,
            "title": f.title,
            "account_name": f.accountName ?? "",
            "parent_pk": f.parentPK as Any,
            "is_hidden": f.isHiddenContainer,
            "sort_order": f.sortOrder as Any,
            "shared": f.shared
        ]
    }

    private func noteToDict(_ n: Note) -> [String: Any] {
        // `id` = AppleScript URL form, so write tools can use it directly.
        // `uuid` = raw ZIDENTIFIER for debugging / advanced consumers.
        var dict: [String: Any] = [
            "id": n.appleScriptID,
            "uuid": n.identifier,
            "title": n.title,
            "folder": n.folderName ?? "",
            "account": n.accountName ?? "",
            "pinned": n.isPinned,
            "locked": n.isPasswordProtected,
            "snippet": n.snippet ?? "",
            "shared": n.shared,
        ]
        if let d = n.creationDate {
            dict["created_at"] = time(d)
        }
        if let d = n.modificationDate {
            dict["modified_at"] = time(d)
        }
        if let bt = n.bodyText {
            dict["body_text"] = bt
        }
        if let bh = n.bodyHTML {
            dict["body_html"] = bh
        }
        if n.bodyDecodeError {
            dict["body_decode_error"] = true
        }
        return dict
    }

    /// The formatter rounds to a thousandth of a second before it leaves out the
    /// fraction, so the end of a second would become the next one.
    private func time(_ date: Date) -> String {
        iso8601.string(from: Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.rounded(.down)))
    }

    /// A date that cannot be read is an error: without the filter, the answer
    /// would have the notes of every date.
    private func dateFilter(_ args: [String: Value], _ key: String) throws -> Date? {
        guard let text = args[key]?.stringValue else { return nil }
        guard let date = iso8601.date(from: text) else {
            throw NotesServerError.invalidArgument(
                "\(key) cannot be read as a date. It needs the form 2030-01-01T00:00:00Z or 2030-01-01T00:00:00+08:00, with a time, a time zone and no fraction of a second."
            )
        }
        return date
    }

    /// `stringValue` is nil for a list and for an object, as it is for an argument
    /// that is not given, so a tool would leave the text out and report success.
    private static func refuseNotText(_ names: Set<String>, in fields: [String: Value], at path: String = "") throws {
        for name in names.sorted() {
            switch fields[name] {
            case .array, .object:
                throw NotesServerError.invalidArgument("\(path)\(name) is not text. Nothing was done.")
            default:
                continue
            }
        }
    }

    /// The tools read a number, a switch and a list only from a value of that type.
    /// They would take any other value as not given, and answer a wider question.
    private static func refuseWrongType(_ types: [String: String], in arguments: [String: Value]) throws {
        for (name, type) in types.sorted(by: { $0.key < $1.key }) {
            guard let value = arguments[name] else { continue }
            let expected: String
            switch (type, value) {
            case (_, .null), ("integer", .int), ("boolean", .bool), ("array", .array): continue
            case ("integer", _): expected = "a whole number"
            case ("boolean", _): expected = "true or false"
            case ("array", _): expected = "a list"
            default: continue
            }
            throw NotesServerError.invalidArgument("\(name) is not \(expected). Nothing was done.")
        }
    }

    /// SQLite takes a limit below 0 for no limit, and the script that lists the notes of a folder takes it for 0.
    private func refuseTooSmall(of tool: String, in arguments: [String: Value]) throws {
        for (name, property) in (declaredArguments(of: tool) ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard case .object(let fields) = property, case .int(let least)? = fields["minimum"],
                  case .int(let number)? = arguments[name], number < least
            else { continue }
            throw NotesServerError.invalidArgument("\(name) is below \(least). Nothing was done.")
        }
    }

    /// The tools would take a value that is not in the list of the schema for the default one.
    private func refuseOtherChoices(of tool: String, in arguments: [String: Value]) throws {
        for (name, property) in (declaredArguments(of: tool) ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard case .object(let fields) = property, case .array(let choices)? = fields["enum"],
                  let value = arguments[name], value != .null, !choices.contains(value)
            else { continue }
            let list = choices.compactMap(\.stringValue).joined(separator: ", ")
            throw NotesServerError.invalidArgument("\(name) is not one of \(list). Nothing was done.")
        }
    }

    private func requireString(_ args: [String: Value], _ key: String) throws -> String {
        guard let s = args[key]?.stringValue, !s.isEmpty else {
            throw NotesServerError.invalidArgument("missing required argument: \(key)")
        }
        return s
    }

    private func folderIDForNotes(_ id: String) throws -> String {
        try FolderIDResolver(store: self.store.reader()).resolve(id)
    }

    private func requireNoteID(_ args: [String: Value]) throws -> String {
        try NoteIDResolver(store: self.store.reader()).resolve(requireString(args, "id"))
    }

    /// Each note once, in the order given. Two forms of one id are one note, and
    /// deleting a note twice removes it for good. Notes ignores letter case.
    private func resolveNoteIDs(_ values: [Value]) throws -> [String] {
        let resolver = NoteIDResolver(store: try self.store.reader())
        var seen: Set<String> = []
        let ids = try values.enumerated().map { index, value in
            guard case .string(let id) = value else {
                throw NotesServerError.invalidArgument("ids[\(index)] is not text. No note was changed.")
            }
            return id
        }
        return try ids.map(resolver.resolve).filter { seen.insert($0.lowercased()).inserted }
    }

    private func jsonify(_ obj: Any) -> String {
        do {
            let data = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
            return String(data: data, encoding: .utf8) ?? "{}"
        } catch {
            return "{\"error\":\"\(error.localizedDescription)\"}"
        }
    }
}

enum NotesServerError: LocalizedError {
    case unknownTool(String)
    case invalidArgument(String)
    case featureRequiresSQLite(String)

    var errorDescription: String? {
        switch self {
        case .unknownTool(let n): return "Unknown tool: \(n)"
        case .invalidArgument(let m): return m
        case .featureRequiresSQLite(let f):
            return "Feature '\(f)' requires Full Disk Access. Run --setup for instructions."
        }
    }
}

// MARK: - Value convenience

extension Value {
    /// Convenience accessor: coerce to String when possible.
    var stringValue: String? {
        switch self {
        case .string(let s): return s
        case .int(let n): return String(n)
        case .double(let d): return String(d)
        case .bool(let b): return b ? "true" : "false"
        default: return nil
        }
    }

    /// Where the first value is that was decoded as data, for example `notes[1].body_html`.
    func pathOfData(from path: String = "") -> String? {
        switch self {
        case .data:
            return path
        case .array(let items):
            for (index, item) in items.enumerated() {
                if let found = item.pathOfData(from: "\(path)[\(index)]") { return found }
            }
            return nil
        case .object(let fields):
            for (name, value) in fields.sorted(by: { $0.key < $1.key }) {
                if let found = value.pathOfData(from: path.isEmpty ? name : "\(path).\(name)") { return found }
            }
            return nil
        default:
            return nil
        }
    }
}
