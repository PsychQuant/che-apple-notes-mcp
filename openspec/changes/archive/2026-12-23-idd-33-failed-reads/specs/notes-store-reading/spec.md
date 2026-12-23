## ADDED Requirements

### Requirement: A read that fails SHALL be an error

A list of rows ends only when SQLite says that there are no more rows. When a read of the store fails, the tool SHALL answer with an error that has the code and the message of SQLite. It SHALL NOT answer with the rows it has so far, with an empty list, as if a note or folder were not in the store, or as if an item were not shared. This holds for every read of the store, also for the body of a note, and for the reads when the store is opened: then the store does not open. `body_decode_error` is for a body that was read and cannot be decoded, and for a store that does not support the query for bodies.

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

### Requirement: A changed schema SHALL count from the next call on

When another connection adds or removes the column `ZISHIDDENNOTECONTAINER` while the server has the store open, the next call of `list_folders` SHALL answer as it does on a store that was opened after the change.

#### Scenario: Column changes while the store is open

- **WHEN** the column for hidden folders is added or removed, and `list_folders` is called
- **THEN** the first answer after the change is already right

##### Example: column removed or added

- **GIVEN** the folder store, open in the server, once with the column and `Archive` marked as hidden, and once without the column
- **WHEN** the column is removed from the first store, and added to the second with `Archive` marked as hidden, and then `list_folders` is called
- **THEN** both answers have `Inbox` and `Archive`; `is_hidden` of `Archive` is `false` in the first and `true` in the second
