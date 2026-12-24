# che-apple-notes-mcp

macOS Apple Notes.app MCP Server — **SQLite fast read + AppleScript safe write**, 21 tools (folders, notes CRUD, search, batch, sharing visibility, undo/redo).

## Architecture

| Path | Backend | Operations |
|------|---------|-----------|
| Read | `NoteStore.sqlite` (Core Data, direct) | `list_folders`, `list_notes`, `list_notes_quick`, `get_note`, `search_notes`, `get_share_metadata` |
| Write | AppleScript via `NSAppleScript` | `create_note`, `update_note`, `delete_note`, `move_note`, `*_folder`, `*_batch` |
| Workflow | AppleScript UI automation | `prepare_share_note`, `prepare_share_folder` (activate Notes.app → open native Share sheet) |

**Why dual-track?** AppleScript round-trip is ~50 ms per call — fine for writes but painful for listing. SQLite direct read handles 1000+ notes in <10 ms. Writing to SQLite would corrupt CloudKit sync, so all writes stay on AppleScript.

If Full Disk Access isn't granted, `list_folders`, `list_notes` and `get_note` ask Notes with AppleScript instead. That is slower, and the answer is not the same: see [Permissions](#permissions).

## Quick Start

### For Claude Desktop

#### Option A: MCPB One-Click Install (Recommended)

