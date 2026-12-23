## ADDED Requirements

### Requirement: Input that the tool cannot use SHALL be refused

With `--cli`, every word after the name of the tool SHALL belong to an option: its name, or its value. A word that belongs to no option SHALL be an error that names the word. An option, or a field of `arguments` in JSON on the standard input, whose name is not an argument of the tool SHALL be an error that names it and the arguments that the tool has. Options without the name of a tool SHALL be an error also when there is JSON on the standard input. A value that does not have the type of its argument is refused as in the specification `mcp-arguments`. In all these cases the tool SHALL NOT run, so nothing is written and nothing is read.

#### Scenario: Option or word cannot be used

- **WHEN** `--cli` gets a word, a name or a value that the tool cannot use
- **THEN** the answer is an error that names it, and nothing is changed

##### Example: value of another type

- **GIVEN** the test store
- **WHEN** `list_notes` is called with `--limit` and the value `abc`, `0.0`, `[1]` or an empty one, and with `--pinned` and the value `TRUE`, `yes` or `1`
- **THEN** the calls are the errors `limit is not a whole number. Nothing was done.` and `pinned is not true or false. Nothing was done.`

##### Example: title without quotation marks

- **GIVEN** the test store
- **WHEN** `create_note` is called with `--title My note`, with `note --title My`, and with `--title My note --body_text x`
- **THEN** each call is an error that begins with `"note" belongs to no option.`, and no note is made

##### Example: name that the tool does not have

- **GIVEN** the test store
- **WHEN** `list_notes_quick` is called with the `range` `today` and `limt` 5, with options and with JSON on the standard input, `undo` with `--id NOTE-3`, and a tool that there is not with `--id NOTE-3`
- **THEN** the first two are the error `list_notes_quick has no argument "limt". It takes include_body, limit, range. Nothing was done.`, the third is `undo has no argument "id". It takes none. Nothing was done.`, and the last one says that the tool is unknown

##### Example: options next to JSON input

- **GIVEN** the test store
- **WHEN** `--cli --limit 0` gets JSON on the standard input that calls `list_notes`
- **THEN** the answer is an error that the name of the tool is missing
