## MODIFIED Requirements

### Requirement: A text that did not arrive as it was sent SHALL be refused

The MCP library decodes a text that it takes for a data URL as data, before the server sees it, and the text cannot be restored from that. Such a text begins with `data:` and has a comma later, but not every text of that form is one: the library leaves some as they are, for example `data: 50%, 20%`. When an argument of a tool, or a value at any depth in an argument, arrives in that way, the call SHALL be answered with an error, and the tool SHALL NOT run, so nothing is written and nothing is read. The error SHALL name the argument with its place, for example `notes[1].body_html`, and SHALL say that a text that does not begin with `data:` arrives. A text that arrives as it was sent SHALL be accepted, whatever it begins with. With `--cli` the text is kept, and nothing is refused.

#### Scenario: Text has the form of a data URL

- **WHEN** a tool is called over MCP and an argument, or a value in one, is a text that the library decodes as data
- **THEN** the answer is an error that names the argument, and nothing is changed

##### Example: text of a new note

- **GIVEN** the test store of `openspec/specs/note-undo/spec.md`
- **WHEN** `create_note` is called with a `body_text`, and with a `title`, and `create_notes_batch` with the `body_html` of its second entry, each being `data:text/plain,hello`, `data: 5, 6`, `data:,`, `data:text/plain;base64,aGk=` and the two lines `data: 1, 2` and `and more`
- **THEN** each call is an error that names `body_text`, `title` or `notes[1].body_html` and says that a text that does not begin with `data:` arrives, and no note is made

##### Example: update with a title and such a body

- **GIVEN** the test store, and Notes with the note `Groceries`
- **WHEN** `update_note` is called for the note with the title `New` and the `body_text` `data:text/plain,hello`
- **THEN** the call is an error, and the note has the title and the body that it had

##### Example: such a text among ids, keywords and names

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with `ids` `["NOTE-3", "data:,x"]`, `search_notes` with `keywords` `["Groceries", "data:,x"]`, `list_notes` with the `folder` `data:,x`, and `create_note` with the `folder` `data:,x`
- **THEN** the errors name `ids[1]`, `keywords[1]`, `folder` and `folder`, and no note is changed

#### Scenario: Text only contains such a part

- **WHEN** a text has something in front of `data:`, has no comma after it, or is another text that the library does not decode
- **THEN** the tool gets the text as it was sent

##### Example: data inside a text

- **GIVEN** the test store
- **WHEN** `create_note` is called with the `body_html` `see data:text/plain,hello`, ` data:,x`, `data: no comma`, `<div>data:text/plain,hello</div>`, `data: 50%, 20%` and `data: a; b, c`
- **THEN** each note has the body as it was sent

#### Scenario: Text comes with --cli

- **WHEN** a tool is called with `--cli` and a text that the library would decode as data
- **THEN** the tool gets the text as it was given

##### Example: the same texts with --cli

- **GIVEN** a Notes that takes every write
- **WHEN** `create_note` is called with the `body_html` `data:text/plain,hello`, `data: 5, 6`, `data:,` and `data:text/plain;base64,aGk=`, as JSON on the standard input and as an option
- **THEN** each note has the body as it was given
