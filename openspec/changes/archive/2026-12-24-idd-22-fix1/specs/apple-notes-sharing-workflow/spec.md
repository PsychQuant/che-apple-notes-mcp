## MODIFIED Requirements

### Requirement: System SHALL provide prepare_share_folder workflow helper

A new MCP tool `prepare_share_folder` SHALL accept a folder identifier and bring Notes.app to a state where the user can complete the share invitation for that folder manually. The behavior mirrors `prepare_share_note` but targets a folder via the `File → Share Folder...` menu item.

#### Scenario: Tool activates Notes.app and opens folder Share menu

- **WHEN** `prepare_share_folder` is invoked with a valid folder identifier
- **THEN** Notes.app SHALL come to the foreground
- **AND** the Share menu for the target folder SHALL be triggered

#### Scenario: Tool reports error when folder cannot be focused

- **WHEN** `prepare_share_folder` is invoked with an `x-coredata` id that Notes does not know, or with another id that no folder in the readable store has
- **THEN** the tool SHALL return an error containing the string `folder not found`
