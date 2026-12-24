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

The `id` that `list_notes`, `list_notes_quick`, `search_notes` and `get_note` return SHALL be the store-form id, or the note UUID when the store does not tell its own UUID. `get_note`, `update_note`, `delete_note`, `move_note`, `prepare_share_note`, `move_notes_batch` and `delete_notes_batch` SHALL accept a store-form id, a note UUID, and an account-form id whose account owns the note with that PK, and SHALL hand the store-form id to Notes. An `x-coredata` id that is none of these SHALL be handed to Notes unchanged, because accounts outside iCloud use other stores and entity names. `get_share_metadata` SHALL accept the same forms for a note in the store. The batch tools SHALL hand each note to Notes once, however often and in whatever form it is named, because deleting a note a second time removes it permanently. Notes takes an id in any letter case, so two ids that would reach Notes and differ only in letter case SHALL count as one. An id of a folder or an account SHALL be rejected before anything is written, also when something follows its PK and in any letter case. The tools that hand an id to Notes SHALL reject one that has a character outside printable ASCII the same way: no id of Notes has one, and AppleScript leaves some of them out, so that Notes would get another id than the one that was checked. Without the permission to read the store, a UUID SHALL be rejected with the Full Disk Access message.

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

After `delete_note`, `undo` SHALL move the note from Recently Deleted back to the folder it was in, keeping its id. When the note no longer exists, `undo` SHALL create a note from the captured body in the same folder, and the answer SHALL carry the new id. Every step of the undo history and of the redo history that is about the note, the undone delete included, SHALL then be about the new note, also when the step names the old id in another letter case, and also when it only says why it cannot be undone. Nothing else in the words of a step SHALL change, also when the name of a folder has the old id in it. After `update_note`, `undo` SHALL restore the title and the body that the call changed, and SHALL NOT write a part that the call did not change. The title counts as a part of a body that was replaced, because Notes takes the title from a new body: `undo` of an update that gave a body SHALL restore the title too, also when the call gave no title, and also over a title that was given to the note after the update. `update_note` SHALL change only the parts that the call gives as text; null in an MCP call counts as not given. A call that gives neither a title nor a body SHALL be rejected, with nothing written and nothing recorded. After `create_note`, `undo` SHALL move the created note to Recently Deleted, and SHALL NOT delete a note that is already there. `create_notes_batch` SHALL count as one create for each note, so that `undo` reverts one of its notes at a time. When Notes does not tell the folder of the created note, `undo` SHALL delete nothing, return an error and keep the operation; older operations wait behind it until Notes tells the folder. A `redo` SHALL put its operation back in the undo history only when it worked. `redo` of an `update_note`, a `delete_note` or a `move_note` is a write of its own: the operation SHALL then hold what the note was like just before the `redo`, so that `undo` restores a change that was made in between, and the later steps of the redo history SHALL stay. `redo` SHALL therefore read the note first and SHALL do the write only when it got what `undo` needs. When the read ends in an error, `redo` SHALL return that error. When Notes does not tell the folder of a note to delete or to move, or the body of a locked note whose body the `redo` would replace, `redo` SHALL answer `redone: false` with the reason in `reason`. In both cases nothing SHALL be changed in Notes, and no step SHALL be added to the undo history. When its write ended in an error, the requirement on a write whose outcome is not known SHALL say whether the undo history gets a step. When a `redo` ends in an error or is refused, the redo history SHALL be emptied, because its later steps build on the one that did not happen. After `move_note`, `undo` SHALL move the note to the folder it came from, identified by folder id.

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

#### Scenario: Note is made again under a new id

- **WHEN** `undo` of a delete had to make the note again and `undo` or `redo` is called after it
- **THEN** the call is about the new note

##### Example: delete is redone

- **GIVEN** note PK 3 was deleted by `delete_note`, removed from Recently Deleted, and made again by `undo` as note `N`
- **WHEN** `redo` and then `undo` are called
- **THEN** `redo` answers `redone: true` and `deleted note N`, `N` is in Recently Deleted after it, and `undo` moves `N` back with no `restored_as` in its answer

##### Example: older change is undone

- **GIVEN** an `update_note` with a title or with a body, or a `move_note`, of note PK 3, and then twice: `delete_note`, removal from Recently Deleted, and an `undo` that made the note again
- **WHEN** `undo` is called
- **THEN** it answers `undone: true`, and the only note has the title, the body and the folder from before the first change

##### Example: created note is made again

- **GIVEN** a note made by `create_note`, deleted by `delete_note`, removed from Recently Deleted, and made again by `undo`
- **WHEN** `undo` is called
- **THEN** it answers `undone: true`, and the new note is in Recently Deleted

##### Example: later change is redone

- **GIVEN** a `delete_note` and an `update_note` with the title `New` of the same note, both undone, where the note was removed from Recently Deleted before the second `undo`
- **WHEN** `redo` is called twice
- **THEN** both answer `redone: true`, and the new note is in Recently Deleted with the title `New`

##### Example: redo fails

- **GIVEN** an `update_note` with a title, then a `delete_note` whose `undo` made the note again, and a Notes that answers the write of the `redo` with error -1712 and does nothing
- **WHEN** `undo` is called twice after Notes recovered
- **THEN** the first one answers `undone: false` and names the new id, the second one restores the title, and there is one note

##### Example: step without an undo

- **GIVEN** an `update_note` before which the note could not be read, an `update_note` that ended in error -1712, and then a `delete_note` whose `undo` made the note again
- **WHEN** `undo` is called twice
- **THEN** both answer `undone: false`, and their `operation` names the new id

##### Example: id in another letter case

- **GIVEN** a step about `x-coredata://store-1/icnote/p3` and one about `x-coredata://STORE-1/ICNote/p30`
- **WHEN** `x-coredata://STORE-1/ICNote/p3` is made again
- **THEN** the first step is about the new note and the second one is unchanged

##### Example: id in the name of a folder

- **GIVEN** three steps about the note `p3`, each a move to the folder `about p3 only` or `p3`: one that can be undone, one that cannot, and one whose outcome is not known
- **WHEN** `p3` is made again as `new`
- **THEN** each step says `moved note new to` and the name of the folder as it was

