## MODIFIED Requirements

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
