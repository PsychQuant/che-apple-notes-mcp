## MODIFIED Requirements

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
