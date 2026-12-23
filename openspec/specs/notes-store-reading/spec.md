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

`list_notes` with `folder` looks the folder up by its name, among the folders of `account` if that is given. When there is no such folder, the answer SHALL be an error with the name of the folder, and the name of the account if one was given. After it come the accounts that the store does not have, if there are any (requirement "An answer SHALL name the accounts that the store does not have"). It SHALL NOT be a list of notes: notes of other folders would look like the notes of that folder, and an empty list would look like a folder without notes. A `folder`, `folder_id` or `account` that is a list or an object is refused too (specification `mcp-arguments`), so the filter is not left out. When the server reads the store and `folder_id` is given, that id counts, and a `folder` that is text SHALL NOT be used to find the folder.

#### Scenario: No folder has the name

- **WHEN** `list_notes` is called without `folder_id` and with a `folder` that no folder, or no folder of the given account, has as its name
- **THEN** it answers with an error that names the folder, and no notes

##### Example: folder name that matches no folder

- **GIVEN** the folder store, with and without the column `ZISHIDDENNOTECONTAINER`
- **WHEN** `list_notes` is called with `folder` `Inbx`
- **THEN** the answer is the error `There is no folder named "Inbx".`

##### Example: folder name in another account

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with `folder` `Inbox` and `account` `Work`
- **THEN** the answer is the error `There is no folder named "Inbox" in the account "Work".`

#### Scenario: Filter is not text

- **WHEN** `list_notes` is called with a list or an object for `folder`, `folder_id` or `account`
- **THEN** it answers with an error that names the argument, and no notes

##### Example: filter that is not text

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with `["Inbx"]`, `[2024]` and `{"name": "Inbx"}` for `folder`, for `folder_id` and for `account`
- **THEN** each answer is the error that the argument is not text, such as `folder is not text. Nothing was done.`

#### Scenario: Folder is given by name and by id

- **WHEN** the server reads the store, and `list_notes` is called with `folder_id` and with text for `folder`
- **THEN** the answer has the notes of the folder with that id, whether or not a folder has that name

##### Example: folder and folder_id together

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with the `folder_id` and the `folder` of each row
- **THEN** the answer has the notes of the row

| `folder_id` of | `folder` | Notes |
| -------------- | -------- | ----- |
| `Inbox` | `Archive` | `Groceries` |
| `Inbox` | `Inbx` | `Groceries` |
| `Archive` | `Inbox` | none |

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

---
### Requirement: A read that fails SHALL be an error

A list of rows ends only when SQLite says that there are no more rows. When a read of the store fails, the tool SHALL answer with an error that has the code and the message of SQLite. It SHALL NOT answer with the rows it has so far, with an empty list, as if a note or folder were not in the store, or as if an item were not shared. This holds for every read of the store, also for the body of a note, for the lookup of a note whose id a tool was given, and for the reads when the store is opened: then the store does not open. When that lookup fails in a tool that changes notes, nothing SHALL be handed to Notes, also not the notes of a batch that were already looked up. `body_decode_error` is for a body that was read and cannot be decoded, and for a store that does not support the query for bodies.

#### Scenario: Store cannot be read

- **WHEN** SQLite reports an error while a read tool reads rows
- **THEN** the tool answers with the code and the message of that error, and with no rows

##### Example: locked store

- **GIVEN** the folder store, open in the server, and another connection that holds it with `BEGIN EXCLUSIVE`
- **WHEN** `list_folders`, `list_notes`, `list_notes` with `folder` `Inbox`, `list_notes` with `folder_id`, `list_notes_quick`, `search_notes`, `get_note` or `get_share_metadata` is called
- **THEN** the answer is the error `SQL step failed (code 5): database is locked`, and when the other connection lets go of the store, the same call has the answer that it had before

##### Example: damaged bodies

- **GIVEN** the folder store, in which the table of the bodies is damaged
- **WHEN** `get_note` is called for `Groceries`, and `list_notes` with `include_body` true
- **THEN** both answers are the error `SQL step failed (code 11): database disk image is malformed`

