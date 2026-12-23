## ADDED Requirements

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
