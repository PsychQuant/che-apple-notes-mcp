## MODIFIED Requirements

### Requirement: Undo SHALL NOT pass over a write whose outcome is not known

Notes can answer a write with an error, or not in time, after it made the change, in full or in part. When the write of `create_note`, of an entry of `create_notes_batch`, of `update_note`, `delete_note` or `move_note`, or of a `redo` ends in an error, its outcome is therefore not known, unless Notes says that the note or the folder does not exist (error -1728). Every other error counts, also one with which macOS refuses the request, such as -1743, because the server does not tell these apart. The error of the call SHALL then say that the change may have been made. When the call would have changed the title or the body of a note, or deleted it, and the note could be read just before the write, the error SHALL carry what it contained at that moment: the title in `captured_title`, and the body in `captured_body_html` unless the note is locked. It SHALL do so also with `--cli`, for a delete that `undo` could not revert, and for a `redo`. The undo history SHALL get a step for the write, and the redo history SHALL be empty after it, as after a write that worked. `undo` of that step SHALL answer `undone: false` with the reason that the outcome is not known, SHALL carry the same title and body, SHALL change nothing in Notes, and SHALL remove the step, so that only another `undo` reaches the change before it. `undo` SHALL NOT try to revert the write, because writing the old body again would cost the note its attachments when the change was not made. A call that ends before it asks Notes for the write, and error -1728, SHALL leave no step.

#### Scenario: Write ends in an error

- **WHEN** Notes answers a write with an error that does not say that the note or the folder does not exist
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

- **GIVEN** the same note, in Recently Deleted or with a folder that Notes does not tell, and a Notes that answers as in the first example
- **WHEN** `delete_note` and then `undo` are called
- **THEN** the error and the answer of `undo` have the title and the body of the note

##### Example: redo after an edit

- **GIVEN** a note `Older` made by `create_note`; one of the first four calls of the first example, which worked, and its `undo`; then the title `Edited` and the body `<div>edited</div>` written in Notes
- **WHEN** `redo` is called while Notes answers as in the first example, and then `undo` twice
- **THEN** `redo` is an error that says that the change may have been made; the first `undo` changes nothing; for `update_note` and `delete_note` both have `Edited` and `<div>edited</div>`; the second `undo` moves `Older` to Recently Deleted

##### Example: failed write to a locked note

- **GIVEN** note PK 3 locked, with title `Groceries`, and a Notes that answers every write with error -1712
- **WHEN** `update_note` sets a title, or a title and a body, or `delete_note` deletes the note
- **THEN** the error has `Groceries` in `captured_title` and no `captured_body_html`

##### Example: nothing left to redo

- **GIVEN** an `update_note` that worked and its `undo`, and then a Notes that answers as in the first example
- **WHEN** `create_note` is called
- **THEN** the redo depth is 0

##### Example: nothing to write to

- **GIVEN** the test store, a note `Older` made by `create_note`, and a Notes that answers every write with error -1728
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

### Requirement: Undo SHALL restore what the write changed

After `delete_note`, `undo` SHALL move the note from Recently Deleted back to the folder it was in, keeping its id. When the note no longer exists, `undo` SHALL create a note from the captured body in the same folder, and the answer SHALL carry the new id. After `update_note`, `undo` SHALL restore the title and the body that the call changed, and SHALL NOT write a part that the call did not change. The title counts as a part of a body that was replaced, because Notes takes the title from a new body: `undo` of an update that gave a body SHALL restore the title too, also when the call gave no title, and also over a title that was given to the note after the update. `update_note` SHALL change only the parts that the call gives as text; null in an MCP call counts as not given. A call that gives neither a title nor a body SHALL be rejected, with nothing written and nothing recorded. After `create_note`, `undo` SHALL move the created note to Recently Deleted, and SHALL NOT delete a note that is already there. `create_notes_batch` SHALL count as one create for each note, so that `undo` reverts one of its notes at a time. When Notes does not tell the folder of the created note, `undo` SHALL delete nothing, return an error and keep the operation; older operations wait behind it until Notes tells the folder. A `redo` SHALL put its operation back in the undo history only when it worked. When its write ended in an error, the requirement on a write whose outcome is not known SHALL say whether the undo history gets a step. When a `redo` ends in an error or is refused, the redo history SHALL be emptied, because its later steps build on the one that did not happen. After `move_note`, `undo` SHALL move the note to the folder it came from, identified by folder id.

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

#### Scenario: Redo meets an error

- **WHEN** Notes answers a `redo` with an error
- **THEN** the caller gets the error, the redo history is empty, and the next `undo` does not revert an older change, unless the error is -1728

##### Example: redo does not answer in time

- **GIVEN** two `update_note` calls that set the titles `One` and `Two`, both undone
- **WHEN** Notes answers `redo` with AppleScript error -1712
- **THEN** the call returns the error, the undo depth is 1 and the redo depth is 0; `undo` then answers `undone: false`, changes nothing, and leaves an undo depth of 0

#### Scenario: Move is undone

- **WHEN** a note is moved and `undo` is called
- **THEN** the note is in the folder it came from

##### Example: move and undo

- **GIVEN** note PK 3 in the folder with id `x-coredata://STORE-1/ICFolder/p2`
- **WHEN** `move_note` moves it to `Archive`, then `undo` is called
- **THEN** Notes receives a move to the folder id `x-coredata://STORE-1/ICFolder/p2`
