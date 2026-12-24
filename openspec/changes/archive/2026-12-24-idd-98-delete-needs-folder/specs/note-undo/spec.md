## MODIFIED Requirements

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

- **GIVEN** note PK 3 is in Recently Deleted
- **WHEN** `delete_note` is called, then `undo`
- **THEN** the result has `undo_available: false` with a reason, `undo` answers `undone: false`, and no note was made

##### Example: attachments

- **GIVEN** note PK 3
- **WHEN** `update_note` sets the body, then `undo` and `redo` are called
- **THEN** all three answers have an `undo_limit` that names attachments, and none has it when `update_note` sets only the title

##### Example: one process per call

- **GIVEN** a server that keeps no undo history, as with `--cli`
- **WHEN** `update_note` is called
- **THEN** the note is updated and the result has `undo_available: false` with a reason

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

A folder counts as Recently Deleted when it has exactly that name, compared code point by code point, and is directly in an account. When Notes does not tell the name of the folder, or tells that name but not what the folder is in, the folder is not known, and the note SHALL NOT be deleted. A failure before the delete SHALL NOT count as a change that may have been made; a failure of the delete itself is subject to the requirement on a write whose outcome is not known. When `redo` finds the note in Recently Deleted only in this script, or its folder is not known there, it SHALL answer `redone: false` as when it had found that before.

When `delete_note` finds the note in Recently Deleted only in this script, it SHALL answer `deleted: false` with a `reason` and with `undo_available: false`. When its folder is not known there, or the look fails, the call SHALL be an error that does not say that the note may have been deleted. The same SHALL hold, and Notes SHALL get no script that deletes, when the read before it failed or Notes did not tell in it where the note is. In all these cases the answer or the error SHALL say that nothing was deleted and that another `delete_note` can delete the note permanently. The error SHALL also say that the caller can try again later or delete the note in Notes, and it SHALL keep the number that Notes gave. Only when Notes says that there is no such note (error -1728) does the error have none of these texts. In all these cases the undo history SHALL stay as it is. When Notes told in the read that the note is in Recently Deleted, `delete_note` SHALL delete it permanently.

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
- **THEN** the call fails with the error of the row, Notes gets no delete, the note is still in Recently Deleted, and the undo depth is 1

In the first four rows the error also says that nothing was deleted, that the caller can try again later or delete the note in Notes, and that another `delete_note` could delete the note permanently.

| Notes answers | Error |
| ------------- | ----- |
| error -1712 | -1712 |
| something other than a note | what it answered |
| the note without its folder | the folder is not known |
| the note in the folder `Recently Deleted`, without what the folder is in | the folder is not known |
| that there is no such note | -1728 |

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
