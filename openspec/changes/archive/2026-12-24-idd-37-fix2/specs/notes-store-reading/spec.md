## MODIFIED Requirements

### Requirement: An answer SHALL name the accounts that the store does not have

Notes keeps some accounts, for example those of the kinds IMAP and Exchange, in an older store, `NotesV<number>.storedata` in its own container. Their folders and notes are not in the store that the server reads. When `list_folders`, `list_notes`, `list_notes_quick` or `search_notes` answers from the store, a second text after the list SHALL say so and name these accounts. The list SHALL have the form and the items that it has without them. With `--cli`, the text goes to the standard error, so the standard output has the list only. The error for an unknown `folder` of `list_notes` SHALL end with the same sentence.

The names come from the older store with the highest number, which is read only, and Notes is not asked, so no list waits for it. The account that is only on this Mac and accounts that are turned off are left out, because Notes does not list them. The older store can keep the row of an account that Notes moved. An account that Notes marks there as moved, or whose identifier the store has too, SHALL NOT be named. The names are not compared: the two stores can have different ones for one account, and two accounts can have the same one. The text SHALL NOT be there when there is no such account, when the call has a `folder_id`, or when its `account` is another one. When the older store cannot be read, the text SHALL say that and give the reason. An answer from Notes has the folders of these accounts and needs no such text.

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

##### Example: account that both stores have

- **GIVEN** the folder store with the account `Home`, whose identifier is `ACCT-1`, and an older store with the account `Home (mail)` with the identifier `acct-1`, and `Moved`, which is marked as moved; and the same with two more accounts, `Office` and another `Home`, which have other identifiers
- **WHEN** `list_folders` is called
- **THEN** the first list has no second text, and the second text of the other one names `Home` and `Office`

##### Example: accounts of the older store

- **GIVEN** a folder that does not exist, an empty one, and one with `NotesV7.storedata` and `NotesV10.storedata`, the second one with an IMAP account without a description, an Exchange account with one, the local account, an account that is turned off, one with a mail address only, and one without any name
- **WHEN** the names are read
- **THEN** the first two have none, the third has those of `NotesV10.storedata` without the local one and the one that is turned off, with the description, else the full name, else the mail address, else `(unnamed)`, and a file that is no database is an error
