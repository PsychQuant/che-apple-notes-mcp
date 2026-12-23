## MODIFIED Requirements

### Requirement: Folder tools SHALL accept the id that list_folders gives

The `id` that `list_folders` gives from the store is the identifier that the store has for the folder. Notes does not know it. `update_folder`, `delete_folder` and `prepare_share_folder` SHALL accept this id, and SHALL hand the store-form id `x-coredata://<store UUID>/ICFolder/p<PK>` of the folder to Notes. When no folder that `list_folders` lists has the id, the answer SHALL be an error with `folder not found`. When more than one has it, the answer SHALL be an error with the store-form id and the account of each of them. In both cases Notes SHALL NOT get anything. An `x-coredata` id SHALL be handed over as it is, because `create_folder` gives this form, and accounts outside iCloud have other stores and entity names. Without the permission to read the store, any other id SHALL be refused with the Full Disk Access message. The answer of a tool has the id that was given. When the store does not tell its own UUID, there is no store-form id: the id of one folder SHALL be handed over as it is, and the error for several folders SHALL have their accounts only.

#### Scenario: Folder is named by an id

- **WHEN** a folder tool is called with an id that `list_folders` or `create_folder` gave
- **THEN** Notes gets the id of that folder in its own form

##### Example: id from the list

- **GIVEN** the folder store, and a stand-in for Notes that knows only store-form ids
- **WHEN** `update_folder`, `delete_folder` and `prepare_share_folder` are each called with the `id` that `list_folders` gives for `Archive`
- **THEN** Notes gets `x-coredata://STORE-1/ICFolder/p4` each time, and the answer has the id from the list

##### Example: id in the form of Notes

- **GIVEN** a server with the folder store, and one without a store
- **WHEN** each folder tool is called with `x-coredata://STORE-1/ICFolder/p4` and with `x-coredata://OTHER/IMAPFolder/p7`
- **THEN** Notes gets the id as it was given

#### Scenario: Id does not tell the folder

- **WHEN** a folder tool is called with an id that is not in the form of Notes and does not tell one folder
- **THEN** the answer is an error, and Notes gets nothing

##### Example: id that no folder or two folders have

- **GIVEN** the folder store, with a second account `Work` whose folder has the same id as `Archive`
- **WHEN** each folder tool is called with `FOLDER-9`, with the note UUID `NOTE-3` and with the id of `Archive`
- **THEN** the first two are errors that begin with `folder not found`, and the third begins with `2 folders have the id` and has both store-form ids with their accounts

##### Example: two folders in a store without a UUID

- **GIVEN** the same store, which does not tell its own UUID
- **WHEN** each folder tool is called with the id of `Archive`
- **THEN** the answer is an error that begins with `2 folders have the id` and has the accounts `Home` and `Work`, and Notes gets nothing

##### Example: server without the store

- **GIVEN** a server without a store
- **WHEN** each folder tool is called with `FOLDER-4`
- **THEN** the answer is an error that names Full Disk Access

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
- **THEN** the error has `sqlite code 14: unable to open database file` for the first and `code 26): file is not a database` for the second, and `--setup` has the same reason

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
