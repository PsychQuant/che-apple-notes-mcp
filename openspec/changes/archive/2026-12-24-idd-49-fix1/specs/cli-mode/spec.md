## MODIFIED Requirements

### Requirement: Input that the tool cannot use SHALL be refused

With `--cli`, every word after the name of the tool SHALL belong to an option: its name, or its value. A word that belongs to no option SHALL be an error that names the word and the option before it. An option that is given twice SHALL be an error, because only one of its values could count. A word in front of `--cli` SHALL be an error, also when there is JSON on the standard input. An option, or a field of `arguments` in JSON on the standard input, whose name is not an argument of the tool SHALL be an error that names it and the arguments that the tool has. The same holds for a field that an entry of `notes` of `create_notes_batch` does not have, and the error SHALL name the entry. The JSON itself SHALL have no other fields than `tool` and `arguments`. In JSON, such a name whose value is null counts as not given. Options without the name of a tool SHALL be an error also when there is JSON on the standard input. A value that does not have the type of its argument is refused as in the specification `mcp-arguments`. In all these cases the tool SHALL NOT run, so nothing is written and nothing is read.

#### Scenario: Option or word cannot be used

- **WHEN** `--cli` gets a word, a name or a value that the tool cannot use
- **THEN** the answer is an error that names it, and nothing is changed

##### Example: value of another type

- **GIVEN** the test store
- **WHEN** `list_notes` is called with `--limit` and the value `abc`, `0.0`, `[1]` or an empty one, and with `--pinned` and the value `TRUE`, `yes` or `1`
- **THEN** the calls are the errors `limit is not a whole number. Nothing was done.` and `pinned is not true or false. Nothing was done.`

##### Example: title without quotation marks

- **GIVEN** the test store
- **WHEN** `create_note` is called with `--title My note`, with `note --title My`, and with `--title My note --body_text x`, and `list_notes` with `--pinned --limit 5`
- **THEN** the first and the third are the error `"note" belongs to no option, after --title "My". A value with a space needs quotation marks. Nothing was done.`, the second begins with `"note" belongs to no option.`, the last one with `"5" belongs to no option, after --pinned "--limit".`, and no note is made

##### Example: name that the tool does not have

- **GIVEN** the test store
- **WHEN** `list_notes_quick` is called with the `range` `today` and `limt` 5, with options and with JSON on the standard input, `undo` with `--id NOTE-3`, and a tool that there is not with `--id NOTE-3`
- **THEN** the first two are the error `list_notes_quick has no argument "limt". It takes include_body, limit, range. Nothing was done.`, the third is `undo has no argument "id". It takes none. Nothing was done.`, and the last one says that the tool is unknown

##### Example: options next to JSON input

- **GIVEN** the test store
- **WHEN** `--cli --limit 0`, `--limit 0 --cli` and `--limit 0 --cli list_notes` get JSON on the standard input that calls `list_notes`
- **THEN** the first answer is an error that the name of the tool is missing, and the others are the error `"--limit" is in front of --cli. Options belong after the name of the tool. Nothing was done.`

##### Example: option that is given twice

- **GIVEN** the test store
- **WHEN** `create_note` is called with `--title A --title B`
- **THEN** the answer is the error `--title is given more than once. Nothing was done.`, and no note is made

##### Example: other field next to the tool

- **GIVEN** the test store
- **WHEN** the JSON on the standard input calls `list_notes` and has a field `args`, with `{"limit": 0}` and with null
- **THEN** the first answer is the error `JSON input has only the fields "tool" and "arguments", and not "args". Nothing was done.`, and the second is the one of `list_notes` without arguments

##### Example: field that an entry of notes does not have

- **GIVEN** the test store
- **WHEN** `create_notes_batch` is called with a second entry that has the field `body`, with the option `--notes` and with JSON on the standard input
- **THEN** each call is the error `notes[1] has no argument "body". It takes account, body_html, body_text, folder, title. Nothing was done.`, and no note is made

##### Example: unknown name with null

- **GIVEN** the test store
- **WHEN** the JSON on the standard input calls `list_notes` with `limt` null
- **THEN** the answer is the one of `list_notes` without arguments
