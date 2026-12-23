## ADDED Requirements

### Requirement: A date from Notes SHALL have the form of a date from the store

`created_at` and `modified_at` SHALL have one form, `2030-01-01T00:00:00Z`, in every answer, also in one of `list_notes` or `get_note` that comes from Notes. The language and the date format of the system SHALL NOT change it. So each of these dates can be a date filter of `list_notes`.

#### Scenario: Date comes from Notes

- **WHEN** `list_notes` or `get_note` gives a note that it has from Notes
- **THEN** its dates have the form that the date filters take

##### Example: form of the date

- **GIVEN** a server without a store, and a note that was made and changed on 2030-01-02 at 03:04:05 in the time zone of the Mac
- **WHEN** `list_notes` and `get_note` are called, and `list_notes` on a server with a store with one of their dates as `created_after`
- **THEN** the dates are that time in the form `2030-01-02T03:04:05Z`, in UTC, and the filter takes it

## MODIFIED Requirements

### Requirement: A date filter that cannot be read SHALL be refused

`created_after`, `created_before`, `modified_after` and `modified_before` of `list_notes` take a date with a time and a time zone, for example `2030-01-01T00:00:00Z`. This is the form in which the read tools give `created_at` and `modified_at`, also when the date comes from Notes. When one of them is given and the `ISO8601DateFormatter` of macOS does not read it in that form, the answer SHALL be an error with the name of the argument and with a date in the right form. It SHALL NOT be a list of notes: without the filter it would have the notes of every date. A date without a time is refused too, because it does not tell the time zone, or whether that day belongs to the range. So is one with a fraction of a second. A text that the formatter reads counts as the date that it reads. A value that is refused before, because it is not text or looks like data (specification `mcp-arguments`), has the error of that check. An argument that is null counts as not given.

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
