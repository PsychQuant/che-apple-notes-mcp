## MODIFIED Requirements

### Requirement: AppleScript fallback SHALL refuse share metadata queries when SQLite is unavailable

When the permission to read the store is missing, `get_share_metadata` SHALL return an error of the form `featureRequiresSQLite("get_share_metadata")` rather than falling back to AppleScript. AppleScript does not expose invitation metadata and cannot satisfy the tool contract. When the store cannot be read for another reason, `get_share_metadata` SHALL return the error of SQLite, as the specification `notes-store-reading` says.

#### Scenario: Tool errors with clear message when SQLite unavailable

- **WHEN** `get_share_metadata` is invoked and the permission to read the store is missing
- **THEN** the tool SHALL return an error containing the string `requires Full Disk Access`
