## MODIFIED Requirements

### Requirement: A folder name SHALL stand for every folder that has it

Two folders can have the same name, in two accounts or inside two other folders. `list_notes` with `folder` SHALL have the notes of every folder with that name, among the folders of `account` if that is given.

When the server reads the store, the other filters, the order and `limit` SHALL apply to the notes of all these folders together. Upper and lower case count in the name. A `folder_id` SHALL count instead of the name when both are given.

When the server has no store, Notes looks for the name, and it does not tell upper from lower case. The answer SHALL have the notes of every folder that Notes finds, up to `limit`, and a name that Notes does not find SHALL be the error of Notes. When the server has no store and the call has no `folder`, the answer SHALL have the notes of the folders named `Notes`, one of which each account can have.

#### Scenario: Several folders have the name

- **WHEN** `list_notes` is called with a `folder` that is the name of several folders
- **THEN** the answer has the notes of all of them, or of those of the account that is given

##### Example: same name in three places

- **GIVEN** the folder store with two more folders `Inbox`, one inside `Archive` with the note `Inner` and one in the account `Work` with the note `Office`, and a folder `inbox` with the note `Small`
- **WHEN** `list_notes` is called with the arguments of each row
- **THEN** the answer has the notes of the row

| Arguments | Notes |
| --------- | ----- |
| `folder` `Inbox` | `Groceries`, `Inner`, `Office` |
| `folder` `Inbox`, `account` `Home` | `Groceries`, `Inner` |
| `folder` `Inbox`, `account` `Work` | `Office` |
| `folder` `Inbox`, `limit` 2 | the two that were changed last, `Inner` and `Office` |
| `folder` `Inbox`, `folder_id` of the one in `Work` | `Office` |

##### Example: answer tells the account

- **GIVEN** the same store
- **WHEN** `list_notes` is called with `folder` `Inbox`
- **THEN** `Office` has the `account` `Work`, and `Inner` has `Home`

##### Example: script without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called with `folder` `Inbox`, in a second call with `folder` `Inbox` and `account` `Home`, and in a third one with `folder` `Inbox` and `limit` 2
- **THEN** the script of the first call reads the notes of every folder whose name is `Inbox`, that of the second one those of the account `Home`, and that of the third one stops after two notes; each asks Notes for the folder itself when there is none

##### Example: call without a folder and without the store

- **GIVEN** a server without a store
- **WHEN** `list_notes` is called without arguments, and with `folder` `Inbox`
- **THEN** Notes is asked for the folders named `Notes`, and for those named `Inbox`