##### Example: locked store and the id of a note to change

- **GIVEN** the folder store, whose store UUID is `STORE-1` and whose account `Home` has the identifier `ACCT-1`, open in the server, and another connection that holds it with `BEGIN EXCLUSIVE`
- **WHEN** `update_note`, `move_note` or `delete_note` is called with the id `x-coredata://ACCT-1/ICNote/p3` of `Groceries`, or `move_notes_batch` or `delete_notes_batch` with `x-coredata://STORE-1/ICNote/p3` and that id
- **THEN** the answer is the error `SQL step failed (code 5): database is locked` and nothing was handed to Notes; when the other connection lets go of the store, the same call changes the note once

---
### Requirement: A changed schema SHALL count from the next call on

When another connection adds or removes the column `ZISHIDDENNOTECONTAINER` while the server has the store open, the next call of `list_folders` SHALL answer as it does on a store that was opened after the change.

#### Scenario: Column changes while the store is open

- **WHEN** the column for hidden folders is added or removed, and `list_folders` is called
- **THEN** the first answer after the change is already right

##### Example: column removed or added

- **GIVEN** the folder store, open in the server, once with the column and `Archive` marked as hidden, and once without the column
- **WHEN** the column is removed from the first store, and added to the second with `Archive` marked as hidden, and then `list_folders` is called
- **THEN** both answers have `Inbox` and `Archive`; `is_hidden` of `Archive` is `false` in the first and `true` in the second

---
### Requirement: An empty list from Notes SHALL be an empty answer

Without the permission to read the store, the server gets the lists of `list_notes` and `list_folders` from Notes. When Notes answers with an empty list, the answer of the tool SHALL be an empty list, and the server SHALL go on.

#### Scenario: Notes has nothing to list

- **WHEN** the server has no permission to read the store, and Notes answers `list_notes` or `list_folders` with an empty list
- **THEN** the answer of the tool is an empty list, and the server takes the next call

##### Example: folder without notes

- **GIVEN** a server without a store, and Notes, which answers with an empty list
- **WHEN** `list_notes` is called with `folder` `Inbox`, and then `list_folders`
- **THEN** both answers are `[]`

---
### Requirement: Reads that overlap SHALL each have their own answer

A client can send a call before the one before it is answered. When calls that read the store overlap, the server SHALL answer each of them as if it were the only one. When one of them fails, its error SHALL have its own code and message, and the others SHALL have their answers. The server MAY make a call wait until another one has read the store.

#### Scenario: Calls read the store at the same time

- **WHEN** a tool that reads the store is called while another call reads it
- **THEN** each call has the answer or the error that it has alone, and the server goes on

##### Example: overlapping calls of get_note

- **GIVEN** the folder store, open in the server
- **WHEN** `get_note` is called twice for `Groceries`, the second time before the first is answered, 2,000 times over
- **THEN** every answer is the note `Groceries`, as in a single call

##### Example: read tools that overlap

- **GIVEN** the folder store, open in the server
- **WHEN** `list_folders`, `list_notes`, `list_notes_quick`, `search_notes`, `get_note` and `get_share_metadata` are called at the same time, many times over
- **THEN** every answer is the one that the same call has alone

##### Example: failed read next to one that succeeds

- **GIVEN** the folder store, in which the table of the bodies is damaged
- **WHEN** `get_note` is called for `Groceries` and overlaps with `list_notes`, 2,000 times over
- **THEN** every answer of `get_note` is the error `SQL step failed (code 11): database disk image is malformed`, and every answer of `list_notes` has the note

---
### Requirement: A date filter that cannot be read SHALL be refused

`created_after`, `created_before`, `modified_after` and `modified_before` of `list_notes` take a date with a time and a time zone, for example `2030-01-01T00:00:00Z`. This is the form in which the read tools give `created_at` and `modified_at`, also when the date comes from Notes. When one of them is given and the `ISO8601DateFormatter` of macOS does not read it in that form, the answer SHALL be an error with the name of the argument and with a date in the right form. It SHALL NOT be a list of notes: without the filter it would have the notes of every date. A date without a time is refused too, because it does not tell the time zone, or whether that day belongs to the range. So is one with a fraction of a second. A text that the formatter reads counts as the date that it reads. A value that is refused before, because it is not text or looks like data (specification `mcp-arguments`), has the error of that check. An argument that is null counts as not given.

