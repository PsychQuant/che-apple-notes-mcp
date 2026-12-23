## MODIFIED Requirements

### Requirement: A date filter SHALL take the whole second that it names

The read tools give `created_at` and `modified_at` without the fraction of a second that the store has. They SHALL leave the fraction out and SHALL NOT round it, so a time that they give is never later than the one in the store. `created_after` and `modified_after` of `list_notes` begin with the second that is given, and `created_before` and `modified_before` SHALL end after that second. So a note is in the range that begins or ends at the time that the tools give for it.

#### Scenario: Date is a time that the tools gave

- **WHEN** the server reads the store, and `list_notes` is called with a date filter that is the time that the tools give for a note, or another second
- **THEN** the note is in the range that begins or ends at its own time, and not in one that begins after it or ends before it

##### Example: note at the end and at the start of the range

- **GIVEN** the folder store, whose note `Groceries` was made and changed at 2020-01-01T00:00:00Z, or 0.001, 0.5, 0.999, 0.9996 or 0.999999 seconds later
- **WHEN** `list_notes` is called with each of the four arguments, being the `created_at` or `modified_at` that the tools give for the note, which is `2020-01-01T00:00:00Z`
- **THEN** each answer has the note

##### Example: the next second

- **GIVEN** the same store, with the note at 2020-01-01T00:00:00Z, and 0.5 and 0.9996 seconds later
- **WHEN** `list_notes` is called with `created_before` and `modified_before` `2019-12-31T23:59:59Z`, and with `created_after` and `modified_after` `2020-01-01T00:00:01Z`
- **THEN** no answer has the note
