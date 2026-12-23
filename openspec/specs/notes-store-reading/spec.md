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
