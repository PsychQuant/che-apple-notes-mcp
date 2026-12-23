## ADDED Requirements

### Requirement: A limit below 0 SHALL be refused

`list_notes`, `list_notes_quick` and `search_notes` have a `limit`, and their schema gives 0 as the least value. A `limit` below 0 SHALL be answered with the error `limit is below 0. Nothing was done.`, and the tool SHALL NOT run. This holds over MCP and with `--cli`, with the store and without it. The `limit` 0 is a number of notes like any other, so the answer has none.

#### Scenario: Limit is below 0

- **WHEN** a tool that has a `limit` is called with one below 0
- **THEN** the answer is an error that names the argument, and nothing is read

##### Example: every limit, with and without the store

- **GIVEN** a server with the test store, and one without a store
- **WHEN** each of the three tools is called with the `limit` -1 and -100, and with `--cli` and the option `--limit -1`
- **THEN** each call is the error `limit is below 0. Nothing was done.`, and Notes is not asked for a list
