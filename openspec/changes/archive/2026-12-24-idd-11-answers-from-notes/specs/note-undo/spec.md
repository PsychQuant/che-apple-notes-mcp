## MODIFIED Requirements

### Requirement: get_note SHALL say what it cannot give without the store

When the answer of `get_note` comes from AppleScript, `folder` SHALL be the folder that holds the note and `account` the account that holds that folder, also for a folder inside a folder; both SHALL be empty when Notes does not tell them or answers the question with an error. A body SHALL be returned whatever characters it has. The answer SHALL have `locked`; for a locked note it SHALL have no `body_html` and no `body_text`, so that it does not look like an empty note. The other fields that it does not have are listed in it (specification `notes-store-reading`).

#### Scenario: Store is not readable

- **WHEN** `get_note` is called without Full Disk Access
- **THEN** the answer tells a locked note from an empty one

##### Example: locked note without the store

- **GIVEN** no permission to read the store, and Notes reports note PK 3 as password protected
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: true`, the title, and neither `body_html` nor `body_text`

##### Example: folder cannot be read

- **GIVEN** no permission to read the store, and a Notes that answers the question for the folder of note PK 3 with error -1728
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has the title, and `folder` and `account` are empty

##### Example: body with a tab

- **GIVEN** no permission to read the store, and note PK 3 with a tab in its body
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: false` and the body with its tab
