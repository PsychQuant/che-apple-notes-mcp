## MODIFIED Requirements

### Requirement: Note tools SHALL accept the ids that the read tools return

The `id` that `list_notes`, `list_notes_quick`, `search_notes` and `get_note` return SHALL be the store-form id, or the note UUID when the store does not tell its own UUID. `get_note`, `update_note`, `delete_note`, `move_note`, `prepare_share_note`, `move_notes_batch` and `delete_notes_batch` SHALL accept a store-form id, a note UUID, and an account-form id whose account owns the note with that PK, and SHALL hand the store-form id to Notes. An `x-coredata` id that is none of these SHALL be handed to Notes unchanged, because accounts outside iCloud use other stores and entity names. `get_share_metadata` SHALL accept the same forms for a note in the store. The batch tools SHALL hand each note to Notes once, however often and in whatever form it is named, because deleting a note a second time removes it permanently. Notes takes an id in any letter case, so two ids that would reach Notes and differ only in letter case SHALL count as one. An id of a folder or an account SHALL be rejected before anything is written, also when something follows its PK and in any letter case. The tools that hand an id to Notes SHALL reject one that has a character outside printable ASCII the same way: no id of Notes has one, and AppleScript leaves some of them out, so that Notes would get another id than the one that was checked. Without a readable store, a UUID SHALL be rejected with the Full Disk Access message.

#### Scenario: Id from a list is used for a write

- **WHEN** a caller passes the `id` of a `list_notes` entry to a write tool
- **THEN** Notes receives the store-form id of that note

##### Example: accepted forms

- **GIVEN** the test store
- **WHEN** `delete_note` is called with each input
- **THEN** Notes receives the output

| Input | Id handed to Notes |
| ----- | ------------------ |
| the `id` in the `list_notes` output | `x-coredata://STORE-1/ICNote/p3` |
| `NOTE-3` | `x-coredata://STORE-1/ICNote/p3` |
| `x-coredata://ACCT-1/ICNote/p3` | `x-coredata://STORE-1/ICNote/p3` |
| `X-COREDATA://STORE-1/ICNote/p3` | `X-COREDATA://STORE-1/ICNote/p3` |
| `x-coredata://OTHER/ICNote/p3` | `x-coredata://OTHER/ICNote/p3` |
| `x-coredata://OTHER/IMAPNote/p3` | `x-coredata://OTHER/IMAPNote/p3` |

##### Example: batch tools

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` and `move_notes_batch` are called with ids `NOTE-3` and `x-coredata://ACCT-1/ICNote/p3`
- **THEN** each tool hands `x-coredata://STORE-1/ICNote/p3` to Notes once and reports a count of 1

##### Example: letter case

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with ids `x-coredata://STORE-1/ICNote/p3`, `x-coredata://store-1/icnote/p3` and `x-coredata://STORE-1/ICNote/P3`
- **THEN** it hands `x-coredata://STORE-1/ICNote/p3` to Notes once and reports a count of 1

#### Scenario: Id that cannot name a note

- **WHEN** a caller passes a folder id, an account id or an unknown UUID to a note tool
- **THEN** the tool returns an error and Notes receives nothing

##### Example: rejected ids

- **GIVEN** the test store
- **WHEN** `delete_note` is called with `x-coredata://STORE-1/ICFolder/p2`, with `x-coredata://STORE-1/ICFolder/p2/`, with `x-coredata://STORE-1/ICFolder/p2?x`, with `x-coredata://STORE-1/icfolder/p2`, with `x-coredata://STORE-1/ICAccount/p1` and with `NO-SUCH-NOTE`
- **THEN** each call fails and no delete reaches Notes

##### Example: characters that no id has

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with `x-coredata://STORE-1/ICNote/p3` and one of these: the same id with a NUL at the end, the same id with U+FEFF at the start, `x-coredata://STORE-1/ICFolder/p2` with a NUL after `ICFolder`
- **THEN** each call fails and no delete reaches Notes

#### Scenario: Note is read by its list id

- **WHEN** a caller passes the `id` of a `list_notes` entry to `get_note` and the store is readable
- **THEN** the answer comes from the store and not from AppleScript

##### Example: get_note by list id

- **GIVEN** the test store
- **WHEN** `get_note` is called with the `id` in the `list_notes` output
- **THEN** the answer has `uuid` equal to `NOTE-3` and no `source` field

#### Scenario: Share metadata is read by a list id

- **WHEN** a caller passes the `id` of a `list_notes` entry to `get_share_metadata`
- **THEN** the answer is that of the note's UUID

##### Example: share metadata by list id

- **GIVEN** the test store with an invitation for `NOTE-3`
- **WHEN** `get_share_metadata` is called with the `id` in the `list_notes` output and with `x-coredata://OTHER/ICNote/p3`
- **THEN** the first answer has `isShared: true` and the second call fails

---
### Requirement: Undo SHALL restore what the write changed

After `delete_note`, `undo` SHALL move the note from Recently Deleted back to the folder it was in, keeping its id. When the note no longer exists, `undo` SHALL create a note from the captured body in the same folder, and the answer SHALL carry the new id. After `update_note`, `undo` SHALL restore the title and the body that the call changed, and SHALL NOT write a part that the call did not change. `update_note` SHALL change only the parts that the call gives as text; null in an MCP call counts as not given. A call that gives neither a title nor a body SHALL be rejected, with nothing written and nothing recorded. After `create_note`, `undo` SHALL move the created note to Recently Deleted, and SHALL NOT delete a note that is already there. `create_notes_batch` SHALL count as one create for each note, so that `undo` reverts one of its notes at a time. When Notes does not tell the folder of the created note, `undo` SHALL delete nothing, return an error and keep the operation; older operations wait behind it until Notes tells the folder. A `redo` SHALL put its operation back in the undo history only when it worked, as a write is recorded only when Notes reports no error. When a `redo` ends in an error or is refused, the redo history SHALL be emptied, because its later steps build on the one that did not happen. After `move_note`, `undo` SHALL move the note to the folder it came from, identified by folder id.