#### Scenario: Update is undone

- **WHEN** a note is updated and `undo` is called
- **THEN** each part that the update changed has its earlier value

##### Example: title and body

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` sets title `Changed` and body `<div>other</div>`, then `undo` is called
- **THEN** the title is `Groceries` and the body is `<div>Groceries</div><div>milk</div>`

##### Example: title was changed after an update of the body

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` sets only the body `<div>other</div>`, the note gets the title `Renamed` in Notes, and `undo` is called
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

#### Scenario: Redo is undone

- **WHEN** `redo` did an operation again and `undo` is called
- **THEN** the note is as it was just before the `redo`

##### Example: note was changed before the redo

- **GIVEN** note PK 3; one of `update_note` with a title, with a body, or with both, `delete_note`, or `move_note` to `Archive`, and its `undo`; then the title `Edited`, the body `<div>edited</div>` and the folder `Work` given to the note in Notes
- **WHEN** `redo` and then `undo` are called
- **THEN** `redo` answers `redone: true`, `undo` answers `undone: true`, and the note has the title `Edited`, the body `<div>edited</div>` and the folder `Work`

##### Example: note is gone after the redo of a delete

- **GIVEN** a `delete_note` that was undone, the same change in Notes, a `redo`, and then a note that was removed from Recently Deleted
- **WHEN** `undo` is called
- **THEN** the note that it makes has the title `Edited` and the body `<div>edited</div>` and is in `Work`

##### Example: two changes are done again

- **GIVEN** two `update_note` calls that set the titles `One` and `Two`, both undone
- **WHEN** `redo`, `redo`, `undo` and `undo` are called
- **THEN** the titles are `One`, `Two`, `One` and `Groceries`

#### Scenario: Redo would lose what the note is like

- **WHEN** Notes does not tell what `undo` of a `redo` would need
- **THEN** `redo` changes nothing and says so

##### Example: state before a redo is not known

- **GIVEN** one of the writes of the first example of the previous scenario, its `undo`, the same change in Notes, and then a Notes that answers reads with an error
- **WHEN** `redo` is called
- **THEN** the call returns the error, Notes receives no write, the note keeps the change, and the undo depth and the redo depth are 0

##### Example: note was locked, or its folder is not known

- **GIVEN** the same, but with a Notes that answers: for the two updates with a body the note is locked, and for `delete_note` and `move_note` Notes does not tell its folder
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason that says that nothing was changed, Notes receives no write, the note keeps the change, and the undo depth and the redo depth are 0

#### Scenario: Redo meets an error

- **WHEN** Notes answers the write of a `redo` with an error
- **THEN** the caller gets the error, the redo history is empty, and the next `undo` does not revert an older change, unless the error says that nothing was done

##### Example: redo does not answer in time

- **GIVEN** two `update_note` calls that set the titles `One` and `Two`, both undone
- **WHEN** Notes answers `redo` with AppleScript error -1712
- **THEN** the call returns the error, the undo depth is 1 and the redo depth is 0; `undo` then answers `undone: false`, changes nothing, and leaves an undo depth of 0

##### Example: redo that Notes did not get

- **GIVEN** a note `Older` made by `create_note`, and then an `update_note`, a `delete_note` or a `move_note` that was undone
- **WHEN** `redo` ends in error -1728, -1743 or -600, or its script does not compile
- **THEN** the error does not say that the change may have been made, nothing changes in Notes, the undo depth is 1 and the redo depth is 0, and `undo` reverts the older `create_note`

#### Scenario: Move is undone

- **WHEN** a note is moved and `undo` is called
- **THEN** the note is in the folder it came from

##### Example: move and undo

- **GIVEN** note PK 3 in the folder with id `x-coredata://STORE-1/ICFolder/p2`
- **WHEN** `move_note` moves it to `Archive`, then `undo` is called
- **THEN** Notes receives a move to the folder id `x-coredata://STORE-1/ICFolder/p2`

---
### Requirement: Tools SHALL say when undo cannot restore

The earlier state SHALL be read from Notes and not from the SQLite store, which can lag behind a write. `delete_note`, `update_note` and `move_note` SHALL include `undo_available` in their result. When the earlier state could not be captured, `undo_available` SHALL be `false` with the reason in `undo_unavailable_reason`, and `update_note` and `move_note` SHALL still carry out the write. `delete_note` SHALL delete nothing when the read failed or Notes did not tell where the note is, as the requirement on the look at the folder says, because a delete in Recently Deleted is permanent. `redo` SHALL NOT do the write when the earlier state could not be captured, as the requirement on what `undo` restores says. `undo` of such an operation SHALL answer `undone: false` with the reason, change nothing in Notes, and remove the operation from the undo history so that the next `undo` reaches the one before it. When the folder of a deleted note was captured and its content was not, as for a locked note, the result of `delete_note`, and of its `redo`, SHALL say so in `undo_limit`. Deleting a note that is already in Recently Deleted is permanent, so its result SHALL have `undo_available: false`. A note loses its attachments when its body is replaced, and the body that Notes gives does not contain them. `undo_limit` SHALL say so whether or not the note has any: in the results of an `update_note` with undo available and of a `redo` that replace the body, and in the answer of an `undo` that writes a body or makes the note again. With `--cli` every call is a process of its own, so `undo_available` SHALL be `false` there.

#### Scenario: Earlier state is not captured

- **WHEN** Notes cannot give the earlier state of a note that is updated or moved
- **THEN** the write tool and `undo` both say that undo is not available

##### Example: capture fails

- **GIVEN** Notes answers the read before the write with an error
- **WHEN** `update_note` or `move_note` is called, then `undo`
- **THEN** the write reaches Notes, its result has `undo_available: false` with a reason, `undo` answers `undone: false` with a reason, and `undo` sends nothing to Notes

##### Example: older operation stays reachable

- **GIVEN** an `update_note` whose earlier state was captured, then a `move_note` of another note whose state was not
- **WHEN** `undo` is called twice
- **THEN** the first answer is `undone: false` and the second is `undone: true` for the update

