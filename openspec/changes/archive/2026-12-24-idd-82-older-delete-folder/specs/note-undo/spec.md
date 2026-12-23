## MODIFIED Requirements

### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error, and for one that comes after `undo` of an `update_note` wrote the old body, the tool SHALL return the error and keep the operation, so that `undo` can be called again. One case is different: when Notes answers with an error while a deleted note is made again, the note may exist already, so `undo` SHALL answer `undone: false`, name the error in the reason, and remove the operation. An older `delete_note` of the same note in the undo history, also one that names the note in another letter case, SHALL then not make the note again: `undo` of it SHALL answer `undone: false` with the reason that the note may have been made again in the folder from which the later delete took it, which can be another folder than the one of this step, SHALL carry the title and the body that this step captured, and SHALL change nothing in Notes. Only error -1728 before the note was made says that it does not exist; the older steps then stay as they are. After `undo` moved a note back to its folder, it SHALL ask Notes nothing more about the note, because an error to such a question tells nothing about the move. When the operation is removed because the note no longer exists, or may have been made again, the answer SHALL carry a captured body in `captured_title` and `captured_body_html`. An operation SHALL become available to `redo` only after its undo worked.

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

##### Example: moved note is not found under its old id

- **GIVEN** a `move_note` or a `delete_note` of note PK 3, and a Notes that moves a note but answers a question for its id with error -1728
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true` without `restored_as`, and the only note is in `Inbox` with its title and body
