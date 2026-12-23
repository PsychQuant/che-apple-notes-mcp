## ADDED Requirements

### Requirement: Batch tools SHALL refuse an id that is not text

`move_notes_batch` and `delete_notes_batch` SHALL refuse a call in which an entry of `ids` is not text, for example a null, a number or an object. The error SHALL name the first such entry by its place in `ids`, counted from 0. Nothing SHALL be handed to Notes, also not the entries before it. Such an entry SHALL NOT be left out without a word.

#### Scenario: An entry of ids is not text

- **WHEN** a batch tool that takes `ids` is called with an entry that is not text
- **THEN** it answers with an error that names the entry, and Notes receives nothing

##### Example: entry that is not text

- **GIVEN** the test store
- **WHEN** `move_notes_batch` and `delete_notes_batch` are called with `ids` that has `NOTE-3` and then a null, the number 7 or an object, in an MCP call and with `--cli`
- **THEN** the answer is the error `ids[1] is not text. No note was changed.` and Notes receives nothing