#### Scenario: Delete is undone

- **WHEN** a note is deleted by its list id and `undo` is called
- **THEN** the note is back in its folder with the title and body it had

##### Example: delete by list id and undo

- **GIVEN** the test store and note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>` in Notes
- **WHEN** `delete_note` is called with the `id` in the `list_notes` output, then `undo`
- **THEN** `undo` answers `undone: true`, and the note has the same id, title, body and folder as before

##### Example: note was removed from Recently Deleted

- **GIVEN** the note of the previous example was deleted by `delete_note` and then removed from Recently Deleted
- **WHEN** `undo` is called
- **THEN** a note with title `Groceries` and body `<div>Groceries</div><div>milk</div>` exists in `Inbox`, and the answer has `undone: true` and the id of that note in `restored_as`

#### Scenario: Update is undone

- **WHEN** a note is updated and `undo` is called
- **THEN** each part that the update changed has its earlier value

##### Example: title and body

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` sets title `Changed` and body `<div>other</div>`, then `undo` is called
- **THEN** the title is `Groceries` and the body is `<div>Groceries</div><div>milk</div>`

##### Example: title only

- **GIVEN** note PK 3 with title `Groceries`
- **WHEN** `update_note` sets only title `Changed`, then `undo` is called
- **THEN** the title is `Groceries` and the body was not written

##### Example: titles that AppleScript takes for equal

- **GIVEN** note PK 3 with the old title of a row
- **WHEN** `update_note` sets the new title, then `undo` is called
- **THEN** the note has the old title, character by character

| Old title | New title |
| --------- | --------- |
| `Budget…` | `Budget...` |
| `（草稿）` | `(草稿)` |
| `メモ` | `めも` |
| `ＡＢＣ` | `ABC` |

##### Example: body is null

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` is called with title `Changed`, `body_text` null and `body_html` null
- **THEN** the title is `Changed` and the body was not written

##### Example: nothing to change

- **GIVEN** note PK 3
- **WHEN** `update_note` is called with only the id, and with the id and a null title
- **THEN** each call fails, Notes receives nothing, and the undo depth is 0

##### Example: long body

- **GIVEN** note PK 3 with a body of 20,000 lines
- **WHEN** `update_note` sets body `<div>other</div>`, then `undo` is called
- **THEN** the script that writes the body back runs without an error and carries all 20,000 lines

#### Scenario: Create is undone

- **WHEN** a note is created and `undo` is called
- **THEN** the note is in Recently Deleted, wherever it was before

##### Example: created note is already in Recently Deleted

- **GIVEN** a note made by `create_note` that was moved to Recently Deleted afterwards
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true`, Notes receives no delete, and the note is still in Recently Deleted

##### Example: folder is not known

- **GIVEN** `create_note`, and a Notes that does not tell the folder of the note
- **WHEN** `undo` is called, and again after Notes tells the folder
- **THEN** the first call returns an error, Notes receives no delete and the undo depth is 1, and the second call moves the note to Recently Deleted

##### Example: notes made by create_notes_batch

- **GIVEN** `create_notes_batch` with the titles `One` and `Two`
- **WHEN** `undo` is called twice
- **THEN** the first call moves only `Two` to Recently Deleted, and the second moves `One` there

##### Example: refused redo

- **GIVEN** `create_note`, then `move_note` of that note, both undone
- **WHEN** `redo` is called twice, then `undo`
- **THEN** both `redo` calls answer `redone: false`, `undo` answers `undone: false`, and the note is still in Recently Deleted

#### Scenario: Redo meets an error

- **WHEN** Notes answers a `redo` with an error
- **THEN** the caller gets the error, and the history has no step for it

##### Example: redo does not answer in time

- **GIVEN** two `update_note` calls that set the titles `One` and `Two`, both undone
- **WHEN** Notes answers `redo` with AppleScript error -1712
- **THEN** the call returns the error, and the undo depth and the redo depth are 0

#### Scenario: Move is undone

- **WHEN** a note is moved and `undo` is called
- **THEN** the note is in the folder it came from

##### Example: move and undo

- **GIVEN** note PK 3 in the folder with id `x-coredata://STORE-1/ICFolder/p2`
- **WHEN** `move_note` moves it to `Archive`, then `undo` is called
- **THEN** Notes receives a move to the folder id `x-coredata://STORE-1/ICFolder/p2`

---
### Requirement: get_note SHALL say what it cannot give without the store

When the answer of `get_note` comes from AppleScript, `folder` SHALL be the folder that holds the note and `account` the account that holds that folder, also for a folder inside a folder; both SHALL be empty when Notes does not tell them or answers the question with an error. A body SHALL be returned whatever characters it has. The answer SHALL have `locked`; for a locked note it SHALL have no `body_html` and no `body_text`, so that it does not look like an empty note.

#### Scenario: Store is not readable

- **WHEN** `get_note` is called without Full Disk Access
- **THEN** the answer tells a locked note from an empty one

##### Example: locked note without the store

- **GIVEN** no readable store, and Notes reports note PK 3 as password protected
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: true`, the title, and neither `body_html` nor `body_text`

##### Example: folder cannot be read

- **GIVEN** no readable store, and a Notes that answers the question for the folder of note PK 3 with error -1728
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has the title, and `folder` and `account` are empty

##### Example: body with a tab

- **GIVEN** no readable store, and note PK 3 with a tab in its body
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: false` and the body with its tab

