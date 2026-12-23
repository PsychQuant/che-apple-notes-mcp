## MODIFIED Requirements

### Requirement: Folder tools SHALL accept the id that list_folders gives

The `id` that `list_folders` gives from the store is the identifier that the store has for the folder. Notes does not know it. `update_folder`, `delete_folder` and `prepare_share_folder` SHALL accept this id, and SHALL hand the store-form id `x-coredata://<store UUID>/ICFolder/p<PK>` of the folder to Notes. When no folder that `list_folders` lists has the id, the answer SHALL be an error with `folder not found`. When more than one has it, the answer SHALL be an error with the store-form id and the account of each of them. In both cases Notes SHALL NOT get anything. An `x-coredata` id SHALL be handed over as it is, because `create_folder` gives this form, and accounts outside iCloud have other stores and entity names. Without a readable store, any other id SHALL be refused with the Full Disk Access message. The answer of a tool has the id that was given. When the store does not tell its own UUID, there is no store-form id: the id of one folder SHALL be handed over as it is, and the error for several folders SHALL have their accounts only.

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
