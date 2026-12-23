## ADDED Requirements

### Requirement: A list from Notes SHALL have every row that Notes gives

Notes gives the folders and the notes as rows with several fields. A name can have any character, so the fields SHALL arrive as a list and not as one text with a character between them. When a row does not have its fields, or its name or id is not text, the answer SHALL be an error that says so. The row SHALL NOT be left out, because a list without it looks as if Notes did not have it.

#### Scenario: Row of a list comes from Notes

- **WHEN** the server has no store, and `list_folders` or `list_notes` is called
- **THEN** the answer has every row, or it is an error

##### Example: name with a tab

- **GIVEN** a server without a store, and a stand-in for Notes that gives two notes, one with a tab in its title, and a folder with a tab in its name and in that of its account
- **WHEN** `list_notes` and `list_folders` are called
- **THEN** both notes and the folder are in the answers, with their tabs

##### Example: row that cannot be read

- **GIVEN** a stand-in for Notes that gives a row with too few fields, one that is no list, or one whose id is a missing value, next to a row that can be read or alone
- **WHEN** `list_notes` or `list_folders` is called
- **THEN** the answer is an error with `a row of the list cannot be read`
