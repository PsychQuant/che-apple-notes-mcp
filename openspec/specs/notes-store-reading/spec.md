# notes-store-reading Specification

## Purpose

Defines how the read tools deal with a `NoteStore.sqlite` whose tables differ from one macOS version to another. It exists so that a column that Apple removes does not stop a tool that can do without it.

### Folder store of the examples

Account `Home` with the folder `Inbox` (PK 2) and, inside it, the folder `Archive` (PK 4), which is shared. The note `Groceries` is in `Inbox`. The table `ZICCLOUDSYNCINGOBJECT` has no column `ZISHIDDENNOTECONTAINER`, unless the example says so.

## Requirements

### Requirement: Folders SHALL be listed with or without the column for hidden folders

The store marks a hidden folder in the column `ZISHIDDENNOTECONTAINER` of `ZICCLOUDSYNCINGOBJECT`. The store of macOS 27.4 does not have that column. `list_folders`, and `list_notes` with `folder`, SHALL work on a store without it as they do on a store with it. On a store with the column, `is_hidden` SHALL be what the column says. On a store without it, `is_hidden` SHALL be `false` for every folder, because no folder is marked there.

#### Scenario: Store does not have the column

- **WHEN** a tool that lists folders, or looks one up by its name, reads a store without the column
- **THEN** it answers with the folders or the notes, not with an SQL error

##### Example: folders without the column

- **GIVEN** the folder store
- **WHEN** `list_folders` is called
- **THEN** the answer has `Inbox` and `Archive`, `parent_pk` of `Archive` is 2, `account_name` is `Home`, and `is_hidden` is `false` for both

##### Example: shared filter without the column

- **GIVEN** the folder store
- **WHEN** `list_folders` is called with `shared` true, and then with `shared` false
- **THEN** the first answer has only `Archive`, and the second only `Inbox`

##### Example: notes of a named folder without the column

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with `folder` `Inbox`, and then with `folder` `Archive`
- **THEN** the first answer has only `Groceries`, and the second is empty

#### Scenario: Store has the column

- **WHEN** `list_folders` reads a store with the column
- **THEN** `is_hidden` tells which folders the store marks as hidden

##### Example: hidden folder with the column

- **GIVEN** the folder store with the column, in which `Archive` is marked as hidden
- **WHEN** `list_folders` is called
- **THEN** `is_hidden` is `true` for `Archive` and `false` for `Inbox`

---
### Requirement: A folder name that matches no folder SHALL be refused

`list_notes` with `folder` looks the folder up by its name, among the folders of `account` if that is given. When there is no such folder, the answer SHALL be an error with the name of the folder, and the name of the account if one was given. It SHALL NOT be a list of notes: notes of other folders would look like the notes of that folder, and an empty list would look like a folder without notes.

#### Scenario: No folder has the name

- **WHEN** `list_notes` is called with a `folder` that no folder, or no folder of the given account, has as its name
- **THEN** it answers with an error that names the folder, and no notes

##### Example: folder name that matches no folder

- **GIVEN** the folder store, with and without the column `ZISHIDDENNOTECONTAINER`
- **WHEN** `list_notes` is called with `folder` `Inbx`
- **THEN** the answer is the error `There is no folder named "Inbx".`

##### Example: folder name in another account

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with `folder` `Inbox` and `account` `Work`
- **THEN** the answer is the error `There is no folder named "Inbox" in the account "Work".`

---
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
