## ADDED Requirements

### Requirement: A folder name SHALL stand for every folder that has it

Two folders can have the same name, in two accounts or inside two other folders. `list_notes` with `folder` SHALL have the notes of every folder with that name, among the folders of `account` if that is given, and its other filters, its order and its `limit` SHALL apply to all of them together. Upper and lower case count when the server reads the store. `folder_id` names one folder. Without the store, the answer SHALL have the notes of every folder that Notes finds for the name, and a name that Notes does not find is the error of Notes.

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
- **WHEN** `list_notes` is called with `folder` `Inbox`, and with `account` `Home` too
- **THEN** the script reads the notes of every folder whose name is `Inbox`, in all accounts and in the account `Home`, and asks for the folder itself when there is none
