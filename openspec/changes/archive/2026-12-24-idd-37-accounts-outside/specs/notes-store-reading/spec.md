## ADDED Requirements

### Requirement: An answer SHALL name the accounts that the store does not have

Notes keeps some accounts, for example those of the kinds IMAP and Exchange, in an older store, `NotesV<number>.storedata` in its own container. Their folders and notes are not in the store that the server reads. When `list_folders`, `list_notes`, `list_notes_quick` or `search_notes` answers from the store, a second text after the list SHALL say so and name these accounts. The list SHALL have the form and the items that it has without them. With `--cli`, the text goes to the standard error, so the standard output has the list only. The error for an unknown `folder` of `list_notes` SHALL end with the same sentence.

The names come from the older store with the highest number, which is read only, and Notes is not asked, so no list waits for it. The account that is only on this Mac and accounts that are turned off are left out, because Notes does not list them. The text SHALL NOT be there when there is no such account, when the call has a `folder_id`, or when its `account` is another one. When the older store cannot be read, the text SHALL say that and give the reason. An answer from Notes has the folders of these accounts and needs no such text.

#### Scenario: Accounts are outside the store

- **WHEN** Notes has accounts that the store does not have, and a tool answers from the store
- **THEN** the caller is told which accounts are missing

##### Example: answers that name them

- **GIVEN** the folder store, and an older store with the accounts `Office` and `me@example.com`
- **WHEN** `list_folders`, `list_notes`, `list_notes_quick` and `search_notes` are called without an account, and `list_folders` and `list_notes` with the `account` `Office` or `me@example.com`
- **THEN** each list has neither of the names, and the second text is `This answer has no folders and no notes of these accounts, because Notes does not have them in the store that this server reads: Office, me@example.com.`

##### Example: answers that do not need them

- **GIVEN** the same stores, and a server without a store
- **WHEN** `list_folders` and `list_notes` are called with the `account` `Home`, `list_notes` with a `folder_id`, `get_note`, `undo_history`, and `list_folders` without the store
- **THEN** none of these answers has the second text

##### Example: folder that is not in the store

- **GIVEN** the same stores
- **WHEN** `list_notes` is called with `folder` `Inbx`, with `folder` `Notes` and `account` `Office`, and with `folder` `Inbx` and `account` `Home`
- **THEN** the first two errors end with that sentence, and the third is `There is no folder named "Inbx" in the account "Home".`

##### Example: older store that cannot be read

- **GIVEN** an older store that is locked
- **WHEN** `list_folders` is called
- **THEN** the list is there, and the second text says that it could not be checked and has `SQL step failed (code 5): database is locked`

##### Example: accounts of the older store

- **GIVEN** a folder that does not exist, an empty one, and one with `NotesV7.storedata` and `NotesV10.storedata`, the second one with an IMAP account without a description, an Exchange account with one, the local account, an account that is turned off, one with a mail address only, and one without any name
- **WHEN** the names are read
- **THEN** the first two have none, the third has those of `NotesV10.storedata` without the local one and the one that is turned off, with the description, else the full name, else the mail address, else `(unnamed)`, and a file that is no database is an error

## MODIFIED Requirements

### Requirement: A folder name that matches no folder SHALL be refused

`list_notes` with `folder` looks the folder up by its name, among the folders of `account` if that is given. When there is no such folder, the answer SHALL be an error with the name of the folder, and the name of the account if one was given. After it come the accounts that the store does not have, if there are any (requirement "An answer SHALL name the accounts that the store does not have"). It SHALL NOT be a list of notes: notes of other folders would look like the notes of that folder, and an empty list would look like a folder without notes. A `folder`, `folder_id` or `account` that is a list or an object is refused too (specification `mcp-arguments`), so the filter is not left out. When the server reads the store and `folder_id` is given, that id counts, and a `folder` that is text SHALL NOT be used to find the folder.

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

#### Scenario: Filter is not text

- **WHEN** `list_notes` is called with a list or an object for `folder`, `folder_id` or `account`
- **THEN** it answers with an error that names the argument, and no notes

##### Example: filter that is not text

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with `["Inbx"]`, `[2024]` and `{"name": "Inbx"}` for `folder`, for `folder_id` and for `account`
- **THEN** each answer is the error that the argument is not text, such as `folder is not text. Nothing was done.`

#### Scenario: Folder is given by name and by id

- **WHEN** the server reads the store, and `list_notes` is called with `folder_id` and with text for `folder`
- **THEN** the answer has the notes of the folder with that id, whatever that text is

##### Example: folder and folder_id together

- **GIVEN** the folder store
- **WHEN** `list_notes` is called with the `folder_id` and the `folder` of each row
- **THEN** the answer has the notes of the row

| `folder_id` of | `folder` | Notes |
| -------------- | -------- | ----- |
| `Inbox` | `Archive` | `Groceries` |
| `Inbox` | `Inbx` | `Groceries` |
| `Archive` | `Inbox` | none |