#### Scenario: Content of a locked note is not captured

- **WHEN** a locked note is deleted
- **THEN** the result says that undo works only while the note is in Recently Deleted

##### Example: locked note

- **GIVEN** Notes reports note PK 3 as password protected
- **WHEN** `delete_note` is called
- **THEN** the result has `undo_available: true` and an `undo_limit` text, and `undo` moves the note back

##### Example: note was locked before a redo

- **GIVEN** a `delete_note` that was undone, and a note that was locked after it
- **WHEN** `redo` is called
- **THEN** the answer has `redone: true` and an `undo_limit` text

#### Scenario: Undo could restore less than the caller expects

- **WHEN** a write cannot be reverted in full
- **THEN** its result says so

##### Example: note is already in Recently Deleted

- **GIVEN** note PK 3 is in Recently Deleted, and a Notes that tells the id of the folder or does not
- **WHEN** `delete_note` is called, then `undo`
- **THEN** the result has `undo_available: false` with the reason that the delete is permanent, `undo` answers `undone: false`, and no note was made

##### Example: attachments

- **GIVEN** note PK 3
- **WHEN** `update_note` sets the body, then `undo` and `redo` are called
- **THEN** all three answers have an `undo_limit` that names attachments, and none has it when `update_note` sets only the title

##### Example: one process per call

- **GIVEN** a server that keeps no undo history, as with `--cli`
- **WHEN** `update_note` is called
- **THEN** the note is updated and the result has `undo_available: false` with a reason

---
### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error, and for one that comes after `undo` of an `update_note` wrote the old body, the tool SHALL return the error and keep the operation, so that `undo` can be called again. One case is different: when Notes answers with an error while a deleted note is made again, and the error does not say that nothing was done, the note may exist already, so `undo` SHALL answer `undone: false`, name the error in the reason, and remove the operation. An empty id of the new note counts as such an error, so no step gets it in place of the old one. An older `delete_note` of the same note in the undo history, also one that names the note in another letter case, SHALL then not make the note again: `undo` of it SHALL answer `undone: false` with the reason that the note may have been made again in the folder from which the later delete took it, which can be another folder than the one of this step, SHALL carry the title and the body that this step captured, and SHALL change nothing in Notes. Only error -1728 before the note was made says that it does not exist; the older steps then stay as they are. After `undo` moved a note back to its folder, it SHALL ask Notes nothing more about the note, because an error to such a question tells nothing about the move. When the operation is removed because the note no longer exists, or may have been made again, the answer SHALL carry a captured body in `captured_title` and `captured_body_html`. An operation SHALL become available to `redo` only after its undo worked.

#### Scenario: Undo meets an error

- **WHEN** Notes answers an undo with an error
- **THEN** the caller learns that the undo did not work

##### Example: undo stops between the body and the title

- **GIVEN** note PK 3 with title `Shopping list` and body `<div>Groceries</div><div>milk</div>`, whose body `update_note` replaced, and a Notes that writes a body and then answers the write of the title with error -1728
- **WHEN** `undo` is called, and again after Notes recovered
- **THEN** the first call returns an error, and after the second the note has the old title and the old body

##### Example: undo is refused before it changes anything

- **GIVEN** an `update_note` of note PK 3 that set the title, or the body, and then a Notes that answers every write with error -1728
- **WHEN** `undo` is called twice
- **THEN** the first call answers `undone: false` with the old title and the old body, and the second that the history is empty

##### Example: Notes does not answer in time

- **GIVEN** a `move_note` whose earlier state was captured
- **WHEN** Notes answers the undo with AppleScript error -1712, and `undo` is called again after Notes recovered
- **THEN** the first call returns the error with undo depth 1 and redo depth 0, and the second answers `undone: true`

##### Example: folder no longer exists

- **GIVEN** a `delete_note` whose earlier state was captured, and the folder was deleted afterwards
- **WHEN** `undo` is called
- **THEN** the answer is `undone: false` with a reason, and the undo depth and the redo depth are 0

##### Example: note and folder are gone

- **GIVEN** a `delete_note` whose earlier state was captured, and neither the note nor its folder exists any more
- **WHEN** `undo` is called
- **THEN** the answer is `undone: false` and has the title in `captured_title` and the body in `captured_body_html`

##### Example: new note does not answer in time

- **GIVEN** a deleted note that was removed from Recently Deleted
- **WHEN** Notes makes the note again but answers with AppleScript error -1712, and `undo` is called twice
- **THEN** both answers are `undone: false`, the first carries the captured body, and one note was made

##### Example: older delete after a new note that may be there

- **GIVEN** note PK 3, deleted by `delete_note`, moved to `Inbox` by `move_note`, deleted again, and then removed from Recently Deleted
- **WHEN** Notes makes the note again but answers with error -1712 or -609, and `undo` is called three times
- **THEN** all answers are `undone: false`, the reason of the third is that the note may have been made again, the third has the title and the body of the first delete, one note was made, and the undo depth is 0

##### Example: older delete from another folder

- **GIVEN** note PK 3 in `Inbox`, deleted by `delete_note`, moved to `Archive` by `move_note`, deleted again, and then removed from Recently Deleted
- **WHEN** Notes makes the note again but answers with error -609, and `undo` is called three times
- **THEN** all answers are `undone: false`, the only note is in `Archive`, and the reason of the third says that the note may be in the folder from which the later delete took it

##### Example: older delete and a new id for another note

- **GIVEN** a note made by `create_note`; note PK 3, deleted by `delete_note`; then that other note, deleted too; then PK 3, moved to `Inbox` and deleted again; and both notes removed from Recently Deleted
- **WHEN** Notes makes PK 3 again but answers with error -1712, recovers after the second `undo`, and `undo` is called four times
- **THEN** the third answer has `restored_as` for the other note, and the fourth is `undone: false`, names PK 3, and has the title and the body of PK 3

##### Example: older delete after a new note that was not made

