## ADDED Requirements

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
