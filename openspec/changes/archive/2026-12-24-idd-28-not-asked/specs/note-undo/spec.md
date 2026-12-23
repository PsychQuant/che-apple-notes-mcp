## MODIFIED Requirements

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

### Requirement: Undo SHALL NOT pass over a write whose outcome is not known

Notes can answer a write with an error, or not in time, after it made the change, in full or in part. When the write of `create_note`, of an entry of `create_notes_batch`, of `update_note`, `delete_note` or `move_note`, or of a `redo` ends in an error, its outcome is therefore not known, unless the error says that nothing was done: the note or the folder does not exist (-1728), macOS does not let the server ask Notes (-1743), Notes is not running (-600), or the script does not compile. This list is closed. `update_note` writes the body and then the title, and `create_note` makes the note and then reads its id: when one of these numbers comes after the first of these steps was done, the outcome SHALL count as not known, and the error SHALL still name the number. After its last write, `update_note` SHALL ask Notes nothing more, because an error to such a question tells nothing about the change; the same holds for `undo` of an `update_note`. Every other error counts, also -609, with which the connection to Notes ends while it can be at work. The error of the call SHALL then say that the change may have been made. When the call would have changed the title or the body of a note, or deleted it, and the note could be read just before the write, the error SHALL carry what it contained at that moment: the title in `captured_title`, and the body in `captured_body_html` unless the note is locked. It SHALL do so also with `--cli`, for a delete that `undo` could not revert, and for a `redo`. The undo history SHALL get a step for the write, and the redo history SHALL be empty after it, as after a write that worked. `undo` of that step SHALL answer `undone: false` with the reason that the outcome is not known, SHALL carry the same title and body, SHALL change nothing in Notes, and SHALL remove the step, so that only another `undo` reaches the change before it. `undo` SHALL NOT try to revert the write, because writing the old body again would cost the note its attachments when the change was not made. A call that ends before it asks Notes for the write, and an error that says that nothing was done, SHALL leave no step.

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

##### Example: nothing to write to

- **GIVEN** the test store, a note `Older` made by `create_note`, and a Notes that answers every write with error -1728
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

##### Example: Notes is not asked

- **GIVEN** the same store and note, and a macOS that answers every write with error -1743 or -600, or a script that does not compile
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error, and for one that comes after `undo` of an `update_note` wrote the old body, the tool SHALL return the error and keep the operation, so that `undo` can be called again. One case is different: when Notes answers with an error while a deleted note is made again, and the error does not say that nothing was done, the note may exist already, so `undo` SHALL answer `undone: false`, name the error in the reason, and remove the operation. An older `delete_note` of the same note in the undo history, also one that names the note in another letter case, SHALL then not make the note again: `undo` of it SHALL answer `undone: false` with the reason that the note may have been made again in the folder from which the later delete took it, which can be another folder than the one of this step, SHALL carry the title and the body that this step captured, and SHALL change nothing in Notes. Only error -1728 before the note was made says that it does not exist; the older steps then stay as they are. After `undo` moved a note back to its folder, it SHALL ask Notes nothing more about the note, because an error to such a question tells nothing about the move. When the operation is removed because the note no longer exists, or may have been made again, the answer SHALL carry a captured body in `captured_title` and `captured_body_html`. An operation SHALL become available to `redo` only after its undo worked.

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
- **WHEN** `undo` is called twice, and the first time the request for the new note ends in error -1743 or -600
- **THEN** the first answer is that error, the second is `undone: true`, and there is one note

##### Example: moved note is not found under its old id

- **GIVEN** a `move_note` or a `delete_note` of note PK 3, and a Notes that moves a note but answers a question for its id with error -1728
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true` without `restored_as`, and the only note is in `Inbox` with its title and body