- **GIVEN** note PK 3, deleted by `delete_note`, moved to `Archive` by `move_note`, deleted again, and then removed from Recently Deleted; and the folder `Archive` was deleted
- **WHEN** `undo` is called three times
- **THEN** the first two answers are `undone: false`, the third is `undone: true` with `restored_as`, and the only note is in `Inbox`

##### Example: older delete in another letter case

- **GIVEN** a delete of `x-coredata://store-1/icnote/p3` and one of `x-coredata://STORE-1/ICNote/p30` in the undo history
- **WHEN** `x-coredata://STORE-1/ICNote/p3` may have been made again
- **THEN** the first step says that it cannot be undone, and the second one is unchanged

##### Example: new note stops the undo

- **GIVEN** a deleted note with title `Groceries` or `Shopping list` and body `<div>Groceries</div><div>milk</div>` that was removed from Recently Deleted
- **WHEN** Notes makes the note again and then answers the write of the title, or the question for the id, with error -1712, -1728 or -609, and `undo` is called twice
- **THEN** the first answer is `undone: false` with the number of the error in the reason and the title and body of the note, the second says that the history is empty, and one note was made

##### Example: new note that Notes was not asked for

- **GIVEN** a deleted note that was removed from Recently Deleted
- **WHEN** `undo` is called twice, and the first time the request for the new note ends in error -1743 or -600, or its script does not compile
- **THEN** the first answer is that error, the second is `undone: true`, and there is one note

##### Example: note is made again with an empty id

- **GIVEN** an `update_note` with a title and then a `delete_note` of note PK 3, which was removed from Recently Deleted, and a Notes that answers with an empty text when it makes the note again
- **WHEN** `undo` is called twice
- **THEN** the first answers `undone: false` with the reason that it is not known whether the note was made, and the second one is about the update of note PK 3

##### Example: moved note is not found under its old id

- **GIVEN** a `move_note` or a `delete_note` of note PK 3, and a Notes that answers every question for the id of the note with error -1728 once that call was made
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true` without `restored_as`, and the only note is in `Inbox` with its title and body

---
### Requirement: Changes and undo steps SHALL run one at a time on the main thread

Every tool that changes notes or folders, and `undo`, `redo` and `undo_history`, SHALL run as one step: no other of these tools starts between its first look at the undo history and its last change to it. Every script SHALL run on the main thread, whichever thread a tool call arrives on, because the answer to an Apple event that another thread sends comes many seconds late or not before the timeout.

#### Scenario: Calls overlap

- **WHEN** a client sends a call before the previous one was answered
- **THEN** each operation is recorded and reverted once

##### Example: two undo calls at once

- **GIVEN** an `update_note` and then a `move_note` of note PK 3, and a Notes that takes 0.1 seconds for each write
- **WHEN** `undo` is called twice at the same time
- **THEN** both answers are `undone: true` for different operations, the note has its earlier title and folder, and the undo depth is 0

##### Example: write during an undo

- **GIVEN** a `move_note` of note PK 3, and a Notes that takes 0.5 seconds to move a note
- **WHEN** `undo` is called, `create_note` is called 0.1 seconds later, and then `undo` until the history is empty
- **THEN** the note is in its first folder and the created note is in Recently Deleted

#### Scenario: Call arrives on another thread

- **WHEN** a tool call is handled on a thread of the concurrency pool
- **THEN** its script runs on the main thread

##### Example: script from another thread

- **GIVEN** a caller that is not on the main thread
- **WHEN** it runs a script through the controller
- **THEN** the script runs on the main thread, and the caller gets its result

---
### Requirement: get_note SHALL say what it cannot give without the store

When the answer of `get_note` comes from AppleScript, `folder` SHALL be the folder that holds the note and `account` the account that holds that folder, also for a folder inside a folder; both SHALL be empty when Notes does not tell them or answers the question with an error. A body SHALL be returned whatever characters it has. The answer SHALL have `locked`; for a locked note it SHALL have no `body_html` and no `body_text`, so that it does not look like an empty note. The other fields that it does not have are listed in it (specification `notes-store-reading`).

#### Scenario: Store is not readable

- **WHEN** `get_note` is called without Full Disk Access
- **THEN** the answer tells a locked note from an empty one

##### Example: locked note without the store

- **GIVEN** no permission to read the store, and Notes reports note PK 3 as password protected
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: true`, the title, and neither `body_html` nor `body_text`

##### Example: folder cannot be read

- **GIVEN** no permission to read the store, and a Notes that answers the question for the folder of note PK 3 with error -1728
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has the title, and `folder` and `account` are empty

##### Example: body with a tab

