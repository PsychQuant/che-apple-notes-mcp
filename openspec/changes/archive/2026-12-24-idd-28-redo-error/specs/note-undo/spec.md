## MODIFIED Requirements

### Requirement: Undo SHALL restore what the write changed

After `delete_note`, `undo` SHALL move the note from Recently Deleted back to the folder it was in, keeping its id. When the note no longer exists, `undo` SHALL create a note from the captured body in the same folder, and the answer SHALL carry the new id. Every step of the undo history and of the redo history that is about the note, the undone delete included, SHALL then be about the new note, also when the step names the old id in another letter case, and also when it only says why it cannot be undone. Nothing else in the words of a step SHALL change, also when the name of a folder has the old id in it. After `update_note`, `undo` SHALL restore the title and the body that the call changed, and SHALL NOT write a part that the call did not change. The title counts as a part of a body that was replaced, because Notes takes the title from a new body: `undo` of an update that gave a body SHALL restore the title too, also when the call gave no title, and also over a title that was given to the note after the update. `update_note` SHALL change only the parts that the call gives as text; null in an MCP call counts as not given. A call that gives neither a title nor a body SHALL be rejected, with nothing written and nothing recorded. After `create_note`, `undo` SHALL move the created note to Recently Deleted, and SHALL NOT delete a note that is already there. `create_notes_batch` SHALL count as one create for each note, so that `undo` reverts one of its notes at a time. When Notes does not tell the folder of the created note, `undo` SHALL delete nothing, return an error and keep the operation; older operations wait behind it until Notes tells the folder. A `redo` SHALL put its operation back in the undo history only when it worked. `redo` of an `update_note`, a `delete_note` or a `move_note` is a write of its own: the operation SHALL then hold what the note was like just before the `redo`, so that `undo` restores a change that was made in between, and the later steps of the redo history SHALL stay. `redo` SHALL therefore read the note first and SHALL do the write only when it got what `undo` needs. When the read ends in an error, `redo` SHALL return that error. When Notes does not tell the folder of a note to delete or to move, or the body of a locked note whose body the `redo` would replace, `redo` SHALL answer `redone: false` with the reason in `reason`. In both cases nothing SHALL be changed in Notes, and no step SHALL be added to the undo history. When its write ended in an error, the requirement on a write whose outcome is not known SHALL say whether the undo history gets a step. When a `redo` ends in an error or is refused, the redo history SHALL be emptied, because its later steps build on the one that did not happen. After `move_note`, `undo` SHALL move the note to the folder it came from, identified by folder id.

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

#### Scenario: Note is made again under a new id

- **WHEN** `undo` of a delete had to make the note again and `undo` or `redo` is called after it
- **THEN** the call is about the new note

##### Example: delete is redone

- **GIVEN** note PK 3 was deleted by `delete_note`, removed from Recently Deleted, and made again by `undo` as note `N`
- **WHEN** `redo` and then `undo` are called
- **THEN** `redo` answers `redone: true` and `deleted note N`, `N` is in Recently Deleted after it, and `undo` moves `N` back with no `restored_as` in its answer

##### Example: older change is undone

- **GIVEN** an `update_note` with a title or with a body, or a `move_note`, of note PK 3, and then twice: `delete_note`, removal from Recently Deleted, and an `undo` that made the note again
- **WHEN** `undo` is called
- **THEN** it answers `undone: true`, and the only note has the title, the body and the folder from before the first change

##### Example: created note is made again

- **GIVEN** a note made by `create_note`, deleted by `delete_note`, removed from Recently Deleted, and made again by `undo`
- **WHEN** `undo` is called
- **THEN** it answers `undone: true`, and the new note is in Recently Deleted

##### Example: later change is redone

- **GIVEN** a `delete_note` and an `update_note` with the title `New` of the same note, both undone, where the note was removed from Recently Deleted before the second `undo`
- **WHEN** `redo` is called twice
- **THEN** both answer `redone: true`, and the new note is in Recently Deleted with the title `New`

##### Example: redo fails

- **GIVEN** an `update_note` with a title, then a `delete_note` whose `undo` made the note again, and a Notes that answers the write of the `redo` with error -1712 and does nothing
- **WHEN** `undo` is called twice after Notes recovered
- **THEN** the first one answers `undone: false` and names the new id, the second one restores the title, and there is one note

##### Example: step without an undo

- **GIVEN** an `update_note` before which the note could not be read, an `update_note` that ended in error -1712, and then a `delete_note` whose `undo` made the note again
- **WHEN** `undo` is called twice
- **THEN** both answer `undone: false`, and their `operation` names the new id

##### Example: id in another letter case

- **GIVEN** a step about `x-coredata://store-1/icnote/p3` and one about `x-coredata://STORE-1/ICNote/p30`
- **WHEN** `x-coredata://STORE-1/ICNote/p3` is made again
- **THEN** the first step is about the new note and the second one is unchanged

##### Example: id in the name of a folder

- **GIVEN** three steps about the note `p3`, each a move to the folder `about p3 only` or `p3`: one that can be undone, one that cannot, and one whose outcome is not known
- **WHEN** `p3` is made again as `new`
- **THEN** each step says `moved note new to` and the name of the folder as it was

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

#### Scenario: Redo is undone

- **WHEN** `redo` did an operation again and `undo` is called
- **THEN** the note is as it was just before the `redo`

##### Example: note was changed before the redo

- **GIVEN** note PK 3; one of `update_note` with a title, with a body, or with both, `delete_note`, or `move_note` to `Archive`, and its `undo`; then the title `Edited`, the body `<div>edited</div>` and the folder `Work` given to the note in Notes
- **WHEN** `redo` and then `undo` are called
- **THEN** `redo` answers `redone: true`, `undo` answers `undone: true`, and the note has the title `Edited`, the body `<div>edited</div>` and the folder `Work`

##### Example: note is gone after the redo of a delete

- **GIVEN** a `delete_note` that was undone, the same change in Notes, a `redo`, and then a note that was removed from Recently Deleted
- **WHEN** `undo` is called
- **THEN** the note that it makes has the title `Edited` and the body `<div>edited</div>` and is in `Work`

##### Example: two changes are done again

- **GIVEN** two `update_note` calls that set the titles `One` and `Two`, both undone
- **WHEN** `redo`, `redo`, `undo` and `undo` are called
- **THEN** the titles are `One`, `Two`, `One` and `Groceries`

#### Scenario: Redo would lose what the note is like

- **WHEN** Notes does not tell what `undo` of a `redo` would need
- **THEN** `redo` changes nothing and says so

##### Example: state before a redo is not known

- **GIVEN** one of the writes of the first example of the previous scenario, its `undo`, the same change in Notes, and then a Notes that answers reads with an error
- **WHEN** `redo` is called
- **THEN** the call returns the error, Notes receives no write, the note keeps the change, and the undo depth and the redo depth are 0

##### Example: note was locked, or its folder is not known

- **GIVEN** the same, but with a Notes that answers: for the two updates with a body the note is locked, and for `delete_note` and `move_note` Notes does not tell its folder
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason that says that nothing was changed, Notes receives no write, the note keeps the change, and the undo depth and the redo depth are 0

#### Scenario: Redo meets an error

- **WHEN** Notes answers the write of a `redo` with an error
- **THEN** the caller gets the error, the redo history is empty, and the next `undo` does not revert an older change, unless the error says that nothing was done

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
