## ADDED Requirements

### Requirement: Folders that are marked for deletion SHALL NOT count as folders

The store keeps the row of a deleted folder and marks it with 1 in the column `ZMARKEDFORDELETION`. Notes does not show such a folder. `list_folders`, with and without `shared`, SHALL NOT have it in the answer, and `list_notes` SHALL NOT look at it when it looks up the name in `folder`. A folder with 0 or no value in the column is not marked. The folder Recently Deleted is not marked: Notes shows it, and it counts.

#### Scenario: Store has a deleted folder

- **WHEN** a tool that lists folders, or looks one up by its name, reads a store in which a folder is marked for deletion
- **THEN** it answers as if that folder were not in the store

##### Example: deleted folders are not listed

- **GIVEN** the folder store, with and without the column `ZISHIDDENNOTECONTAINER`, with two more folders that are marked for deletion: one with the name `Inbox`, and `Old`, which is shared
- **WHEN** `list_folders` is called without `shared`, with `shared` true, and with `shared` false
- **THEN** the answers have `Inbox` (PK 2) and `Archive`, only `Archive`, and only `Inbox` (PK 2)

##### Example: deleted folder with the name of an existing one

- **GIVEN** the same store, in which the deleted `Inbox` comes before the existing one in the order of the folders
- **WHEN** `list_notes` is called with `folder` `Inbox`
- **THEN** the answer has only `Groceries`

##### Example: name of a deleted folder

- **GIVEN** the same store
- **WHEN** `list_notes` is called with `folder` `Old`
- **THEN** the answer is the error `There is no folder named "Old".`
