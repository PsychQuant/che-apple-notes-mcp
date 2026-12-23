## ADDED Requirements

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
