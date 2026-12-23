## MODIFIED Requirements

### Requirement: An argument with another type than its schema declares SHALL be refused

The schema of a tool tells which arguments are a whole number, a switch (`true` or `false`) or a list. When such an argument arrives as anything else, the call SHALL be answered with an error that names the argument and says that it is not a whole number, not `true` or `false`, or not a list, and the tool SHALL NOT run, so nothing is written and nothing is read. A text SHALL NOT be read as one of these, also when it looks like one, for example `"1"`. Null still counts as not given. This holds for an MCP call and for `--cli`. A number that JSON writes with an empty fraction, such as `5.0`, arrives as the whole number and SHALL be accepted; the value of an option of `--cli` is read as typed, so there `5.0` is refused. An entry of `keywords` that is a list or an object SHALL be refused in the same way, with its place, for example `keywords[1]`; a number, `true` or `false` counts as its text there, and null is left out. The entries of `notes` and `ids` have requirements of their own.

#### Scenario: Argument has another type

- **WHEN** a tool is called with a value of another type for an argument that its schema declares as a whole number, a switch or a list
- **THEN** the answer is an error that names the argument, and nothing is changed

##### Example: limit as a text

- **GIVEN** the test store of `openspec/specs/note-undo/spec.md`
- **WHEN** `list_notes` is called with the `limit` `"1"`, and with `--cli` and the option `--limit abc`
- **THEN** each call is the error `limit is not a whole number. Nothing was done.`

##### Example: every such argument of every tool

- **GIVEN** the test store
- **WHEN** each argument in this table is given the texts `1`, `true`, `abc` and an empty one, the numbers 1, 1.5 and 0.0, `true`, a list and an object, except the values of its own type
- **THEN** each call is an error that begins with the name of the argument and says what it is not, and nothing is changed

| Tool | not a whole number | not true or false | not a list |
| ---- | ------------------ | ----------------- | ---------- |
| `list_folders` | | `shared` | |
| `list_notes` | `limit` | `pinned`, `locked`, `include_body`, `shared` | |
| `list_notes_quick` | `limit` | `include_body` | |
| `search_notes` | `limit` | `shared` | `keywords` |
| `create_notes_batch` | | | `notes` |
| `move_notes_batch`, `delete_notes_batch` | | | `ids` |

#### Scenario: Keyword is a list or an object

- **WHEN** `search_notes` is called and an entry of `keywords` is a list or an object
- **THEN** the answer is an error that names the entry, and nothing is searched

##### Example: object among the keywords

- **GIVEN** the test store, with the note `Groceries`
- **WHEN** `search_notes` is called with the `keywords` `["Groceries", {"a": "Groceries"}]` and `["Groceries", ["Groceries"]]`, over MCP, with the option `--keywords` and with JSON on the standard input
- **THEN** each call is the error `keywords[1] is not text. Nothing was done.`

#### Scenario: Argument has its type or is null

- **WHEN** such an argument has the type that the schema declares, or is null
- **THEN** the tool uses the value, and takes null as not given

##### Example: right values and null

- **GIVEN** the test store
- **WHEN** `list_notes` is called with the `limit` 0, and with each of its arguments in the table null, and `search_notes` with the `keywords` `["Groceries"]`, `shared` `false` and the `limit` 5
- **THEN** the first answer has no note, the answers with null are the one of `list_notes` without arguments, and the last one is the answer for the `keyword` `Groceries`
