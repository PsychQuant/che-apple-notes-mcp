## MODIFIED Requirements

### Requirement: The look at the folder and the delete SHALL be one script

`undo` of a `create_note`, `redo` of a `delete_note` and `delete_notes_batch` delete a note only when it is not in Recently Deleted. So does `delete_note` when Notes told, in the read before the delete, that the note is in another folder. The script that deletes the note SHALL itself ask Notes for the folder, and SHALL ask for the delete only when the folder is another one. A note that goes to Recently Deleted after an earlier read, by hand or by sync, is therefore left there. Notes still gets the question and the delete one after the other, so a short time between the two stays.

A folder counts as Recently Deleted when it has exactly that name, compared code point by code point, and is directly in an account. When Notes does not tell the name of the folder, or tells the name `Recently Deleted` but not what that folder is in, the folder is not known, and the note SHALL NOT be deleted. A failure before the delete SHALL NOT count as a change that may have been made; a failure of the delete itself is subject to the requirement on a write whose outcome is not known. When `redo` finds the note in Recently Deleted only in this script, or its folder is not known there, it SHALL answer `redone: false` as when it had found that before.

When `delete_note` finds the note in Recently Deleted only in this script, it SHALL answer `deleted: false` with a `reason` and with `undo_available: false`. When its folder is not known there, or the look fails, the call SHALL be an error that does not say that the note may have been deleted. The same SHALL hold, and Notes SHALL get no script that deletes, when the read before it failed, when Notes did not tell in it where the note is, and when Notes told in it the name of another folder without its id, which `undo` needs. In all these cases the answer or the error SHALL say that nothing was deleted and that another `delete_note` can delete the note permanently. The error SHALL also say that the caller can look in Notes where the note is, and then try again later or delete it there, and it SHALL keep the number that Notes gave. Two errors have none of these texts: that there is no such note (error -1728), and that the script does not compile, which says that nothing was done. In all these cases the undo history SHALL stay as it is. When Notes told in the read that the note is in Recently Deleted, `delete_note` SHALL delete it permanently.

#### Scenario: Note goes to Recently Deleted meanwhile

- **WHEN** a note goes to Recently Deleted after Notes has answered a read of it, and one of the four deletes it
- **THEN** the note is still in Recently Deleted

##### Example: undo of a create

- **GIVEN** a note made by `create_note`, and a Notes in which that note goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `undo` is called
- **THEN** the answer is `undone: true`, and the note is in Recently Deleted

##### Example: redo of a delete

- **GIVEN** note PK 3 of the test store, deleted by `delete_note` and brought back by `undo`, and a Notes in which it goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `redo` is called
- **THEN** the answer is `redone: false` with a reason that names Recently Deleted, Notes receives no delete, the note is in Recently Deleted, and the undo depth and the redo depth are 0

##### Example: delete_notes_batch

- **GIVEN** note PK 3 of the test store, and a Notes in which it goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** PK 3 is in Recently Deleted

##### Example: delete_note

- **GIVEN** a `create_note`, note PK 3 of the test store, and a Notes in which PK 3 goes to Recently Deleted as soon as a read of it is answered
- **WHEN** `delete_note` is called with PK 3
- **THEN** the answer has `deleted: false` with a `reason` that names Recently Deleted and says that another `delete_note` would delete the note permanently, and `undo_available: false` with a reason; Notes receives no delete, PK 3 is in Recently Deleted, and the undo depth is 1

#### Scenario: Script looks at the folder

- **WHEN** the script runs
- **THEN** it asks Notes to delete the note only when the note is in a folder other than Recently Deleted

##### Example: what the script does

- **GIVEN** a note `n1`, and a Notes that answers as each row says
- **WHEN** the script runs for `n1`
- **THEN** Notes is asked for the delete or not, and the outcome is the one of the row

| Notes answers | Asked to delete | Outcome |
| ------------- | --------------- | ------- |
| the folder `Inbox` in an account | yes | deleted |
| the folder `Recently Deleted` in an account | no | already in Recently Deleted |
| the folder `Recently Deleted` in another folder | yes | deleted |
| the folder `recently deleted` in an account | yes | deleted |
| a folder without a name | no | folder not known |
| the folder `Recently Deleted`, without what it is in | no | folder not known |
| the folder `Recently Deleted`, in `missing value` | no | folder not known |
| error -1728 or -1712 for the folder | no | folder not known |
| that there is no note `n1` | no | error -1728, nothing was done |
| error -1712 for whether there is a note `n1` | no | error -1712, nothing was done |
| error -1712 or -1728 for the delete | yes | that error |

#### Scenario: Look does not allow the delete

- **WHEN** Notes does not tell, in the read before the script or in the script, where the note is
- **THEN** Notes gets no delete, and the answer does not say that the note was or may have been deleted

##### Example: delete_note does not know where the note is

- **GIVEN** a `create_note`, note PK 3 of the test store in Recently Deleted, and a Notes that answers the read of `delete_note` as the row says
- **WHEN** `delete_note` is called with PK 3, with an undo history and with `--cli`
- **THEN** the call fails with the error of the row, Notes gets no delete, the note is still where it was, and the undo depth is 1

In the fifth row the note is in `Inbox`. In the first five rows the error also says that nothing was deleted, that the caller can look in Notes where the note is and then try again later or delete it there, and that another `delete_note` could delete the note permanently.

| Notes answers | Error |
| ------------- | ----- |
| error -1712 | -1712 |
| something other than a note | what it answered |
| the note without its folder | the folder is not known |
| the note in the folder `Recently Deleted`, without what the folder is in | the folder is not known |
| the note and the name of its folder, without the id of the folder | the folder is not known |
| that there is no such note | -1728 |
| that the script does not compile | nothing was done |

##### Example: failed look before the delete of delete_note

- **GIVEN** note PK 3 of the test store, and a Notes that answers the script as the row says, after it answered the read of `delete_note`
- **WHEN** `delete_note` is called with PK 3
- **THEN** the call fails with the error of the row, its text does not say that the note may have been deleted, Notes gets no delete, and the undo depth is 0

| Notes answers | Error |
| ------------- | ----- |
| a folder without a name | the folder is not known, nothing was deleted, and another `delete_note` could delete the note permanently |
| error -1712 for whether there is the note | -1712, nothing was deleted, and another `delete_note` could delete the note permanently |
| that there is no such note | -1728, without that warning |

##### Example: failed look before the delete of undo and redo

- **GIVEN** the tool of each row with one step to take: for `undo` the `create_note` of a note, for `redo` the `delete_note` of note PK 3 of the test store, undone; and a Notes that answers the script as the row says, after it answered the read that `redo` does first
- **WHEN** the tool is called
- **THEN** the answer is the one of the row, Notes gets no delete, the undo depth is the one of the row, and the redo depth is 0

| Tool | Notes answers | Answer | Undo depth |
| ---- | ------------- | ------ | ---------- |
| `undo` | error -1712 for whether there is the note | that error | 1 |
| `undo` | that there is no such note | `undone: false` with a reason | 0 |
| `redo` | a folder without a name | `redone: false` with a reason | 0 |
| `redo` | error -1712 for whether there is the note | that error | 0 |
| `redo` | that there is no such note | error -1728 | 0 |

##### Example: folder that is not told to a batch

- **GIVEN** note PK 3 of the test store, and a Notes that does not tell its folder
- **WHEN** `delete_notes_batch` is called with PK 3
- **THEN** the call fails because the folder is not known, its text does not say that the item may have been done, and Notes gets no delete
