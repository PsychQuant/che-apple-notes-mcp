## MODIFIED Requirements

### Requirement: Undo SHALL NOT pass over a write whose outcome is not known

Notes can answer a write with an error, or not in time, after it made the change, in full or in part. When the write of `create_note`, of an entry of `create_notes_batch`, of `update_note`, `delete_note` or `move_note`, or of a `redo` ends in an error, its outcome is therefore not known, unless Notes says before the first change that the note or the folder does not exist (error -1728). `update_note` writes the body and then the title, and `create_note` makes the note and then reads its id: when -1728 comes after the first of these steps, the outcome SHALL count as not known, and the error SHALL still name -1728. Every other error counts, also one with which macOS refuses the request, such as -1743, because the server does not tell these apart. The error of the call SHALL then say that the change may have been made. When the call would have changed the title or the body of a note, or deleted it, and the note could be read just before the write, the error SHALL carry what it contained at that moment: the title in `captured_title`, and the body in `captured_body_html` unless the note is locked. It SHALL do so also with `--cli`, for a delete that `undo` could not revert, and for a `redo`. The undo history SHALL get a step for the write, and the redo history SHALL be empty after it, as after a write that worked. `undo` of that step SHALL answer `undone: false` with the reason that the outcome is not known, SHALL carry the same title and body, SHALL change nothing in Notes, and SHALL remove the step, so that only another `undo` reaches the change before it. `undo` SHALL NOT try to revert the write, because writing the old body again would cost the note its attachments when the change was not made. A call that ends before it asks Notes for the write, and error -1728 before the first change, SHALL leave no step.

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

##### Example: stops between the body and the title

- **GIVEN** note PK 3 with title `Groceries` and body `<div>Groceries</div><div>milk</div>`, a note `Older` made by `create_note` after it, and a Notes that writes a body and then answers the write of the title with error -1712 or -1728
- **WHEN** `update_note` sets only the body `<div>bread</div>`, with an undo history and with `--cli`, and `undo` is called where there is a history
- **THEN** the note has the new body and the title `bread`; the error names the number, says that the change may have been made, and has the old title and body; `undo` answers `undone: false` with the same content and changes nothing

##### Example: new note without an id

- **GIVEN** a note `Older` made by `create_note`, and a Notes that makes a note and then answers the question for its id with error -1712 or -1728
- **WHEN** `create_note`, or `create_notes_batch` with one entry, and then `undo` are called
- **THEN** the error says that the note may have been made, and `undo` answers `undone: false` and changes nothing

##### Example: nothing to write to

- **GIVEN** the test store, a note `Older` made by `create_note`, and a Notes that answers every write with error -1728
- **WHEN** each call of the first example is made
- **THEN** no error says that the change may have been made, and the undo depth stays 1

### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error, and for one that comes after an undo wrote the old body, the tool SHALL return the error and keep the operation, so that `undo` can be called again. One case is different: when Notes does not answer in time while a deleted note is made again, the note may exist already, so `undo` SHALL answer `undone: false` and remove the operation. When the operation is removed because the note no longer exists, or may have been made again, the answer SHALL carry a captured body in `captured_title` and `captured_body_html`. An operation SHALL become available to `redo` only after its undo worked.

#### Scenario: Undo meets an error

- **WHEN** Notes answers an undo with an error
- **THEN** the caller learns that nothing was restored

##### Example: undo stops between the body and the title

- **GIVEN** note PK 3 with title `Shopping list` and body `<div>Groceries</div><div>milk</div>`, whose body `update_note` replaced, and a Notes that writes a body and then answers the write of the title with error -1728
- **WHEN** `undo` is called, and again after Notes recovered
- **THEN** the first call returns an error, and after the second the note has the old title and the old body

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
