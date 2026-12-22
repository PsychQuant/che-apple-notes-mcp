# note-undo Specification

## Purpose

Defines which note identifiers the tools accept and what `undo` restores after `delete_note`, `update_note` and `move_note`. It exists so that a caller is never told that a note was restored when it was not.

### Terms

- **store UUID**: the value of `Z_METADATA.Z_UUID` in Notes' SQLite store. Notes uses it as the host of its note and folder ids.
- **store-form id**: `x-coredata://<store UUID>/ICNote/p<PK>`.
- **account-form id**: `x-coredata://<account identifier>/ICNote/p<PK>`, which `list_notes` returned up to version 0.2.0.
- **test store** of the examples: store UUID `STORE-1`; account `ACCT-1`; folders `Inbox` (PK 2) and `Archive` (PK 4) of that account; note PK 3 with UUID `NOTE-3` in `Inbox`.

## Requirements

### Requirement: Note tools SHALL accept the ids that the read tools return

The `id` that `list_notes`, `list_notes_quick`, `search_notes` and `get_note` return SHALL be the store-form id. `get_note`, `update_note`, `delete_note`, `move_note`, `prepare_share_note`, `move_notes_batch` and `delete_notes_batch` SHALL accept a store-form id, a note UUID, and an account-form id whose account owns the note with that PK, and SHALL hand the store-form id to Notes. An `x-coredata` id that is none of these SHALL be handed to Notes unchanged, because accounts outside iCloud use other stores and entity names. An id of a folder or an account SHALL be rejected before anything is written. Without a readable store, a UUID SHALL be rejected with the Full Disk Access message.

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
| `x-coredata://OTHER/ICNote/p3` | `x-coredata://OTHER/ICNote/p3` |
| `x-coredata://OTHER/IMAPNote/p3` | `x-coredata://OTHER/IMAPNote/p3` |

##### Example: batch tools

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` and `move_notes_batch` are called with ids `NOTE-3` and `x-coredata://ACCT-1/ICNote/p3`
- **THEN** Notes receives `x-coredata://STORE-1/ICNote/p3` for both

#### Scenario: Id that cannot name a note

- **WHEN** a caller passes a folder id, an account id or an unknown UUID to a note tool
- **THEN** the tool returns an error and Notes receives nothing

##### Example: rejected ids

- **GIVEN** the test store
- **WHEN** `delete_note` is called with `x-coredata://STORE-1/ICFolder/p2`, with `x-coredata://STORE-1/ICAccount/p1` and with `NO-SUCH-NOTE`
- **THEN** each call fails and no delete reaches Notes

#### Scenario: Note is read by its list id

- **WHEN** a caller passes the `id` of a `list_notes` entry to `get_note` and the store is readable
- **THEN** the answer comes from the store and not from AppleScript

##### Example: get_note by list id

- **GIVEN** the test store
- **WHEN** `get_note` is called with the `id` in the `list_notes` output
- **THEN** the answer has `uuid` equal to `NOTE-3` and no `source` field

---
### Requirement: Undo SHALL restore what the write changed

After `delete_note`, `undo` SHALL move the note from Recently Deleted back to the folder it was in, keeping its id. When the note no longer exists, `undo` SHALL create a note from the captured body in the same folder, and the answer SHALL carry the new id. After `update_note`, `undo` SHALL restore the title and the body that the call changed, and SHALL NOT write a part that the call did not change. After `move_note`, `undo` SHALL move the note to the folder it came from, identified by folder id.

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

#### Scenario: Move is undone

- **WHEN** a note is moved and `undo` is called
- **THEN** the note is in the folder it came from

##### Example: move and undo

- **GIVEN** note PK 3 in the folder with id `x-coredata://STORE-1/ICFolder/p2`
- **WHEN** `move_note` moves it to `Archive`, then `undo` is called
- **THEN** Notes receives a move to the folder id `x-coredata://STORE-1/ICFolder/p2`

---
### Requirement: Tools SHALL say when undo cannot restore

The earlier state SHALL be read from Notes and not from the SQLite store, which can lag behind a write. `delete_note`, `update_note` and `move_note` SHALL include `undo_available` in their result. When the earlier state could not be captured, `undo_available` SHALL be `false` with the reason in `undo_unavailable_reason`, and the write SHALL still be carried out. `undo` of such an operation SHALL answer `undone: false` with the reason, change nothing in Notes, and remove the operation from the undo history so that the next `undo` reaches the one before it. When the folder of a deleted note was captured and its content was not, as for a locked note, the result of `delete_note` SHALL say so in `undo_limit`.

#### Scenario: Earlier state is not captured

- **WHEN** Notes cannot give the earlier state
- **THEN** the write tool and `undo` both say that undo is not available

##### Example: capture fails

- **GIVEN** Notes answers the read before the write with an error
- **WHEN** `delete_note`, `update_note` or `move_note` is called, then `undo`
- **THEN** the write reaches Notes, its result has `undo_available: false` with a reason, `undo` answers `undone: false` with a reason, and `undo` sends nothing to Notes

##### Example: older operation stays reachable

- **GIVEN** an `update_note` whose earlier state was captured, then a `delete_note` of another note whose state was not
- **WHEN** `undo` is called twice
- **THEN** the first answer is `undone: false` and the second is `undone: true` for the update

#### Scenario: Content of a locked note is not captured

- **WHEN** a locked note is deleted
- **THEN** the result says that undo works only while the note is in Recently Deleted

##### Example: locked note

- **GIVEN** Notes reports note PK 3 as password protected
- **WHEN** `delete_note` is called
- **THEN** the result has `undo_available: true` and an `undo_limit` text, and `undo` moves the note back

---
### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error the tool SHALL return the error and keep the operation, so that `undo` can be called again. An operation SHALL become available to `redo` only after its undo worked.

#### Scenario: Undo meets an error

- **WHEN** Notes answers an undo with an error
- **THEN** the caller learns that nothing was restored

##### Example: Notes does not answer in time

- **GIVEN** a `move_note` whose earlier state was captured
- **WHEN** Notes answers the undo with AppleScript error -1712, and `undo` is called again after Notes recovered
- **THEN** the first call returns the error with undo depth 1 and redo depth 0, and the second answers `undone: true`

##### Example: folder no longer exists

- **GIVEN** a `delete_note` whose earlier state was captured, and the folder was deleted afterwards
- **WHEN** `undo` is called
- **THEN** the answer is `undone: false` with a reason, and the undo depth and the redo depth are 0