- **GIVEN** no permission to read the store, and note PK 3 with a tab in its body
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: false` and the body with its tab

---
### Requirement: AppleScript SHALL read a text as it was given to the script

Every text that a tool puts into a script SHALL be one string literal that AppleScript reads as the same text, whatever characters it has and also when it has thousands of lines. Three characters are different: a line feed becomes a return, which is how AppleScript writes a line break; a NUL is left out, because it would end the script; and AppleScript drops a U+FEFF at the very start of a text. What Notes makes of the text afterwards is not part of this requirement.

#### Scenario: Text is put into a script

- **WHEN** a tool puts a text into a script
- **THEN** AppleScript reads that text, and no part of it as script

##### Example: characters that end or change a literal

- **GIVEN** a script that returns the literal of the input
- **WHEN** it runs
- **THEN** it returns the output

| Input | Output |
| ----- | ------ |
| `a`, quotation mark, U+0301, `b` | the same |
| `a`, backslash, `rb` | the same |
| `a`, tab, `b` | the same |
| `a`, line feed, `b` | `a`, return, `b` |
| `a`, NUL, `b` | `ab` |
| U+FEFF, `a`, U+FEFF, `b` | `a`, U+FEFF, `b` |

##### Example: 20,000 lines

- **GIVEN** a text of 20,000 lines
- **WHEN** a script that returns its literal runs
- **THEN** it returns all 20,000 lines

---
### Requirement: Redo of a delete SHALL NOT remove a note permanently

Notes removes a note for good when it is deleted while it is in Recently Deleted. Before `redo` deletes a note, it SHALL therefore ask Notes in which folder the note is, and SHALL delete it only when Notes tells a folder other than Recently Deleted. When the note is already in Recently Deleted, or Notes does not tell its folder, `redo` SHALL send no delete and SHALL answer `redone: false` with the reason in `reason`. That is a refused `redo`, so the redo history is emptied and the undo history does not change.

#### Scenario: Delete is redone

- **WHEN** the undo of a `delete_note` is followed by `redo`
- **THEN** the note is deleted only when that moves it to Recently Deleted

##### Example: note is back in its folder

- **GIVEN** note PK 3 of the test store, deleted by `delete_note` and brought back by `undo`
- **WHEN** `redo` is called, then `undo`
- **THEN** `redo` answers `redone: true` and the note is in Recently Deleted, and `undo` brings it back to `Inbox`

##### Example: note was deleted again

- **GIVEN** note PK 3 of the test store, deleted by `delete_note`, brought back by `undo` and deleted by `delete_notes_batch`
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason that names Recently Deleted, Notes receives no delete, the note is still in Recently Deleted, and the undo depth and the redo depth are 0

##### Example: Notes does not tell the folder

- **GIVEN** note PK 3 of the test store, deleted by `delete_note` and brought back by `undo`, and a Notes that does not tell the folder of the note
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason, Notes receives no delete, the note is still in `Inbox`, and the undo depth and the redo depth are 0

##### Example: note was created and deleted

- **GIVEN** `create_note`, then `delete_note` of that note, both undone
- **WHEN** `redo` is called twice
- **THEN** both answers are `redone: false`, Notes receives no delete, and the note is still in Recently Deleted

---
### Requirement: Batch tools SHALL say what was done when they stop

`create_notes_batch`, `move_notes_batch` and `delete_notes_batch` SHALL do their items one at a time in the order given, and SHALL stop at the first item that fails. The answer SHALL then be an error whose text has the reason and a JSON object that says what was done. For `move_notes_batch` the object SHALL have the ids in `moved`, `failed` and `not_tried`; for `delete_notes_batch` the ids in `deleted`, `already_in_recently_deleted`, `failed` and `not_tried`; for `create_notes_batch` the ids of the new notes in `ids`, their number in `count`, and in `failed_index` the place in `notes` of the entry that failed, counted from 0. When the item failed after Notes was asked to write it, the text SHALL say that the item may have been done all the same, unless the error says that nothing was done, as the requirement on a write whose outcome is not known tells. A tool that moves a note to a folder that is given by name SHALL NOT read the note again after the move, so that a failure of that read cannot make a moved note count as failed. An id or an entry that is not valid SHALL be refused before the first item, with an error that has no JSON object; nothing was done then. The ids in the object are those that were handed to Notes. `create_notes_batch` SHALL record each note in the undo history as soon as it is made, so that a later failure does not leave it out.

#### Scenario: Item in the middle fails

- **WHEN** Notes refuses an item of a batch after it did an earlier one
- **THEN** the caller gets an error that says which items were done, which one failed and which were not tried

##### Example: move stops

- **GIVEN** note PK 3 of the test store and a note `B` made by `create_note`, both in `Inbox`
- **WHEN** `move_notes_batch` is called with PK 3, the id of no note, and `B`, to `Archive`
- **THEN** the call fails, and its text has PK 3 in `moved`, the second id in `failed` and `B` in `not_tried`; PK 3 is in `Archive` and `B` in `Inbox`

##### Example: delete stops

- **GIVEN** note PK 3 of the test store and a note `B` made by `create_note`, both in `Inbox`
- **WHEN** `delete_notes_batch` is called with PK 3, the id of no note, and `B`
- **THEN** the call fails, and its text has PK 3 in `deleted`, the second id in `failed` and `B` in `not_tried`; PK 3 is in Recently Deleted and `B` in `Inbox`

##### Example: create stops

- **GIVEN** a `create_note` that made `Old`
- **WHEN** `create_notes_batch` is called with `One`, `Two` in a folder that does not exist, and `Three`, and then `undo`
- **THEN** the batch fails, and its text has the id of `One` in `ids`, `count` 1 and `failed_index` 1; `Three` was not made; `undo` moves `One` to Recently Deleted and `Old` stays where it is

#### Scenario: Notes does not say whether the item was done

- **WHEN** an item of a batch fails
- **THEN** the text says that the item may have been done all the same only when Notes was asked to write it and the error does not say that nothing was done

##### Example: write or look fails

- **GIVEN** the test store
- **WHEN** the tool of each row is called for one item, and the step of that row ends with the error of that row
- **THEN** the call fails with that error, and the text does or does not say that the item may have been done

| Tool | Step | Error | May have been done |
| ---- | ---- | ----- | ------------------ |
| `create_notes_batch` | make the note | -1712 | said |
| `move_notes_batch` | move the note | -1712 | said |
| `delete_notes_batch` | delete the note | -1712 | said |
| `create_notes_batch` | make the note | -609 | said |
| `move_notes_batch` | move the note | -609 | said |
| `delete_notes_batch` | delete the note | -609 | said |
| `create_notes_batch` | make the note | -1728 | not said |
| `move_notes_batch` | move the note | -1728 | not said |
| `delete_notes_batch` | delete the note | -1728 | not said |
| each of the three | write the note | -1743 | not said |
| each of the three | write the note | -600 | not said |
| `delete_notes_batch` | ask whether there is the note | -1712 | not said |

#### Scenario: Moved note is not found under its old id

- **WHEN** Notes moves the notes of a batch and does not find them under their old ids afterwards
- **THEN** the batch counts them as moved

##### Example: moved notes cannot be found again

- **GIVEN** a Notes that answers error -1728 when a note is read after it was moved
- **WHEN** `move_notes_batch` is called with two notes
- **THEN** the call works and `moved_count` is 2

---
### Requirement: delete_notes_batch SHALL NOT delete a note that is in Recently Deleted

Notes removes a note for good when it is deleted while it is in Recently Deleted. Before `delete_notes_batch` deletes a note, it SHALL therefore ask Notes in which folder the note is, and SHALL delete it only when Notes tells a folder other than Recently Deleted. A note that is already in Recently Deleted SHALL be left there; it is not an error, it SHALL NOT count in `deleted_count`, and the answer SHALL name it in `already_in_recently_deleted`. When Notes does not tell the folder, the batch SHALL stop at that note as it does at any item that fails. Repeating a call that stopped therefore does not remove the notes that it moved to Recently Deleted. This requirement is only about notes that are in Recently Deleted. Apple's guide says that an account outside iCloud, and iCloud notes that were not upgraded, have no Recently Deleted; a delete is permanent there, by `delete_notes_batch` as by `delete_note`, and the tool does not look for that.

#### Scenario: Batch has a note that is in Recently Deleted

- **WHEN** `delete_notes_batch` comes to a note that is already in Recently Deleted
- **THEN** the note stays there and the batch goes on

##### Example: same call again

- **GIVEN** note PK 3 of the test store
- **WHEN** `delete_notes_batch` is called twice with PK 3 and the id of no note
- **THEN** both calls fail, the second has PK 3 in `already_in_recently_deleted` and an empty `deleted`, Notes receives one delete in all, and PK 3 is in Recently Deleted

##### Example: one of two is already there

- **GIVEN** note PK 3 of the test store in Recently Deleted and a note `B` made by `create_note`
- **WHEN** `delete_notes_batch` is called with PK 3 and `B`
- **THEN** the call works, `deleted_count` is 1, `already_in_recently_deleted` has PK 3, and both notes are in Recently Deleted

#### Scenario: Folder is not told to the batch

- **WHEN** Notes does not tell the folder of a note that `delete_notes_batch` comes to
- **THEN** the batch stops and does not delete that note

##### Example: batch without a folder

- **GIVEN** note PK 3 of the test store and a Notes that does not tell the folder of a note
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** the call fails with PK 3 in `failed`, Notes receives no delete, and PK 3 is still in `Inbox`

---
### Requirement: Batch tools SHALL refuse an id that is not text

`move_notes_batch` and `delete_notes_batch` SHALL refuse a call in which an entry of `ids` is not text, for example a null, a number or an object. The error SHALL name the first such entry by its place in `ids`, counted from 0. Nothing SHALL be handed to Notes, also not the entries before it. Such an entry SHALL NOT be left out without a word.

#### Scenario: An entry of ids is not text

- **WHEN** a batch tool that takes `ids` is called with an entry that is not text
- **THEN** it answers with an error that names the entry, and Notes receives nothing

##### Example: entry that is not text

- **GIVEN** the test store
- **WHEN** `move_notes_batch` and `delete_notes_batch` are called with `ids` that has `NOTE-3` and then a null, the number 7 or an object, in an MCP call and with `--cli`
- **THEN** the answer is the error `ids[1] is not text. No note was changed.` and Notes receives nothing

---
### Requirement: update_note SHALL leave the note with the title that was given or that it had

Notes takes the title of a note from the first line of a body that is written. After `update_note` with a title and a body, the note SHALL have that title and that body. After `update_note` with only a body, the note SHALL have that body and the title that it had before the call, also when the first line of the body is another text. `redo` of an update SHALL have the same result as the update, but an update without a title SHALL keep the title that the note has just before the `redo`.

#### Scenario: Body is replaced

- **WHEN** `update_note` is called with a body
- **THEN** the title of the note is the given one, or without a given title the one that it had

##### Example: new title and new body

- **GIVEN** note PK 3 of the test store with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` sets title `Shopping` and body `<div>bread</div><div>butter</div>`, then `undo` and `redo` are called
- **THEN** the note has the new title and the new body after the update, the old title and the old body after `undo`, and the new ones again after `redo`

