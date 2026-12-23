## MODIFIED Requirements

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

- **GIVEN** the same note, in Recently Deleted or with a folder that Notes does not tell, and a Notes that answers as in the first example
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
- **WHEN** each of its first four calls is made, and then, when Notes answers in time again, `undo` twice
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
