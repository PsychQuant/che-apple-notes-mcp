## MODIFIED Requirements

### Requirement: A list or an object where text belongs SHALL be refused

The schema of a tool tells which arguments are text. When such an argument arrives as a list or an object, the call SHALL be answered with an error that names the argument and says that it is not text, and the tool SHALL NOT run, so nothing is written and nothing is read. The same holds for `title`, `body_text`, `body_html`, `folder` and `account` in an entry of `notes` of `create_notes_batch`; the error SHALL name the entry too, for example `notes[1].body_html`, and none of the notes is made. It holds for an MCP call and for the JSON that `--cli` takes, on the standard input or as the value of an option such as `--notes`. A number, `true` or `false` still counts as its text, and null still counts as not given.

#### Scenario: Text argument is a list or an object

- **WHEN** a tool is called with a list or an object for an argument that its schema declares as text
- **THEN** the answer is an error that names the argument, and nothing is changed

##### Example: list or object for the text of a note

- **GIVEN** the test store of `openspec/specs/note-undo/spec.md`, and Notes with the note `Groceries`
- **WHEN** `create_note` is called with the `title` `T` and the `body_text` `["a", "b"]`, and `update_note` for the note with the `title` `New` and the `body_text` `{"text": "a"}`
- **THEN** each call is the error `body_text is not text. Nothing was done.`, no note is made, and the note has the title and the body that it had

##### Example: JSON input of the command line

- **GIVEN** the test store, and Notes with the note `Groceries`
- **WHEN** the two calls of the first example come as JSON on the standard input of `--cli`
- **THEN** each of them ends in the same way

##### Example: every text argument of every tool

- **GIVEN** the test store
- **WHEN** each tool is called with `[]`, and with `{}`, for each of the arguments that its schema declares as text
- **THEN** each call is an error that begins with the name of that argument, and nothing is changed

#### Scenario: Entry of a batch has a list or an object

- **WHEN** `create_notes_batch` is called and a text field of an entry of `notes` is a list or an object
- **THEN** the answer is an error that names the entry and the field, and no note is made

##### Example: list or object in an entry of a batch

- **GIVEN** the test store
- **WHEN** `create_notes_batch` is called with a first entry that is right, and a second one in which `title`, `body_text`, `body_html`, `folder` or `account` is `["a"]` or `{"text": "a"}`
- **THEN** each call is an error that begins with `notes[1].` and the name of the field, and no note is made

##### Example: entry in the JSON of an option

- **GIVEN** a server
- **WHEN** `--cli create_notes_batch` gets `--notes` with the value `[{"title": "A"}, {"title": "B", "body_text": ["a", "b"]}]`
- **THEN** the call is an error that names `notes[1].body_text`, and no note is made

#### Scenario: Text argument is something else

- **WHEN** a text argument is a number, `true`, `false` or null
- **THEN** the tool takes a number, `true` or `false` as its text, and null as not given

##### Example: values that still count as text

- **GIVEN** the test store
- **WHEN** `create_note` is called with the `title` 7, the `body_text` true and the `folder` null, and `create_notes_batch` with one entry that has the same values
- **THEN** each of them makes a note with the title `7` in the default folder, and its text is `true`