#### Scenario: Date cannot be read

- **WHEN** `list_notes` is called with a date filter that is text and cannot be read as a date with a time and a time zone
- **THEN** it answers with an error that names the argument, and no notes

##### Example: dates that cannot be read

- **GIVEN** the folder store, whose note `Groceries` was made and changed on 2020-01-01, and a server without a store
- **WHEN** `list_notes` is called with each of the four arguments, being `2030-01-01`, `2030-01-01T00:00:00`, `2030-01-01T00:00:00.000Z`, `next-week`, an empty text and the number 2030
- **THEN** each answer is an error that begins with the name of the argument and `cannot be read as a date`, and has `2030-01-01T00:00:00Z`

#### Scenario: Date can be read

- **WHEN** the server reads the store, and `list_notes` is called with a date filter that is a date with a time and a time zone
- **THEN** the answer has the notes of that range only

##### Example: dates that can be read

- **GIVEN** the folder store, whose note `Groceries` was made and changed on 2020-01-01
- **WHEN** `list_notes` is called with each of the four arguments, being `2030-01-01T00:00:00Z` and `2010-01-01T00:00:00+08:00`
- **THEN** `created_after` and `modified_after` find the note only for 2010, and `created_before` and `modified_before` only for 2030

---
### Requirement: A date filter SHALL take the whole second that it names

The read tools give `created_at` and `modified_at` without the fraction of a second that the store has. They SHALL leave the fraction out and SHALL NOT round it, so a time that they give is never later than the one in the store. `created_after` and `modified_after` of `list_notes` begin with the second that is given, and `created_before` and `modified_before` SHALL end after that second. So a note is in the range that begins or ends at the time that the tools give for it.

#### Scenario: Date is a time that the tools gave

- **WHEN** the server reads the store, and `list_notes` is called with a date filter that is the time that the tools give for a note, or another second
- **THEN** the note is in the range that begins or ends at its own time, and not in one that begins after it or ends before it

##### Example: note at the end and at the start of the range

- **GIVEN** the folder store, whose note `Groceries` was made and changed at 2020-01-01T00:00:00Z, or 0.001, 0.5, 0.999, 0.9996 or 0.999999 seconds later
- **WHEN** `list_notes` is called with each of the four arguments, being the `created_at` or `modified_at` that the tools give for the note, which is `2020-01-01T00:00:00Z`
- **THEN** each answer has the note

##### Example: the next second

- **GIVEN** the same store, with the note at 2020-01-01T00:00:00Z, and 0.5 and 0.9996 seconds later
- **WHEN** `list_notes` is called with `created_before` and `modified_before` `2019-12-31T23:59:59Z`, and with `created_after` and `modified_after` `2020-01-01T00:00:01Z`
- **THEN** no answer has the note

---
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

---
### Requirement: A folder name SHALL stand for every folder that has it

Two folders can have the same name, in two accounts or inside two other folders. `list_notes` with `folder` SHALL have the notes of every folder with that name, among the folders of `account` if that is given.

When the server reads the store, the other filters, the order and `limit` SHALL apply to the notes of all these folders together. Upper and lower case count in the name. A `folder_id` SHALL count instead of the name when both are given.

When the server has no store, Notes looks for the name, and it does not tell upper from lower case. The answer SHALL have the notes of every folder that Notes finds, up to `limit`, and a name that Notes does not find SHALL be the error of Notes. When the server has no store and the call has no `folder`, the answer SHALL have the notes of the folders named `Notes`, one of which each account can have.

#### Scenario: Several folders have the name

- **WHEN** `list_notes` is called with a `folder` that is the name of several folders
- **THEN** the answer has the notes of all of them, or of those of the account that is given

