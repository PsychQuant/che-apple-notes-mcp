# mcp-arguments Specification

## Purpose

Defines what an argument of an MCP call means when it reaches a tool. It exists so that a text is not lost on the way to a tool without a word.

## Requirements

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

---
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

---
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

---
### Requirement: A value that is not in the list of its argument SHALL be refused

The schema of a tool gives a list of the values for some arguments: `match_mode`, `sort` and `range`. When such an argument has another value, the call SHALL be answered with an error that names the argument and its values, and the tool SHALL NOT run. Upper and lower case count, and an empty text is another value. Null counts as not given. This holds over MCP and with `--cli`.

#### Scenario: Argument is not in the list of the schema

- **WHEN** a tool is called with an argument whose schema has a list of values
- **THEN** a value that is not in the list is an error that names the argument, and a value of the list, or null, is taken

##### Example: other text for each of them

- **GIVEN** the test store
- **WHEN** `search_notes` is called with the `match_mode` `ALL` and an empty one, `list_notes` with the `sort` `ascending` and true, and `list_notes_quick` with the `range` `yesterday`, and `search_notes` with `--cli` and `--match_mode al`
- **THEN** the calls are the errors `match_mode is not one of any, all. Nothing was done.`, `sort is not one of asc, desc. Nothing was done.` and `range is not one of recent, today, this_week, pinned. Nothing was done.`

##### Example: values of the list and null

- **GIVEN** the test store
- **WHEN** `search_notes` is called with each `match_mode` and with null, `list_notes` with each `sort` and with null, and `list_notes_quick` with each `range`
- **THEN** no call is an error

---
### Requirement: A limit below 0 SHALL be refused

`list_notes`, `list_notes_quick` and `search_notes` have a `limit`, and their schema gives 0 as the least value. A `limit` below 0 SHALL be answered with the error `limit is below 0. Nothing was done.`, and the tool SHALL NOT run. This holds over MCP and with `--cli`, with the store and without it. The `limit` 0 is a number of notes like any other, so the answer has none.

#### Scenario: Limit is below 0

- **WHEN** a tool that has a `limit` is called with one below 0
- **THEN** the answer is an error that names the argument, and nothing is read

##### Example: every limit, with and without the store

- **GIVEN** a server with the test store, and one without a store
- **WHEN** each of the three tools is called with the `limit` -1 and -100, and with `--cli` and the option `--limit -1`
- **THEN** each call is the error `limit is below 0. Nothing was done.`, and Notes is not asked for a list
