## MODIFIED Requirements

### Requirement: A date from Notes SHALL have the form of a date from the store

`created_at` and `modified_at` SHALL have one form, `2030-01-01T00:00:00Z`, in every answer, also in one of `list_notes` or `get_note` that comes from Notes. The language and the date format of the system SHALL NOT change it. So each of these dates can be a date filter of `list_notes`.

#### Scenario: Date comes from Notes

- **WHEN** `list_notes` or `get_note` gives a note that it has from Notes
- **THEN** its dates have the form that the date filters take

##### Example: form of the date

- **GIVEN** a server without a store, and a note that was made and changed on 2030-01-02 at 03:04:05 in the time zone of the Mac
- **WHEN** `list_notes` and `get_note` are called, and `list_notes` on a server with a store with one of their dates as `created_after`
- **THEN** the dates are the same moment in UTC, which is `2030-01-01T19:04:05Z` on a Mac at UTC+8, and the filter takes it
