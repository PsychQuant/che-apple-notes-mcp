# cli-mode Specification

## Purpose

Defines how the input of `--cli`, as JSON or as options, becomes the arguments of a tool. It exists so that a null and a text keep their meaning on the way to a tool.

## Requirements

### Requirement: A JSON null SHALL count as not given

With `--cli` and JSON on standard input, an argument whose value is null SHALL have the effect that it has in an MCP call: the tool acts as if the argument was not given. It SHALL NOT count as an empty text. This also holds for the fields of the entries of `notes` in `create_notes_batch`.

#### Scenario: JSON input has a null

- **WHEN** a tool is called with `--cli` and JSON in which an argument is null
- **THEN** it answers and acts as for the same JSON without that argument

##### Example: null body of an update

- **GIVEN** the test store of `openspec/specs/note-undo/spec.md`, and Notes with the note `Groceries`, whose body has the line `milk`
- **WHEN** `update_note` is called for the note with `title` `Groceries`, `body_text` null, and then with only `body_text` null
- **THEN** the first call leaves the body as it was, and the second is the error `update_note needs a title, body_text or body_html`

##### Example: null filter

- **GIVEN** the test store
- **WHEN** `list_notes` is called with `account`, `folder`, `folder_id`, `limit`, `pinned` or `created_after` null
- **THEN** the answer is the one of `list_notes` without arguments

##### Example: null next to the other body

- **GIVEN** the test store
- **WHEN** `create_note` is called with `body_text` null and a `body_html`, and `create_notes_batch` with one entry of the same kind
- **THEN** each of them makes one note with that `body_html`

---
### Requirement: An option that takes text SHALL be handed over as typed

With `--cli` and options, the schema of the tool tells which arguments are text. The value of such an option SHALL reach the tool as it was typed, also when it looks like a number, a list, an object, `true` or `false`. The values of the other options SHALL be read as numbers, switches and lists.

#### Scenario: Text looks like something else

- **WHEN** an option that takes text has a value that can be read as a number, a list or a switch
- **THEN** the tool gets the text

##### Example: names that look like something else

- **GIVEN** the test store
- **WHEN** `list_notes` is called with `--folder`, and `create_note` with `--title` and `--body_text`, each with the values `007`, `1.50`, `[2024]` and `true`
- **THEN** `list_notes` answers `There is no folder named "007".` and so on, with the value as typed, and each new note has the title and the body as typed

##### Example: options that take a number or a list

- **GIVEN** the test store
- **WHEN** `list_notes` is called with `--limit 0`, and `delete_notes_batch` with `--ids '["NOTE-3"]'`
- **THEN** the first answer is an empty list, and the second reports a count of 1
