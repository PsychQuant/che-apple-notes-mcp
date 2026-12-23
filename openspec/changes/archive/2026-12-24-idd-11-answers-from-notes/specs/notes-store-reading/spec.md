## ADDED Requirements

### Requirement: An answer from Notes SHALL refuse what it cannot honour and name what it lacks

When the server has no store, `list_folders`, `list_notes` and `get_note` ask Notes. Notes can narrow `list_notes` by `folder`, `account` and `limit` only. Any of `folder_id`, `pinned`, `locked`, `created_after`, `created_before`, `modified_after`, `modified_before`, `shared` and `sort`, and `include_body` with the value true, SHALL be an error that names the argument and Full Disk Access, and Notes SHALL NOT be asked. `include_body` with the value false asks for nothing, and null counts as not given.

A folder or note that Notes gives, also one that `get_note` does not find in a store, SHALL have the fields of an answer from the store under the same names. The names of the fields that it does not have SHALL be in the list `missing_fields`, and `source` SHALL be `applescript`. The body is not one of them: it is not there when it was not asked for, or when the note is locked.

#### Scenario: Filter needs the store

- **WHEN** the server has no store, and `list_notes` is called with an argument that Notes cannot honour
- **THEN** the answer is an error that names the argument, and not a list that is wider than what was asked for

##### Example: each argument without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called with `folder` `Inbox` and one of the ten arguments, and in other calls with `include_body` false, with `pinned` and `sort` null, and with `account` and `limit`
- **THEN** each of the ten is an error that begins with `Feature 'list_notes ` and the name of the argument, and Notes is asked for the other three only

#### Scenario: Answer comes from Notes

- **WHEN** the answer of `list_folders`, `list_notes` or `get_note` comes from Notes
- **THEN** its fields have the names that they have in an answer from the store, and those that are missing are listed

##### Example: same names as from the store

- **GIVEN** a server without a store, and one with the test store
- **WHEN** `list_folders`, `list_notes` and `get_note` are called on both
- **THEN** the fields of the first answer and its `missing_fields` together are the fields of the second one, and no field is in both

| Tool | `missing_fields` |
| ---- | ---------------- |
| `list_folders` | `is_hidden`, `parent_pk`, `sort_order` |
| `list_notes` | `account`, `locked`, `pinned`, `snippet`, `uuid` |
| `get_note` | `pinned`, `snippet`, `uuid` |

##### Example: date that Notes does not tell

- **GIVEN** a server without a store, and a note whose creation date Notes gives as a missing value
- **WHEN** `list_notes` is called
- **THEN** the note has `modified_at` and no `created_at`, and `created_at` is in `missing_fields`
