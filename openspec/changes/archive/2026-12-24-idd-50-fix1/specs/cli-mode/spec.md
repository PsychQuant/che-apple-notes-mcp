## MODIFIED Requirements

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
