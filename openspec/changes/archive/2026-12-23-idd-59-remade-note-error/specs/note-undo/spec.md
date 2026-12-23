## MODIFIED Requirements

### Requirement: A failed undo SHALL NOT be reported or recorded as done

When Notes answers an undo with an error, the tool SHALL NOT answer `undone: true`. When the error says that the note or its folder does not exist, `undo` SHALL answer `undone: false` with the reason and remove the operation from the undo history. For any other error, and for one that comes after `undo` of an `update_note` wrote the old body, the tool SHALL return the error and keep the operation, so that `undo` can be called again. One case is different: when Notes answers with an error while a deleted note is made again, the note may exist already, so `undo` SHALL answer `undone: false`, name the error in the reason, and remove the operation. Only error -1728 before the note was made says that it does not exist. After `undo` moved a note back to its folder, it SHALL ask Notes nothing more about the note, because an error to such a question tells nothing about the move. When the operation is removed because the note no longer exists, or may have been made again, the answer SHALL carry a captured body in `captured_title` and `captured_body_html`. An operation SHALL become available to `redo` only after its undo worked.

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

##### Example: new note stops the undo

- **GIVEN** a deleted note with title `Groceries` or `Shopping list` and body `<div>Groceries</div><div>milk</div>` that was removed from Recently Deleted
- **WHEN** Notes makes the note again and then answers the write of the title, or the question for the id, with error -1712, -1728 or -609, and `undo` is called twice
- **THEN** the first answer is `undone: false` with the number of the error in the reason and the title and body of the note, the second says that the history is empty, and one note was made

##### Example: moved note is not found under its old id

- **GIVEN** a `move_note` or a `delete_note` of note PK 3, and a Notes that moves a note but answers a question for its id with error -1728
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true` without `restored_as`, and the only note is in `Inbox` with its title and body