##### Example: new body only

- **GIVEN** note PK 3 of the test store with title `Groceries` and body `<div>Groceries</div><div>milk</div>`
- **WHEN** `update_note` sets only the body `<div>bread</div><div>butter</div>`, then `undo` and `redo` are called
- **THEN** the title is `Groceries` after each of the three calls, and the body is the new one, the old one and the new one

##### Example: title changed before redo

- **GIVEN** note PK 3 of the test store; `update_note` set only the body `<div>bread</div>`, `undo` was called, and then the title `Edited` was written in Notes
- **WHEN** `redo` is called
- **THEN** the note has the title `Edited` and the body `<div>bread</div>`

---
### Requirement: Undo SHALL NOT pass over a write whose outcome is not known

Notes can answer a write with an error, or not in time, after it made the change, in full or in part. When the write of `create_note`, of an entry of `create_notes_batch`, of `update_note`, `delete_note` or `move_note`, or of a `redo` ends in an error, its outcome is therefore not known, unless the error says that nothing was done: the note or the folder does not exist (-1728), macOS does not let the server ask Notes (-1743), Notes is not running (-600), or the script does not compile. This list is closed. `update_note` writes the body and then the title, and `create_note` makes the note and then reads its id: when one of these numbers comes after the first of these steps was done, the outcome SHALL count as not known, and the error SHALL still name the number. Once the title is written, or found to be the wanted one, `update_note` SHALL ask Notes nothing more, because an error to such a question tells nothing about the change; the same holds for `undo` of an `update_note`. Every other error counts, also -609, with which the connection to Notes ends while it can be at work. The error of the call SHALL then say that the change may have been made. When the call would have changed the title or the body of a note, or deleted it, and the note could be read just before the write, the error SHALL carry what it contained at that moment: the title in `captured_title`, and the body in `captured_body_html` unless the note is locked. It SHALL do so also with `--cli`, for a delete that `undo` could not revert, and for a `redo`. The undo history SHALL get a step for the write, and the redo history SHALL be empty after it, as after a write that worked. `undo` of that step SHALL answer `undone: false` with the reason that the outcome is not known, SHALL carry the same title and body, SHALL change nothing in Notes, and SHALL remove the step, so that only another `undo` reaches the change before it. `undo` SHALL NOT try to revert the write, because writing the old body again would cost the note its attachments when the change was not made. A call that ends before it asks Notes for the write, and an error that says that nothing was done, SHALL leave no step. When Notes answers `create_note`, or an entry of `create_notes_batch`, without an error but with an empty id, the note is there and cannot be named, so this counts as a write whose outcome is not known.

