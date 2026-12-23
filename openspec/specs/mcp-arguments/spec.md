# mcp-arguments Specification

## Purpose

Defines what an argument of an MCP call means when it reaches a tool. It exists so that a text is not lost on the way to a tool without a word.

## Requirements

### Requirement: A text that did not arrive as it was sent SHALL be refused

The MCP library decodes a text whose whole value has the form of a data URL, `data:` and later a comma, as data, before the server sees it, and the text cannot be restored from that. When an argument of a tool, or a value at any depth in an argument, arrives in that way, the call SHALL be answered with an error, and the tool SHALL NOT run, so nothing is written and nothing is read. The error SHALL name the argument with its place, for example `notes[1].body_html`, and SHALL say that a text that does not begin with `data:` arrives. A text that only contains such a part arrives as it was sent and SHALL be accepted. With `--cli` the text is kept, and nothing is refused.

#### Scenario: Text has the form of a data URL

- **WHEN** a tool is called over MCP and an argument, or a value in one, is such a text
- **THEN** the answer is an error that names the argument, and nothing is changed

##### Example: text of a new note

- **GIVEN** the test store of `openspec/specs/note-undo/spec.md`
- **WHEN** `create_note` is called with a `body_text`, and with a `title`, and `create_notes_batch` with the `body_html` of its second entry, each being `data:text/plain,hello`, `data: 5, 6`, `data:,`, `data:text/plain;base64,aGk=` and the two lines `data: 1, 2` and `and more`
- **THEN** each call is an error that begins with `body_text`, `title` or `notes[1].body_html`, and no note is made

##### Example: update with a title and such a body

- **GIVEN** the test store, and Notes with the note `Groceries`
- **WHEN** `update_note` is called for the note with the title `New` and the `body_text` `data:text/plain,hello`
- **THEN** the call is an error, and the note has the title and the body that it had

##### Example: such a text among ids, keywords and names

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with `ids` `["NOTE-3", "data:,x"]`, `search_notes` with `keywords` `["Groceries", "data:,x"]`, `list_notes` with the `folder` `data:,x`, and `create_note` with the `folder` `data:,x`
- **THEN** the errors name `ids[1]`, `keywords[1]`, `folder` and `folder`, and no note is changed

#### Scenario: Text only contains such a part

- **WHEN** a text has something in front of `data:`, or has no comma after it
- **THEN** the tool gets the text as it was sent

##### Example: data inside a text

- **GIVEN** the test store
- **WHEN** `create_note` is called with the `body_html` `see data:text/plain,hello`, ` data:,x`, `data: no comma` and `<div>data:text/plain,hello</div>`
- **THEN** each note has the body as it was sent
