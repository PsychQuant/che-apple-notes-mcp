## MODIFIED Requirements

### Requirement: A store that cannot be opened SHALL be tried again

The server SHALL open the store when a call first needs it, and keep it open. When that fails, the next call that needs the store SHALL try again. Only a missing permission to read the file, which is what the server has without Full Disk Access, leads to the lists from Notes and to the Full Disk Access message. Where this specification says that a server has no store, it is this permission that is missing. Any other failure, for example a store that is locked, damaged or not there, SHALL be an error with the code and the message of SQLite, and SHALL NOT mention Full Disk Access. When a tool has to look an id up before a change, as for the id of a note, Notes SHALL NOT get anything then. A change that needs no lookup SHALL NOT need the store. `--setup` SHALL tell a missing permission from another failure and give the reason of the latter.

#### Scenario: Store cannot be opened

- **WHEN** the store cannot be opened at the first call that needs it
- **THEN** only a missing permission leads to Notes or to the Full Disk Access message, any other failure is an error with its reason, and a later call opens the store when that is possible

##### Example: store that is locked at the first call

- **GIVEN** a server with the folder store that no call has used, and another connection that holds the store with `BEGIN EXCLUSIVE`
- **WHEN** `list_folders`, `list_notes`, `list_notes` with `folder` `Inbox`, `list_notes` with `folder_id`, `list_notes_quick`, `search_notes`, `get_note` or `get_share_metadata` is called, and again after the other connection has let go
- **THEN** the first answer is the error `SQL step failed (code 5): database is locked`, and the second is the answer from the store

##### Example: id of a note or folder to change

- **GIVEN** the same server and the same lock
- **WHEN** `update_note`, `move_note`, `delete_note`, `move_notes_batch`, `delete_notes_batch` or `delete_folder` is called, and again after the other connection has let go
- **THEN** the first answer is the same error and Notes got nothing, and the second call makes the change once

##### Example: permission that is missing

- **GIVEN** a server with the folder store, whose file this program may not read
- **WHEN** `list_folders` and `search_notes` are called, and `search_notes` again after the file can be read
- **THEN** the list comes from Notes, the first search is the error that names Full Disk Access, and the second one answers from the store

##### Example: file that is missing or no database

- **GIVEN** a server whose store file does not exist, and one whose file is not a database
- **WHEN** `list_folders` and `search_notes` are called
- **THEN** the error has `sqlite code 14: unable to open database file` for the first and is `SQL step failed (code 26): file is not a database` for the second, and `--setup` has the same reason

##### Example: what a code of SQLite means

- **GIVEN** a store file that this program can read, the same file with a mode that forbids it, and a path without a file
- **WHEN** SQLite gives the code of a row for it
- **THEN** the permission counts as missing or not

| Code | File | Permission is missing |
| ---- | ---- | --------------------- |
| `SQLITE_AUTH`, `SQLITE_PERM` | any | yes |
| `SQLITE_CANTOPEN` | with a mode that forbids it | yes |
| `SQLITE_CANTOPEN` | one that can be read, or none | no |
| `SQLITE_BUSY`, `SQLITE_CORRUPT`, `SQLITE_NOTADB` | any | no |

##### Example: write that needs no lookup

- **GIVEN** the server and the lock of the first example
- **WHEN** `create_note` is called, and `update_folder` with an `x-coredata` id
- **THEN** Notes makes the note and renames the folder
