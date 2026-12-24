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
