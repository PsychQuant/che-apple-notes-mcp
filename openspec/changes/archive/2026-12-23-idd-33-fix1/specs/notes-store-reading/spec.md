## MODIFIED Requirements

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
