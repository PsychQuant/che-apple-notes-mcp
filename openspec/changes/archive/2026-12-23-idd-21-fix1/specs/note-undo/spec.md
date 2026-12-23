## RENAMED Requirements

- FROM: ### Requirement: delete_notes_batch SHALL NOT remove a note permanently
  TO: ### Requirement: delete_notes_batch SHALL NOT delete a note that is in Recently Deleted

## MODIFIED Requirements

### Requirement: Batch tools SHALL say what was done when they stop

`create_notes_batch`, `move_notes_batch` and `delete_notes_batch` SHALL do their items one at a time in the order given, and SHALL stop at the first item that fails. The answer SHALL then be an error whose text has the reason and a JSON object that says what was done. For `move_notes_batch` the object SHALL have the ids in `moved`, `failed` and `not_tried`; for `delete_notes_batch` the ids in `deleted`, `already_in_recently_deleted`, `failed` and `not_tried`; for `create_notes_batch` the ids of the new notes in `ids`, their number in `count`, and in `failed_index` the place in `notes` of the entry that failed, counted from 0. When the item failed after Notes was asked to write it, the text SHALL say that the item may have been done all the same, unless Notes says that the note or the folder does not exist (error -1728). A tool that moves a note to a folder that is given by name SHALL NOT read the note again after the move, so that a failure of that read cannot make a moved note count as failed. An id or an entry that is not valid SHALL be refused before the first item, with an error that has no JSON object; nothing was done then. The ids in the object are those that were handed to Notes. `create_notes_batch` SHALL record each note in the undo history as soon as it is made, so that a later failure does not leave it out.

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
- **THEN** the text says that the item may have been done all the same only when Notes was asked to write it and did not say that the note or the folder does not exist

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
| `delete_notes_batch` | read the folder of the note | -1712 | not said |

#### Scenario: Moved note is not found under its old id

- **WHEN** Notes moves the notes of a batch and does not find them under their old ids afterwards
- **THEN** the batch counts them as moved

##### Example: moved notes cannot be found again

- **GIVEN** a Notes that answers error -1728 when a note is read after it was moved
- **WHEN** `move_notes_batch` is called with two notes
- **THEN** the call works and `moved_count` is 2

### Requirement: delete_notes_batch SHALL NOT delete a note that is in Recently Deleted

Notes removes a note for good when it is deleted while it is in Recently Deleted. Before `delete_notes_batch` deletes a note, it SHALL therefore ask Notes in which folder the note is, and SHALL delete it only when Notes tells a folder other than Recently Deleted. A note that is already in Recently Deleted SHALL be left there; it is not an error, it SHALL NOT count in `deleted_count`, and the answer SHALL name it in `already_in_recently_deleted`. When Notes does not tell the folder, the batch SHALL stop at that note as it does at any item that fails. Repeating a call that stopped therefore does not remove the notes that it moved to Recently Deleted. This requirement is only about notes that are in Recently Deleted. Apple's guide says that an account outside iCloud, and iCloud notes that were not upgraded, have no Recently Deleted; a delete is permanent there, by `delete_notes_batch` as by `delete_note`, and the tool does not look for that.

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
