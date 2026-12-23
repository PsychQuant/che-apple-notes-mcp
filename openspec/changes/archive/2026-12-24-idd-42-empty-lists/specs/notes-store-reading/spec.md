## MODIFIED Requirements

### Requirement: An empty list from Notes SHALL be an empty answer

Without the permission to read the store, the server gets the lists of `list_notes` and `list_folders` from Notes. When Notes answers with an empty list, the answer of the tool SHALL be an empty list, and the server SHALL go on.

#### Scenario: Notes has nothing to list

- **WHEN** the server has no permission to read the store, and Notes answers `list_notes` or `list_folders` with an empty list
- **THEN** the answer of the tool is an empty list, and the server takes the next call

##### Example: folder without notes

- **GIVEN** a server without a store, and Notes, which answers with an empty list
- **WHEN** `list_notes` is called with `folder` `Inbox`, and then `list_folders`
- **THEN** both answers are `[]`