#### Scenario: Write ends in an error

- **WHEN** a write ends in an error that does not say that nothing was done
- **THEN** the caller learns that the change may have been made, and the next `undo` changes nothing

##### Example: answer comes too late

- **GIVEN** the test store, a note `Older` made by `create_note`, and a Notes that makes each change and then answers with AppleScript error -1712
- **WHEN** each of these is called: `update_note` of note PK 3 with a title and a body, and with a title only, `delete_note` of it, `move_note` of it to `Archive`, `create_note`, and `create_notes_batch` with one entry; and then `undo` twice
- **THEN** each call is an error that has -1712 and says that the change may have been made; the first `undo` answers `undone: false` with a reason and changes nothing; the second moves `Older` to Recently Deleted

##### Example: old title and body

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`, and a Notes that answers as in the previous example
- **WHEN** `update_note` sets only the body `<div>bread</div>`, or `delete_note` deletes the note, each with an undo history and with `--cli`, and `undo` is called where there is a history
- **THEN** the errors and the answers of `undo` have `Groceries` in `captured_title` and the old body in `captured_body_html`

##### Example: delete that cannot be undone

- **GIVEN** the same note, in Recently Deleted, and a Notes that answers as in the first example
- **WHEN** `delete_note` and then `undo` are called
- **THEN** the error and the answer of `undo` have the title and the body of the note

##### Example: redo after an edit

- **GIVEN** a note `Older` made by `create_note`; one of the first four calls of the first example, which worked, and its `undo`; then the title `Edited` and the body `<div>edited</div>` written in Notes
- **WHEN** `redo` is called while Notes answers as in the first example, and then `undo` twice
- **THEN** `redo` is an error that says that the change may have been made; the first `undo` changes nothing; for `update_note` and `delete_note` both have `Edited` and `<div>edited</div>`; the second `undo` moves `Older` to Recently Deleted

##### Example: failed write to a locked note

- **GIVEN** note PK 3 locked, with title `Groceries`, and a Notes that answers every write with error -1712
- **WHEN** `update_note` sets a title, or a title and a body, or `delete_note` deletes the note, and then `undo` is called
- **THEN** the error and the answer of `undo` have `Groceries` in `captured_title` and no `captured_body_html`

##### Example: read before the write fails too

- **GIVEN** the store and the note `Older` of the first example, and a Notes that answers every read with error -1712 and answers each write as in that example
- **WHEN** each of its calls of `update_note` and `move_note` is made, and then, when Notes answers in time again, `undo` twice
- **THEN** the call is an error that has -1712, says that the change may have been made and has no title and no body; the first `undo` changes nothing; the second moves `Older` to Recently Deleted

##### Example: nothing left to redo

- **GIVEN** an `update_note` that worked and its `undo`, and then a Notes that answers as in the first example
- **WHEN** `create_note` is called
- **THEN** the redo depth is 0

##### Example: stops between the body and the title

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`, a note `Older` made by `create_note` after it, and a Notes that writes a body and then answers the write of the title with error -1712, -1728, -600 or -1743
- **WHEN** `update_note` sets only the body `<div>bread</div>`, with an undo history and with `--cli`, and `undo` is called where there is a history
- **THEN** the note has the new body and the title `bread`; the error names the number, says that the change may have been made, and has the old title and body; `undo` answers `undone: false` with the same content and changes nothing

##### Example: title alone, and Notes does not tell the id

- **GIVEN** note PK 3 with title `Groceries`, and a Notes that does every write but answers a question for the id of the note with error -1728
- **WHEN** `update_note` sets only the title, `New` or `Groceries`, and then `undo` is called
- **THEN** neither is an error; the note has the given title after the first, and its old title and body after `undo`

##### Example: new note without an id

- **GIVEN** a note `Older` made by `create_note`, and a Notes that makes a note and then answers the question for its id with error -1712, -1728, -600 or -1743
- **WHEN** `create_note`, or `create_notes_batch` with one entry, and then `undo` are called
- **THEN** the error says that the note may have been made, and `undo` answers `undone: false` and changes nothing

##### Example: new note with an empty id

- **GIVEN** a Notes that answers with an empty text
- **WHEN** `create_note`, or `create_notes_batch` with one entry, and then `undo` are called
- **THEN** the error says that Notes did not give the id and that the note may have been made, and `undo` answers `undone: false`; neither `undo` nor `undo_history` says that Notes answered with an error

##### Example: nothing to write to

- **GIVEN** the test store, a note `Older` made by `create_note`, and a Notes that answers every write with error -1728
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

##### Example: Notes is not asked

- **GIVEN** the same store and note, and a macOS that answers every write with error -1743 or -600, or a script that does not compile
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

---
### Requirement: The look at the folder and the delete SHALL be one script

`undo` of a `create_note`, `redo` of a `delete_note` and `delete_notes_batch` delete a note only when it is not in Recently Deleted. So does `delete_note` when Notes told, in the read before the delete, that the note is in another folder. The script that deletes the note SHALL itself ask Notes for the folder, and SHALL ask for the delete only when the folder is another one. A note that goes to Recently Deleted after an earlier read, by hand or by sync, is therefore left there. Notes still gets the question and the delete one after the other, so a short time between the two stays.

A folder counts as Recently Deleted when it has exactly that name, compared code point by code point, and is directly in an account. When Notes does not tell the name of the folder, or tells the name `Recently Deleted` but not what that folder is in, the folder is not known, and the note SHALL NOT be deleted. A failure before the delete SHALL NOT count as a change that may have been made; a failure of the delete itself is subject to the requirement on a write whose outcome is not known. When `redo` finds the note in Recently Deleted only in this script, or its folder is not known there, it SHALL answer `redone: false` as when it had found that before.

