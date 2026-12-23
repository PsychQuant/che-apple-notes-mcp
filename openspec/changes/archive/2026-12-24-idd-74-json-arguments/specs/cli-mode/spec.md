## ADDED Requirements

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