Download the latest `che-apple-notes-mcp.mcpb` from [Releases](https://github.com/PsychQuant/che-apple-notes-mcp/releases) and double-click to install.

#### Option B: Manual Configuration

Edit `~/Library/Application Support/Claude/claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "che-apple-notes-mcp": {
      "command": "/usr/local/bin/CheAppleNotesMCP"
    }
  }
}
```

### For Claude Code (CLI)

#### Option A: Install as Plugin (Recommended)

The plugin includes slash commands (`/new-note`, `/search-notes`, `/list-folders`), a `notes-management` skill, and a SessionStart hook that keeps the binary up-to-date.

Two steps — register the marketplace once, then install the plugin:

```bash
# 1. Register the marketplace (one-time)
claude plugin marketplace add PsychQuant/psychquant-claude-plugins

# 2. Install the plugin
claude plugin install che-apple-notes-mcp@psychquant-claude-plugins
```

> **Inside Claude Code?** The slash-command equivalents `/plugin marketplace add PsychQuant/psychquant-claude-plugins` and `/plugin install che-apple-notes-mcp@psychquant-claude-plugins` work the same way.

> **Note:** The plugin wraps the MCP binary with auto-download. If the binary is not found at `~/bin/CheAppleNotesMCP`, it will be downloaded from GitHub Releases on first use.

#### Option B: Install as standalone MCP

If you only need the MCP server without plugin features:

```bash
# Create ~/bin if needed
mkdir -p ~/bin

# Download the latest release
curl -L https://github.com/PsychQuant/che-apple-notes-mcp/releases/latest/download/CheAppleNotesMCP -o ~/bin/CheAppleNotesMCP
chmod +x ~/bin/CheAppleNotesMCP

# Add to Claude Code
# --scope user    : available across all projects (stored in ~/.claude.json)
# --transport stdio: local binary execution via stdin/stdout
# --              : separator between claude options and the command
claude mcp add --scope user --transport stdio che-apple-notes-mcp -- ~/bin/CheAppleNotesMCP
```

> **💡 Tip:** Always install the binary to a local directory like `~/bin/`. Avoid placing it in cloud-synced folders (Dropbox, iCloud, OneDrive) as file sync operations can cause MCP connection timeouts.

### Build from Source (Optional)

```bash
git clone https://github.com/PsychQuant/che-apple-notes-mcp.git
cd che-apple-notes-mcp
make release && make install
```

> **⚠️ Swift 6 / Xcode 18 users:** Do not use `swift build` directly — upstream MCP SDK has a concurrency error ([swift-sdk#214](https://github.com/modelcontextprotocol/swift-sdk/issues/214)). The Makefile auto-detects this and falls back to Swift 5 language mode.

On first use, macOS will prompt for **Notes.app automation** access — click "Allow".

Optionally, grant **Full Disk Access** to `~/bin/CheAppleNotesMCP` in System Settings → Privacy & Security → Full Disk Access to enable the SQLite fast path. Run `~/bin/CheAppleNotesMCP --setup` for interactive guidance.

### CLI Mode (No MCP Server)

All 21 tools can be invoked directly from the command line without running the MCP server:

```bash
# Flag-based: --key value pairs
CheAppleNotesMCP --cli list_folders
CheAppleNotesMCP --cli list_notes --limit 10 --sort desc

# JSON via stdin
echo '{"tool":"search_notes","arguments":{"keyword":"meeting"}}' | CheAppleNotesMCP --cli

# Use with Claude Code via shell
claude -p "Run: ~/bin/CheAppleNotesMCP --cli list_notes_quick --range today"
```

Every value comes after an option with the name of an argument of the tool. Input that the tool cannot use is an error, and nothing is done: a name that the tool does not have, a value of the wrong type such as `--limit abc`, a `limit` below 0, a value that is not one of the choices such as `--match_mode ALL`, a word without an option such as `--title My note` without quotation marks, an option that is given twice, a word in front of `--cli`, or JSON whose `arguments` is not an object.

Useful for launchd jobs, shell scripts, CI pipelines, and agents that prefer subprocess over MCP protocol. Automation permission still required — run `CheAppleNotesMCP --setup` first if needed.

---

## All 21 Tools

<details>
<summary><b>Folders (4)</b></summary>

| Tool | Description |
|------|-------------|
| `list_folders` | List the folders of all accounts in the Notes store (iCloud / On My Mac). Accounts that Notes keeps outside it, such as IMAP and Exchange, are named in a second text after the list. Supports `shared: bool?` filter (v0.2.0). |
| `create_folder` | Create a new folder in an account |
| `update_folder` | Rename a folder |
| `delete_folder` | Delete an empty folder. A folder with notes or with another folder in it is refused |
</details>

<details>
<summary><b>Notes (7)</b></summary>

| Tool | Description |
|------|-------------|
| `list_notes` | List notes with filters (folder, account, pinned, locked, date range, shared). |
| `list_notes_quick` | Preset ranges: `recent`, `today`, `this_week`, `pinned` |
| `get_note` | Fetch a single note with full body (text + HTML) and metadata |
| `create_note` | Create a note (body_text XOR body_html), optional folder + account |
| `update_note` | Update title and/or body by id; with a body alone the note keeps its title |
| `delete_note` | Delete by id. Notes moves the note to Recently Deleted; a note that is already there is deleted permanently. When the note goes there by itself during the call, it stays there, and the answer has `deleted: false` with a `reason`. When Notes cannot be read or does not tell where the note is, nothing is deleted and the call is an error: look in Notes where the note is, then try again later or delete it there. |
| `move_note` | Move a note to a different folder |
</details>

<details>
<summary><b>Search (1)</b></summary>

| Tool | Description |
|------|-------------|
| `search_notes` | SQL LIKE keyword search over title + snippet; `any` or `all` match mode. Supports `shared: bool?` filter (v0.2.0). |
</details>

<details>
<summary><b>Batch (3)</b></summary>

| Tool | Description |
|------|-------------|
| `create_notes_batch` | Create multiple notes |
| `move_notes_batch` | Move multiple notes to the same destination folder |
| `delete_notes_batch` | Delete multiple notes. Notes moves them to Recently Deleted; an account that has none, such as one outside iCloud, deletes them permanently. A note that is already in Recently Deleted stays there, and the answer names it in `already_in_recently_deleted`; only `delete_note` deletes such a note. When Notes does not tell the folder of a note, the tool stops there. |

The batch tools take their items one at a time, in the order given, and stop at the first one that fails. The answer is then an error that ends with a JSON object:

| Tool | What the object has |
|------|---------------------|
| `create_notes_batch` | `ids` and `count` of the notes that were made, and `failed_index`, the place of the entry in `notes`, counted from 0 |
| `move_notes_batch` | The ids in `moved`, `failed` and `not_tried` |
| `delete_notes_batch` | The ids in `deleted`, `already_in_recently_deleted`, `failed` and `not_tried` |

The error says when the item that failed may have been done all the same: Notes was asked to do it, and the error does not say that nothing was done. The ids are the ones that Notes uses, also when the call gave a UUID. A call with an id or an entry that is not valid does nothing, and its error has no JSON object.
</details>

<details>
<summary><b>Sharing (3 — new in v0.2.0)</b></summary>

| Tool | Description |
|------|-------------|
| `get_share_metadata` | Read `ZICINVITATION` row (shareURL, invitation counts, receivedDate, serverShareDataPresent) without deserializing the CKShare BLOB. Takes the `id` or `uuid` of a note, or the UUID of a folder. |
| `prepare_share_note` | Activate Notes.app, focus the target note, open `File → Share Note…`. User completes invitation in the native UI (spec forbids auto-fill). |
| `prepare_share_folder` | Same flow for folders (`Share Folder…`). |

All read tools also emit a `shared: Bool` field on every folder/note (derived from AppleScript `shared` property + SQLite heuristic on `ZSERVERSHAREDATA` / `ZZONEOWNERNAME`).

**Explicitly NOT implemented**: `create_share_link`, `invite_participant`, `revoke_share`, `list_participants` — Notes.app's CloudKit container is private. See `openspec/specs/apple-notes-sharing-workflow/` for the Path D rationale.
</details>

<details>
<summary><b>Undo/Redo (3)</b></summary>

| Tool | Description |
|------|-------------|
| `undo` | Revert the most recent write (process-local stack) |
| `redo` | Reapply an undone operation. The next `undo` restores the note as it was just before the `redo`, also when it was changed in Notes since the first `undo`. When Notes does not tell what `undo` would need, such as the folder of a deleted or moved note, or the body of a locked note that the `redo` would replace, nothing is changed. The delete of a note that is already in Recently Deleted is not done again either, because it would be permanent. The answer is then `redone: false` with a `reason`, or an error when the note cannot be read. After an error, or a redo that is refused, there is nothing left to redo |
| `undo_history` | Show the in-memory undo history |

`undo` reads the old state from Notes.app just before each write, and restores it as follows:

| Write | What `undo` does |
|-------|------------------|
| `delete_note` | Moves the same note from Recently Deleted back to its folder, attachments included. If the note is no longer there, it makes a new note with the old title and body; `restored_as` is the new id, and the other steps of the undo and redo history that are about the note go on with it. When Notes does not confirm that it made the note, the note may be there already: `undo` answers `undone: false` with the old title and body and does not try again, also not for an older delete of the same note. The new note has no attachments, and its creation date is the time of the undo. |
| `update_note` | Writes back the old title and body, whichever the update changed, also over an edit that was made after the update. After an update that gave a body it writes the title back too, because Notes takes the title from a new body. Replacing a body removes the attachments of the note, and undo does not bring them back. `undo_limit` says so with every replaced body, whether or not the note had attachments. |
| `move_note` | Moves the note back to its old folder, found by id. |
| `create_note` | Moves the created note to Recently Deleted. A note that is already there stays there. When Notes does not tell the folder of the note, `undo` returns an error and can be called again. |
| `create_notes_batch` | One note for each `undo`, the last one first, also when the batch stopped at an error. When the entry at which it stopped may have been made all the same, the first `undo` changes nothing and says so. The history keeps the last 50 changes. |
| `delete_notes_batch`, `move_notes_batch`, folder tools | Not covered. |

`update_note`, `delete_note` and `move_note` return `undo_available`. It is `false`, with `undo_unavailable_reason`, when the old state could not be read, for example the body of a locked note, when the deleted note was already in Recently Deleted, and always with `--cli`, where every call is a process of its own. When the old state cannot be read at all, `update_note` and `move_note` still make their change, and `delete_note` deletes nothing. When `undo` cannot restore the old state it returns `undone: false` and a `reason`. If a note that was updated or deleted is gone by then, `captured_title` and `captured_body_html` hold what it contained, when that could be read.

Notes can make a change and not confirm it: it answers with an error, too late, or without the id of a new note. The error of `create_note`, `update_note`, `delete_note`, `move_note` and `redo` then says that the change may have been made, and `captured_title` and `captured_body_html` hold what an updated or deleted note contained just before, also with `--cli`. A locked note has only the title. The next `undo` stops at such a change: it changes nothing, answers `undone: false` with the same content, and only another `undo` reverts the change before it. There is no such step when the error says that nothing was done: the note or the folder does not exist (`-1728`), macOS does not let this server ask Notes (`-1743`), Notes is not running (`-600`), or a script of this server does not compile.

Tools that change notes, and `undo` and `redo`, run one at a time, also when a client sends several calls at once.

Note tools accept the `id` from `list_notes`, `get_note` or `create_note`, and the note's `uuid` when SQLite is available. Right after a write, `get_note` can still return the old content for a moment, because Notes.app saves to its database with a delay.
</details>

## Body Format (Dual-Track)

Input accepts **either** `body_text` (auto-wrapped in `<div>`, newlines → `<br>`) **or** `body_html` (raw, Notes.app normalizes). Not both.

Over MCP, a call is refused, and nothing is done, when the MCP library takes the whole value of an argument for a data URL, for example `data: 5, 6`. It begins with `data:` and has a comma later. The library decodes such a text before the server sees it, and the text cannot be restored. It does not take every such text for one: `data: 50%, 20%` arrives as it was sent. Put something in front of `data:`, for example `<div>` in a `body_html`. With `--cli` such a text is kept.

Output returns **both** `body_text` and `body_html` for reads with `include_body=true`.

```jsonc
// Create with plaintext
{"tool":"create_note","arguments":{"title":"Idea","body_text":"Line 1\nLine 2","folder":"Notes"}}

// Returned by get_note
{
  "id": "x-coredata://<store>/ICNote/p123",
  "uuid": "27CD8E81-4845-4D81-98A4-E8A65F211AB8",
  "title": "Idea",
  "body_text": "Line 1\nLine 2",
  "body_html": "<div>Line 1<br>Line 2</div>",
  "created_at": "2026-04-21T10:00:00Z",
  "modified_at": "2026-04-21T10:00:05Z",
  "folder": "Notes",
  "account": "iCloud",
  "pinned": false,
  "locked": false
}
```

## Permissions

| Permission | Purpose | When triggered |
|------------|---------|----------------|
| **Automation → Notes.app** | All write tools + read fallback | First write call, or `--setup` |
| **Full Disk Access** (recommended) | SQLite fast reads | Manual — System Settings → Privacy & Security → Full Disk Access |

Without Full Disk Access:
- `list_folders`, `list_notes` and `get_note` ask Notes with AppleScript, which is 50–500× slower. Each item has `source` `applescript`, and `missing_fields` with the names of the fields that only the store can fill:

  | Tool | Missing |
  |------|---------|
  | `list_folders` | `is_hidden`, `parent_pk`, `sort_order` |
  | `list_notes` | `account`, `locked`, `pinned`, `snippet`, `uuid` |
  | `get_note` | `pinned`, `snippet`, `uuid` |

  The other fields have the same names and forms on both routes. The `id` of a folder is the one of Notes (`x-coredata://…`) and not the one of the store; the folder tools take it.
- `list_notes` has the notes of the folders with one name, which is `Notes` when `folder` is not given, in the order of Notes. `account` and `limit` work. `folder_id`, `pinned`, `locked`, `shared`, `sort`, the four date filters and `include_body` `true` are errors that name the argument
- `list_notes_quick`, `search_notes`, `get_share_metadata` error out (they require SQLite)
- `list_folders` with `shared: true|false` is an error too

With Full Disk Access, the lists and `search_notes` read the Notes store, which does not have every account that Notes shows. IMAP and Exchange accounts are in an older store of Notes. The answer names these accounts in a second text after the list; with `--cli`, that text goes to the standard error. The list itself has the same form as without them.

Only a missing permission leads to the answers from Notes. When the store cannot be read for another reason, for example because it is locked at that moment, the tool answers with an error that gives the reason, and the next call tries again.

## Same-Name Folder Disambiguation

When folder names collide across accounts (e.g., "Notes" on iCloud and On My Mac), pass the `account` parameter:

```json
{
  "title": "Shopping list",
  "body_text": "milk, eggs",
  "folder": "Notes",
  "account": "iCloud"
}
```

`list_notes` with a `folder` name lists the notes of every folder that has this name. Give `account` for the folders of one account, or `folder_id` for one folder. Without Full Disk Access, `folder` is `Notes` when it is not given, `folder_id` is refused, `Notes` and `notes` are the same name, and the answer does not tell the account of a note.

Available account names typically include `iCloud`, `On My Mac`, plus any configured accounts (Gmail, Yahoo, etc.). `list_folders` shows them, and with Full Disk Access it names those that are not in the Notes store after the list.

## Known Limits

- **Locked notes**: metadata only; body is AES-encrypted and cannot be decoded programmatically.
- **Notes without a title of their own**: a note that was made empty in Notes has a placeholder title, and `update_note` with a body alone keeps it. An empty `title` leaves the note without a title.
- **Pin/unpin writes**: AppleScript doesn't expose the `pinned` attribute for writes (read OK).
- **Attachments**: read-only metadata; no upload/replace.
- **Body HTML from SQLite**: an approximation (longest-UTF-8-string scan) without formatting, lists or images. With Full Disk Access, `get_note` answers from SQLite as soon as the note is in the store, also for an id from `create_note`, so writing its `body_html` back with `update_note` removes the formatting.
- **1 MB body cap** per note.
- **CloudKit share creation / invitation / revocation**: explicitly NOT implemented — Notes.app's CKContainer is private. Use `prepare_share_note` / `prepare_share_folder` to open the native Share sheet; the user completes invitations manually.
- Tested on **macOS 13/14/15**; protobuf schema may drift on future macOS.

## Testing

The project ships with two test targets that run under Swift Testing (`@Test` + `#expect`). The server needs a Swift 6.0 toolchain (Xcode 16+ ships it). Both test targets need Swift 6.2, because the unit tests have function names with spaces ([SE-0451](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0451-escaped-identifiers.md)) and `swift test` builds both targets every time.

```bash
make test-unit      # Pure-function unit tests — safe for CI, no macOS automation needed
make test-e2e       # End-to-end tests — requires running Notes.app + permissions
```

### Unit tests (`CheAppleNotesMCPTests`, 372 tests as of v0.6.0)

Cover AppleScript escaping, body/HTML formatting, protobuf decoding, SQL query templates, folder hierarchy, note entity, attachment locator, capability detection, share metadata JSON shape, and handler error paths (`ServerHandlerTests` uses a new `init(sqlite:)` test seam to drive handlers with a nil SQLite reader). `NotesStoreReaderTests` runs 4 integration tests against temp SQLite fixtures. No Notes.app, no network access.

### E2E tests (`CheAppleNotesMCPE2ETests`, 11 tests as of v0.2.0)

Spawn `.build/debug/CheAppleNotesMCP` as a subprocess and exercise every MCP tool over stdio JSON-RPC. Each test operates inside a dedicated `__CheMCPTest_{UUID}__` folder under **On My Mac** — the folder is created at setup and deleted at teardown. iCloud is intentionally skipped to avoid sync delays. `ShareMetadataE2ETests` covers the `notShared` / `shared=true exclude` / `shared=false include` / `x-coredata id` paths.

First-time setup:

1. **Grant Full Disk Access** to the debug binary (so SQLite read path works). Open System Settings → Privacy & Security → Full Disk Access → drag in `.build/debug/CheAppleNotesMCP`.
2. **Grant Automation permission** for Notes.app. Run once: `./.build/debug/CheAppleNotesMCP --setup` — this triggers the system consent dialog.
3. Run `make test-e2e`.

If a test is interrupted and leaves `__CheMCPTest_*__` folders behind:

```bash
./scripts/cleanup-test-folders.sh
```

E2E tests are **not** part of CI — macOS GitHub runners don't have Notes.app permissions. Run them locally before releases.

## Signing and Notarization

For maintainers. `make install` signs ad-hoc, which is enough for your own Mac. The files of a release are made with

```bash
export DEVELOPER_ID=...     # the signing identity, name or SHA-1: security find-identity -v -p codesigning
export NOTARY_PROFILE=...   # a keychain profile of notarytool: xcrun notarytool store-credentials
make release-signed
```

This runs the four steps of `scripts/release.sh`, which can also be called one at a time. Each step stops when `git status` lists anything, new files too, and the last three also when another commit is checked out than the one that was built, so everything in a release comes from one commit:

| Step | What it does |
|------|--------------|
| `build` | Builds the commit that is checked out, in a clean copy, for arm64 and x86_64, and joins the two. Refuses when the version is not the same in the three files that have it. Takes the versions of the packages from `Package.resolved` and no others, and stops when they do not fit `Package.swift`. Does not use the flags with which the Makefile gets around a version of the MCP SDK that Swift 6 refuses; with such a version the build ends in an error. Removes the debug symbols and the paths of the toolchain, so that the program has no paths of the Mac that built it. |
| `sign` | Signs with the Developer ID, the hardened runtime and `Sources/CheAppleNotesMCP/Entitlements.plist`, and checks the result. Needs `DEVELOPER_ID`. |
| `notarize` | Sends the program to Apple, waits for the answer, and checks that macOS accepts the program. The Mac can know the answer some minutes later than Apple gave it, so the check is made again every 30 seconds, for up to 15 minutes. When that is not enough, the error says that Apple accepted the program: do not send it again, and run `scripts/release.sh pack` later, which makes the check once more. Needs `NOTARY_PROFILE`. |
| `pack` | Makes `CheAppleNotesMCP.sha256` and `che-apple-notes-mcp.mcpb`. Downloads a fixed version of the tool that checks the manifest, with `npm`. Refuses a program that Apple has not notarized. |

The files are in `dist/`. The script does not change the version, and it makes no tag and no GitHub release.

`Package.resolved` is in the repository, so a release has the versions of the packages that were tested, and an old one can be built again with the same ones. To take newer versions:

```bash
swift package update        # or: swift package update swift-sdk; --dry-run only shows what would change
make test-unit
git diff Package.resolved   # look at it, then commit it
```

For a version that `Package.swift` does not allow, change `Package.swift` first, and commit both files together.

The entitlement `com.apple.security.automation.apple-events` is needed: with the hardened runtime and without it, macOS refuses the access to Notes and does not ask. A test from a terminal that has the permission already does not show this.

## Version History

See [CHANGELOG.md](CHANGELOG.md) for full release notes.

| Version | Changes |
|---------|---------|
| v0.6.0 | `delete_note` deletes nothing when it cannot find out where the note is, and `delete_folder` refuses a folder with a folder inside. An argument of the wrong type, a `limit` below 0 and `--cli` input that a tool cannot use are errors. Without Full Disk Access, `list_notes` refuses the filters that it left out before, and its notes have `created_at` and `modified_at`. The folder tools take the id that `list_folders` gives, and a read names the accounts that it does not have. |
| v0.5.0 | A list or an object for an argument that has to be text, and a date filter that cannot be read, are errors; they were left out without a word. `delete_note` leaves a note that has just gone to Recently Deleted there and answers `deleted: false`. `undo` no longer makes a note twice when the history has two deletes of it. |
| v0.4.0 | `update_note` with a body alone keeps the title; to change it, give `title`. `list_folders`, and `list_notes` with `folder`, work on macOS 27.4. A folder that does not exist, a failed read and a batch `ids` entry that is not text are errors. `undo` and `redo` stop at a change whose outcome is not known, and `delete_notes_batch` no longer removes a note for good that has just gone to Recently Deleted. |
| v0.3.0 | `undo` and `redo` restore notes and no longer delete one permanently that is in Recently Deleted. The batch tools take their items one at a time and say what they did when they stop; `delete_notes_batch` is slower for it. The binary is signed with a Developer ID and notarized. |
| v0.2.0 | 6 new sharing tools (`get_share_metadata`, `prepare_share_note`, `prepare_share_folder`, + `shared` filter on `list_folders` / `list_notes` / `search_notes`). `shared: Bool` now on every read. Spec-driven via `openspec/specs/apple-notes-sharing-{metadata,workflow}/`. 112 unit + 11 E2E tests. |
| v0.1.0 | Initial release — 18 tools, dual-track architecture, dual-track body, FDA fallback, undo/redo, batch ops |

## Technical Details

- **Current Version**: v0.6.0
- **macOS**: 13.0 or later
- **Swift**: 6.0+ toolchain (executable target pinned to Swift 5 language mode; test targets use Swift Testing)
- **MCP SDK**: modelcontextprotocol/swift-sdk 0.12.x
- **Architecture**: Universal binary (arm64 + x86_64)
- **Code signing**: releases are signed with a Developer ID (hardened runtime) and notarized, see [Signing and Notarization](#signing-and-notarization); `make install` signs ad-hoc

## License

MIT © Che Cheng