When `delete_note` finds the note in Recently Deleted only in this script, it SHALL answer `deleted: false` with a `reason` and with `undo_available: false`. When its folder is not known there, or the look fails, the call SHALL be an error that does not say that the note may have been deleted. The same SHALL hold, and Notes SHALL get no script that deletes, when the read before it failed, when Notes did not tell in it where the note is, and when Notes told in it the name of another folder without its id, which `undo` needs. In all these cases the answer or the error SHALL say that nothing was deleted and that another `delete_note` can delete the note permanently. The error SHALL also say that the caller can look in Notes where the note is, and then try again later or delete it there, and it SHALL keep the number that Notes gave. Two errors have none of these texts: that there is no such note (error -1728), and that the script does not compile, which says that nothing was done. In all these cases the undo history SHALL stay as it is. When Notes told in the read that the note is in Recently Deleted, `delete_note` SHALL delete it permanently.

#### Scenario: Note goes to Recently Deleted meanwhile

- **WHEN** a note goes to Recently Deleted after Notes has answered a read of it, and one of the four deletes it
- **THEN** the note is still in Recently Deleted

##### Example: undo of a create

- **GIVEN** a note made by `create_note`, and a Notes in which that note goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true`, and the note is in Recently Deleted

##### Example: redo of a delete

- **GIVEN** note PK 3 of the test store, deleted by `delete_note` and brought back by `undo`, and a Notes in which it goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason that names Recently Deleted, Notes receives no delete, the note is in Recently Deleted, and the undo depth and the redo depth are 0

##### Example: delete_notes_batch

- **GIVEN** note PK 3 of the test store, and a Notes in which it goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** PK 3 is in Recently Deleted

##### Example: delete_note

- **GIVEN** a `create_note`, note PK 3 of the test store, and a Notes in which PK 3 goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `delete_note` is called with PK 3
- **THEN** the answer has `deleted: false` with a `reason` that names Recently Deleted and says that another `delete_note` would delete the note permanently, and `undo_available: false` with a reason; Notes receives no delete, PK 3 is in Recently Deleted, and the undo depth is 1

#### Scenario: Script looks at the folder

- **WHEN** the script runs
- **THEN** it asks Notes to delete the note only when the note is in a folder other than Recently Deleted

##### Example: what the script does

- **GIVEN** a note `n1`, and a Notes that answers as each row says
- **WHEN** the script runs for `n1`
- **THEN** Notes is asked for the delete or not, and the outcome is the one of the row

| Notes answers | Asked to delete | Outcome |
| ------------- | --------------- | ------- |
| the folder `Inbox` in an account | yes | deleted |
| the folder `Recently Deleted` in an account | no | already in Recently Deleted |
| the folder `Recently Deleted` in another folder | yes | deleted |
| the folder `recently deleted` in an account | yes | deleted |
| a folder without a name | no | folder not known |
| the folder `Recently Deleted`, without what it is in | no | folder not known |
| the folder `Recently Deleted`, in `missing value` | no | folder not known |
| error -1728 or -1712 for the folder | no | folder not known |
| that there is no note `n1` | no | error -1728, nothing was done |
| error -1712 for whether there is a note `n1` | no | error -1712, nothing was done |
| error -1712 or -1728 for the delete | yes | that error |

#### Scenario: Look does not allow the delete

- **WHEN** Notes does not tell, in the read before the script or in the script, where the note is
- **THEN** Notes gets no delete, and the answer does not say that the note was or may have been deleted

##### Example: delete_note does not know where the note is

- **GIVEN** a `create_note`, note PK 3 of the test store in Recently Deleted, and a Notes that answers the read of `delete_note` as the row says
- **WHEN** `delete_note` is called with PK 3, with an undo history and with `--cli`
- **THEN** the call fails with the error of the row, Notes gets no delete, the note is still where it was, and the undo depth is 1

In the fifth row the note is in `Inbox`. In the first five rows the error also says that nothing was deleted, that the caller can look in Notes where the note is and then try again later or delete it there, and that another `delete_note` could delete the note permanently.

| Notes answers | Error |
| ------------- | ----- |
| error -1712 | -1712 |
| something other than a note | what it answered |
| the note without its folder | the folder is not known |
| the note in the folder `Recently Deleted`, without what the folder is in | the folder is not known |
| the note and the name of another folder than `Recently Deleted`, without its id | the id of the folder is not known |
| that there is no such note | -1728 |
| that the script does not compile | nothing was done |

##### Example: failed look before the delete of delete_note

- **GIVEN** note PK 3 of the test store, and a Notes that answers the script as the row says, after it answered the read of `delete_note`
- **WHEN** `delete_note` is called with PK 3
- **THEN** the call fails with the error of the row, its text does not say that the note may have been deleted, Notes gets no delete, and the undo depth is 0

| Notes answers | Error |
| ------------- | ----- |
| a folder without a name | the folder is not known, nothing was deleted, and another `delete_note` could delete the note permanently |
| error -1712 for whether there is the note | -1712, nothing was deleted, and another `delete_note` could delete the note permanently |
| that there is no such note | -1728, without that warning |

##### Example: failed look before the delete of undo and redo

- **GIVEN** the tool of each row with one step to take: for `undo` the `create_note` of a note, for `redo` the `delete_note` of note PK 3 of the test store, undone; and a Notes that answers the script as the row says, after it answered the read that `redo` does first
- **WHEN** the tool is called
- **THEN** the answer is the one of the row, Notes gets no delete, the undo depth is the one of the row, and the redo depth is 0

| Tool | Notes answers | Answer | Undo depth |
| ---- | ------------- | ------ | ---------- |
| `undo` | error -1712 for whether there is the note | that error | 1 |
| `undo` | that there is no such note | `undone: false` with a reason | 0 |
| `redo` | a folder without a name | `redone: false` with a reason | 0 |
| `redo` | error -1712 for whether there is the note | that error | 0 |
| `redo` | that there is no such note | error -1728 | 0 |

##### Example: folder that is not told to a batch

- **GIVEN** note PK 3 of the test store, and a Notes that does not tell its folder
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** the call fails because the folder is not known, its text does not say that the item may have been done, and Notes gets no delete
