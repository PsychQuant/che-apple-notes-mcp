# cli-mode Specification

## Purpose

Defines how the input of `--cli`, as JSON or as options, becomes the arguments of a tool. It exists so that a null and a text keep their meaning on the way to a tool.

## Requirements

### Requirement: A JSON null SHALL count as not given

With `--cli`, a null in JSON SHALL have the effect that it has in an MCP call, in the JSON on standard input and in JSON that is the value of an option. An argument that is null counts as not given, and so does a field that is null in an entry of `notes` of `create_notes_batch`. A null in `keywords` of `search_notes` is left out of the list, and one in `ids` is refused (specification `note-undo`). A null SHALL NOT count as an empty text.

#### Scenario: JSON input has a null

- **WHEN** a tool is called with `--cli` and JSON in which an argument, or a field of an entry of `notes`, is null
- **THEN** it answers and acts as for the same JSON without that argument or field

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

##### Example: null in the JSON of an option

- **GIVEN** the test store
- **WHEN** `create_notes_batch` is called with the option `--notes`, whose value is a list with one entry that has `body_text` null and a `body_html`
- **THEN** one note with that `body_html` is made

##### Example: null among the keywords

- **GIVEN** the test store
- **WHEN** `search_notes` is called with `keywords` `["zzz", null]`, with `["Groceries", null]`, and with `[null]`, on standard input and with the option `--keywords`
- **THEN** the first answer is an empty list, the second has the note `Groceries`, and the third is the error `provide 'keyword' or 'keywords'`

---
### Requirement: An option that takes text SHALL be handed over as typed

With `--cli` and options, the schema of the tool tells which arguments are text. The value of such an option SHALL reach the tool as it was typed, also when it looks like a number, a list, an object, `true` or `false`. The values of the other options SHALL be read as numbers, switches and lists. The value of an option SHALL reach the tool also when it is one of `--version`, `-v`, `--help`, `-h` and `--setup`. In any other place the program takes these five for itself, and no tool runs.

#### Scenario: Value is an option of the program

- **WHEN** one of `--version`, `-v`, `--help`, `-h` and `--setup` comes after `--cli`
- **THEN** it belongs to the tool where it is the value of an option of a tool that is named, and to the program in any other place

##### Example: note with such a title

- **GIVEN** a server with a stand-in for Notes
- **WHEN** `create_note` is called with `--title` and `--body_text`, each with one of the five as its value
- **THEN** a note with this title and this text is made

##### Example: the five in another place

- **GIVEN** the command line of the program
- **WHEN** one of the five is alone, before `--cli list_notes`, in the place of the tool, after `--cli --limit`, after `--cli list_notes`, or after `--cli list_notes --limit 5`
- **THEN** the program shows the version, shows the help or runs the setup, as the word says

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

---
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

---
### Requirement: The arguments in JSON SHALL be an object

When `arguments` in the JSON on the standard input is anything but an object or null, the answer SHALL be an error that says that it has to be an object, and the tool SHALL NOT run. JSON without `arguments`, and with `arguments` null, is a call without arguments.

#### Scenario: JSON arguments are not an object

- **WHEN** `--cli` gets JSON on the standard input
- **THEN** `arguments` that is not an object is an error, and null, an empty object or no `arguments` is a call without arguments

##### Example: list, text, number and switch

- **GIVEN** the test store
- **WHEN** `list_notes` is called with the `arguments` `[{"folder": "Inbx"}]`, `[]`, `"folder"`, 7 and `true`
- **THEN** each call is the error `"arguments" has to be an object. Nothing was done.`

##### Example: null and nothing

- **GIVEN** the test store
- **WHEN** `list_notes` is called without `arguments`, with `arguments` null and with an empty object
- **THEN** each answer is the one of `list_notes` without options