##### Example: same name in three places

- **GIVEN** the folder store with two more folders `Inbox`, one inside `Archive` with the note `Inner` and one in the account `Work` with the note `Office`, and a folder `inbox` with the note `Small`
- **WHEN** `list_notes` is called with the arguments of each row
- **THEN** the answer has the notes of the row

| Arguments | Notes |
| --------- | ----- |
| `folder` `Inbox` | `Groceries`, `Inner`, `Office` |
| `folder` `Inbox`, `account` `Home` | `Groceries`, `Inner` |
| `folder` `Inbox`, `account` `Work` | `Office` |
| `folder` `Inbox`, `limit` 2 | the two that were changed last, `Inner` and `Office` |
| `folder` `Inbox`, `folder_id` of the one in `Work` | `Office` |

##### Example: answer tells the account

- **GIVEN** the same store
- **WHEN** `list_notes` is called with `folder` `Inbox`
- **THEN** `Office` has the `account` `Work`, and `Inner` has `Home`

##### Example: script without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called with `folder` `Inbox`, in a second call with `folder` `Inbox` and `account` `Home`, and in a third one with `folder` `Inbox` and `limit` 2
- **THEN** the script of the first call reads the notes of every folder whose name is `Inbox`, that of the second one those of the account `Home`, and that of the third one stops after two notes; each asks Notes for the folder itself when there is none

##### Example: call without a folder and without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called without arguments, and with `folder` `Inbox`
- **THEN** Notes is asked for the folders named `Notes`, and for those named `Inbox`

---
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

---
### Requirement: delete_folder SHALL delete only a folder with nothing inside

`delete_folder` SHALL ask Notes how many notes and how many folders are inside the folder, and SHALL hand the folder to Notes for the delete only when both numbers are 0. What Notes does with the folders inside a deleted folder, and with their notes, is not known, so one folder inside is enough to refuse, also when it has no notes. The answer SHALL then be an error that says what is inside and that nothing was deleted. When Notes does not tell one of the numbers, the answer SHALL be an error too, and nothing SHALL be deleted. The two questions and the delete SHALL be one script. This is the same with and without the store.

#### Scenario: Folder has something inside

- **WHEN** `delete_folder` is called for a folder
- **THEN** it is deleted only when Notes says that it has no notes and no folders

##### Example: notes, folders or neither

- **GIVEN** the script of the tool, which runs on a stand-in for the folder and not in Notes
- **WHEN** the folder has nothing inside, one note, one folder, or two folders
- **THEN** only the first one is deleted; the second is the error `Folder is not empty: it has notes. Nothing was deleted.`, and the others are the error `Folder is not empty: it has a folder inside it. Nothing was deleted.`

##### Example: Notes does not tell

- **GIVEN** the same script
- **WHEN** the notes or the folders of the folder cannot be read, or are a missing value
- **THEN** each call is an error, and the folder is not deleted

---
### Requirement: An answer from Notes SHALL refuse what it cannot honour and name what it lacks

When the server has no store, `list_folders`, `list_notes` and `get_note` ask Notes. Notes can narrow `list_notes` by `folder`, `account` and `limit` only. Any of `folder_id`, `pinned`, `locked`, `created_after`, `created_before`, `modified_after`, `modified_before`, `shared` and `sort`, and `include_body` with the value true, SHALL be an error that names the argument and Full Disk Access, and Notes SHALL NOT be asked. `include_body` with the value false asks for nothing, and null counts as not given.

A folder or note that Notes gives, also one that `get_note` does not find in a store, SHALL have the fields of an answer from the store under the same names. The names of the fields that it does not have SHALL be in the list `missing_fields`, and `source` SHALL be `applescript`. The body is not one of them: it is not there when it was not asked for, or when the note is locked.

#### Scenario: Filter needs the store

- **WHEN** the server has no store, and `list_notes` is called with an argument that Notes cannot honour
- **THEN** the answer is an error that names the argument, and not a list that is wider than what was asked for

