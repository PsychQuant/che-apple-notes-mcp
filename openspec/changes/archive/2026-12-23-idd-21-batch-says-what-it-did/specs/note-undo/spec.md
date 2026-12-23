## ADDED Requirements

### Requirement: Batch tools SHALL say what was done when they stop

`create_notes_batch`, `move_notes_batch` and `delete_notes_batch` SHALL do their items one at a time in the order given, and SHALL stop at the first item that fails. The answer SHALL then be an error whose text has the reason and a JSON object that says what was done. For `move_notes_batch` the object SHALL have the ids in `moved`, `failed` and `not_tried`; for `delete_notes_batch` the ids in `deleted`, `already_in_recently_deleted`, `failed` and `not_tried`; for `create_notes_batch` the ids of the new notes in `ids`, their number in `count`, and in `failed_index` the place in `notes` of the entry that failed, counted from 0. When Notes did not answer a write in time, the text SHALL say that the failed item may have been done all the same. `create_notes_batch` SHALL record each note in the undo history as soon as it is made, so that a later failure does not leave it out.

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

#### Scenario: Notes does not answer in time

- **WHEN** a batch stops with AppleScript error -1712
- **THEN** the text says that the item may have been done all the same only when Notes was asked to do it

##### Example: write or look does not answer in time

- **GIVEN** the test store
- **WHEN** the tool of each row is called for one item and Notes answers the step of that row with error -1712
- **THEN** the call fails, and the text does or does not say that the item may have been done

| Tool | Step | May have been done |
| ---- | ---- | ------------------ |
| `create_notes_batch` | make the note | said |
| `move_notes_batch` | move the note | said |
| `delete_notes_batch` | delete the note | said |
| `delete_notes_batch` | read the folder of the note | not said |

---

### Requirement: delete_notes_batch SHALL NOT remove a note permanently

Notes removes a note for good when it is deleted while it is in Recently Deleted. Before `delete_notes_batch` deletes a note, it SHALL therefore ask Notes in which folder the note is, and SHALL delete it only when Notes tells a folder other than Recently Deleted. A note that is already in Recently Deleted SHALL be left there; it is not an error, it SHALL NOT count in `deleted_count`, and the answer SHALL name it in `already_in_recently_deleted`. When Notes does not tell the folder, the batch SHALL stop at that note as it does at any item that fails. Repeating a call that stopped is therefore safe.

#### Scenario: Batch has a note that is in Recently Deleted

- **WHEN** `delete_notes_batch` comes to a note that is already in Recently Deleted
- **THEN** the note stays there and the batch goes on

##### Example: same call again

- **GIVEN** note PK 3 of the test store
- **WHEN** `delete_notes_batch` is called twice with PK 3 and the id of no note
- **THEN** both calls fail, the second has PK 3 in `already_in_recently_deleted` and an empty `deleted`, Notes receives one delete in all, and PK 3 is in Recently Deleted

##### Example: one of two is already there

- **GIVEN** note PK 3 of the test store in Recently Deleted and a note `B` made by `create_note`
- **WHEN** `delete_notes_batch` is called with PK 3 and `B`
- **THEN** the call works, `deleted_count` is 1, `already_in_recently_deleted` has PK 3, and both notes are in Recently Deleted

#### Scenario: Folder is not told to the batch

- **WHEN** Notes does not tell the folder of a note that `delete_notes_batch` comes to
- **THEN** the batch stops and does not delete that note

##### Example: batch without a folder

- **GIVEN** note PK 3 of the test store and a Notes that does not tell the folder of a note
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** the call fails with PK 3 in `failed`, Notes receives no delete, and PK 3 is still in `Inbox`
