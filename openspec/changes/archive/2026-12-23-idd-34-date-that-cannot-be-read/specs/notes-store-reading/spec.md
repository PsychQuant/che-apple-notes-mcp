## ADDED Requirements

### Requirement: A date filter that cannot be read SHALL be refused

`created_after`, `created_before`, `modified_after` and `modified_before` of `list_notes` take a date with a time and a time zone, in the form in which the read tools give `created_at` and `modified_at`, for example `2030-01-01T00:00:00Z`. When one of them is given and the `ISO8601DateFormatter` of macOS does not read it in that form, the answer SHALL be an error with the name of the argument and with a date in the right form. It SHALL NOT be a list of notes: without the filter it would have the notes of every date. A date without a time is refused too, because it does not tell the time zone, or whether that day belongs to the range. So is one with a fraction of a second. A text that the formatter reads counts as the date that it reads. A value that is refused before, because it is not text or looks like data (specification `mcp-arguments`), has the error of that check. An argument that is null counts as not given.

#### Scenario: Date cannot be read

- **WHEN** `list_notes` is called with a date filter that is text and cannot be read as a date with a time and a time zone
- **THEN** it answers with an error that names the argument, and no notes

##### Example: dates that cannot be read

- **GIVEN** the folder store, whose note `Groceries` was made and changed on 2020-01-01, and a server without a store
- **WHEN** `list_notes` is called with each of the four arguments, being `2030-01-01`, `2030-01-01T00:00:00`, `2030-01-01T00:00:00.000Z`, `next-week`, an empty text and the number 2030
- **THEN** each answer is an error that begins with the name of the argument and `cannot be read as a date`, and has `2030-01-01T00:00:00Z`

#### Scenario: Date can be read

- **WHEN** the server reads the store, and `list_notes` is called with a date filter that is a date with a time and a time zone
- **THEN** the answer has the notes of that range only

##### Example: dates that can be read

- **GIVEN** the folder store, whose note `Groceries` was made and changed on 2020-01-01
- **WHEN** `list_notes` is called with each of the four arguments, being `2030-01-01T00:00:00Z` and `2010-01-01T00:00:00+08:00`
- **THEN** `created_after` and `modified_after` find the note only for 2010, and `created_before` and `modified_before` only for 2030