##### Example: each argument without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called with `folder` `Inbox` and one of the ten arguments, and in other calls with `include_body` false, with `pinned` and `sort` null, and with `account` and `limit`
- **THEN** each of the ten is an error that begins with `Feature 'list_notes ` and the name of the argument, and Notes is asked for the other three only

#### Scenario: Answer comes from Notes

- **WHEN** the answer of `list_folders`, `list_notes` or `get_note` comes from Notes
- **THEN** its fields have the names that they have in an answer from the store, and those that are missing are listed

##### Example: same names as from the store

- **GIVEN** a server without a store, and one with the test store
- **WHEN** `list_folders`, `list_notes` and `get_note` are called on both
- **THEN** the fields of the first answer and its `missing_fields` together are the fields of the second one, and no field is in both

| Tool | `missing_fields` |
| ---- | ---------------- |
| `list_folders` | `is_hidden`, `parent_pk`, `sort_order` |
| `list_notes` | `account`, `locked`, `pinned`, `snippet`, `uuid` |
| `get_note` | `pinned`, `snippet`, `uuid` |

##### Example: date that Notes does not tell

- **GIVEN** a server without a store, and a note whose creation date Notes gives as a missing value
- **WHEN** `list_notes` is called
- **THEN** the note has `modified_at` and no `created_at`, and `created_at` is in `missing_fields`

---
### Requirement: A list from Notes SHALL have every row that Notes gives

Notes gives the folders and the notes as rows with several fields. A name can have any character, so the fields SHALL arrive as a list and not as one text with a character between them. When a row does not have its fields, or its name or id is not text, the answer SHALL be an error that says so. The row SHALL NOT be left out, because a list without it looks as if Notes did not have it.

#### Scenario: Row of a list comes from Notes

- **WHEN** the server has no store, and `list_folders` or `list_notes` is called
- **THEN** the answer has every row, or it is an error

##### Example: name with a tab

- **GIVEN** a server without a store, and a stand-in for Notes that gives two notes, one with a tab in its title, and a folder with a tab in its name and in that of its account
- **WHEN** `list_notes` and `list_folders` are called
- **THEN** both notes and the folder are in the answers, with their tabs

##### Example: row that cannot be read

- **GIVEN** a stand-in for Notes that gives a row with too few fields, one that is no list, or one whose id is a missing value, next to a row that can be read or alone
- **WHEN** `list_notes` or `list_folders` is called
- **THEN** the answer is an error with `a row of the list cannot be read`

---
### Requirement: A date from Notes SHALL have the form of a date from the store

`created_at` and `modified_at` SHALL have one form, `2030-01-01T00:00:00Z`, in every answer, also in one of `list_notes` or `get_note` that comes from Notes. The language and the date format of the system SHALL NOT change it. So each of these dates can be a date filter of `list_notes`.

#### Scenario: Date comes from Notes

- **WHEN** `list_notes` or `get_note` gives a note that it has from Notes
- **THEN** its dates have the form that the date filters take

##### Example: form of the date

- **GIVEN** a server without a store, and a note that was made and changed on 2030-01-02 at 03:04:05 in the time zone of the Mac
- **WHEN** `list_notes` and `get_note` are called, and `list_notes` on a server with a store with one of their dates as `created_after`
- **THEN** the dates are the same moment in UTC, which is `2030-01-01T19:04:05Z` on a Mac at UTC+8, and the filter takes it

---
### Requirement: An answer SHALL name the accounts that the store does not have

Notes keeps some accounts, for example those of the kinds IMAP and Exchange, in an older store, `NotesV<number>.storedata` in its own container. Their folders and notes are not in the store that the server reads. When `list_folders`, `list_notes`, `list_notes_quick` or `search_notes` answers from the store, a second text after the list SHALL say so and name these accounts. The list SHALL have the form and the items that it has without them. With `--cli`, the text goes to the standard error, so the standard output has the list only. The error for an unknown `folder` of `list_notes` SHALL end with the same sentence.

The names come from the older store with the highest number, which is read only, and Notes is not asked, so no list waits for it. The account that is only on this Mac and accounts that are turned off are left out, because Notes does not list them. The older store can keep the row of an account that Notes moved. An account SHALL be left out when Notes marks it there as moved, or when it has an identifier that an account of the store has too, and for no other reason but the two above. The identifier is the one of the account in the system, the only one that the older store has. The names are not compared: the two stores can have different ones for one account, and two accounts can have the same one. So the text says that it is about other accounts than those of the store. The text SHALL NOT be there when there is no such account, when the call has a `folder_id`, or when its `account` is another one. Only an argument that the tool has counts: `search_notes` and `list_notes_quick` have neither `account` nor `folder_id`, and `list_folders` has no `folder_id`, so these change neither the list nor the text. When the older store cannot be read, the text SHALL say that and give the reason. An answer from Notes has the folders of these accounts and needs no such text.

#### Scenario: Accounts are outside the store

- **WHEN** Notes has accounts that the store does not have, and a tool answers from the store
- **THEN** the caller is told which accounts are missing

##### Example: answers that name them

- **GIVEN** the folder store, and an older store with the accounts `Office` and `me@example.com`
- **WHEN** `list_folders`, `list_notes`, `list_notes_quick` and `search_notes` are called without an account, and `list_folders` and `list_notes` with the `account` `Office` or `me@example.com`
- **THEN** each list has neither of the names, and the second text is `Notes keeps other accounts outside the store that this server reads, and this answer has no folders and no notes of them: Office, me@example.com.`

##### Example: answers that do not need them

- **GIVEN** the same stores, and a server without a store
- **WHEN** `list_folders` and `list_notes` are called with the `account` `Home`, `list_notes` with a `folder_id`, `get_note`, `undo_history`, and `list_folders` without the store
- **THEN** none of these answers has the second text

##### Example: arguments that the tool does not have

- **GIVEN** the same stores
- **WHEN** `search_notes` and `list_notes_quick` are called with the `account` `Home` or with a `folder_id`, and `list_folders` with a `folder_id`
- **THEN** each answer has the second text of the first example

##### Example: folder that is not in the store

- **GIVEN** the same stores
- **WHEN** `list_notes` is called with `folder` `Inbx`, with `folder` `Notes` and `account` `Office`, and with `folder` `Inbx` and `account` `Home`
- **THEN** the first two errors end with that sentence, and the third is `There is no folder named "Inbx" in the account "Home".`

##### Example: older store that cannot be read

- **GIVEN** an older store that is locked
- **WHEN** `list_folders` is called
- **THEN** the list is there, and the second text says that it could not be checked and has `SQL step failed (code 5): database is locked`

##### Example: account that both stores have

- **GIVEN** the folder store with the account `Home`, whose identifier is `ACCT-1`, and an older store with the account `Home (mail)` with the identifier `acct-1`, and `Moved`, which is marked as moved; and the same with two more accounts, `Office` and another `Home`, which have other identifiers
- **WHEN** `list_folders` is called
- **THEN** the first list has no second text, and the second text of the other one names `Home` and `Office`

##### Example: which accounts are left out

- **GIVEN** an older store with one account `Home` that has no mark, or the mark 0 or 1 for a moved account, and no identifier, an empty one, `ACCT-1` or `ACCT-2`; and a store with no account, one without an identifier, `ACCT-1`, or both of these
- **WHEN** the names are read for each combination
- **THEN** `Home` is left out when the mark is 1, or when its identifier is `ACCT-1` and the store has that one, and in no other case

##### Example: accounts of the older store

- **GIVEN** a folder that does not exist, an empty one, and one with `NotesV7.storedata` and `NotesV10.storedata`, the second one with an IMAP account without a description, an Exchange account with one, the local account, an account that is turned off, one with a mail address only, and one without any name
- **WHEN** the names are read
- **THEN** the first two have none, the third has those of `NotesV10.storedata` without the local one and the one that is turned off, with the description, else the full name, else the mail address, else `(unnamed)`, and a file that is no database is an error
