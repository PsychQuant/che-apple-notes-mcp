## MODIFIED Requirements

### Requirement: Note tools SHALL accept the ids that the read tools return

The `id` that `list_notes`, `list_notes_quick`, `search_notes` and `get_note` return SHALL be the store-form id, or the note UUID when the store does not tell its own UUID. `get_note`, `update_note`, `delete_note`, `move_note`, `prepare_share_note`, `move_notes_batch` and `delete_notes_batch` SHALL accept a store-form id, a note UUID, and an account-form id whose account owns the note with that PK, and SHALL hand the store-form id to Notes. An `x-coredata` id that is none of these SHALL be handed to Notes unchanged, because accounts outside iCloud use other stores and entity names. `get_share_metadata` SHALL accept the same forms for a note in the store. The batch tools SHALL hand each note to Notes once, however often and in whatever form it is named, because deleting a note a second time removes it permanently. Notes takes an id in any letter case, so two ids that would reach Notes and differ only in letter case SHALL count as one. An id of a folder or an account SHALL be rejected before anything is written, also when something follows its PK and in any letter case. The tools that hand an id to Notes SHALL reject one that has a character outside printable ASCII the same way: no id of Notes has one, and AppleScript leaves some of them out, so that Notes would get another id than the one that was checked. Without the permission to read the store, a UUID SHALL be rejected with the Full Disk Access message.

#### Scenario: Id from a list is used for a write

- **WHEN** a caller passes the `id` of a `list_notes` entry to a write tool
- **THEN** Notes receives the store-form id of that note

##### Example: accepted forms

- **GIVEN** the test store
- **WHEN** `delete_note` is called with each input
- **THEN** Notes receives the output

| Input | Id handed to Notes |
| ----- | ------------------ |
| the `id` in the `list_notes` output | `x-coredata://STORE-1/ICNote/p3` |
| `NOTE-3` | `x-coredata://STORE-1/ICNote/p3` |
| `x-coredata://ACCT-1/ICNote/p3` | `x-coredata://STORE-1/ICNote/p3` |
| `X-COREDATA://STORE-1/ICNote/p3` | `X-COREDATA://STORE-1/ICNote/p3` |
| `x-coredata://OTHER/ICNote/p3` | `x-coredata://OTHER/ICNote/p3` |
| `x-coredata://OTHER/IMAPNote/p3` | `x-coredata://OTHER/IMAPNote/p3` |

##### Example: batch tools

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` and `move_notes_batch` are called with ids `NOTE-3` and `x-coredata://ACCT-1/ICNote/p3`
- **THEN** each tool hands `x-coredata://STORE-1/ICNote/p3` to Notes once and reports a count of 1

##### Example: letter case

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with ids `x-coredata://STORE-1/ICNote/p3`, `x-coredata://store-1/icnote/p3` and `x-coredata://STORE-1/ICNote/P3`
- **THEN** it hands `x-coredata://STORE-1/ICNote/p3` to Notes once and reports a count of 1

#### Scenario: Id that cannot name a note

- **WHEN** a caller passes a folder id, an account id or an unknown UUID to a note tool
- **THEN** the tool returns an error and Notes receives nothing

##### Example: rejected ids

- **GIVEN** the test store
- **WHEN** `delete_note` is called with `x-coredata://STORE-1/ICFolder/p2`, with `x-coredata://STORE-1/ICFolder/p2/`, with `x-coredata://STORE-1/ICFolder/p2?x`, with `x-coredata://STORE-1/icfolder/p2`, with `x-coredata://STORE-1/ICAccount/p1` and with `NO-SUCH-NOTE`
- **THEN** each call fails and no delete reaches Notes

##### Example: characters that no id has

- **GIVEN** the test store
- **WHEN** `delete_notes_batch` is called with `x-coredata://STORE-1/ICNote/p3` and one of these: the same id with a NUL at the end, the same id with U+FEFF at the start, `x-coredata://STORE-1/ICFolder/p2` with a NUL after `ICFolder`
- **THEN** each call fails and no delete reaches Notes

#### Scenario: Note is read by its list id

- **WHEN** a caller passes the `id` of a `list_notes` entry to `get_note` and the store is readable
- **THEN** the answer comes from the store and not from AppleScript

##### Example: get_note by list id

- **GIVEN** the test store
- **WHEN** `get_note` is called with the `id` in the `list_notes` output
- **THEN** the answer has `uuid` equal to `NOTE-3` and no `source` field

#### Scenario: Share metadata is read by a list id

- **WHEN** a caller passes the `id` of a `list_notes` entry to `get_share_metadata`
- **THEN** the answer is that of the note's UUID

##### Example: share metadata by list id

- **GIVEN** the test store with an invitation for `NOTE-3`
- **WHEN** `get_share_metadata` is called with the `id` in the `list_notes` output and with `x-coredata://OTHER/ICNote/p3`
- **THEN** the first answer has `isShared: true` and the second call fails

### Requirement: get_note SHALL say what it cannot give without the store

When the answer of `get_note` comes from AppleScript, `folder` SHALL be the folder that holds the note and `account` the account that holds that folder, also for a folder inside a folder; both SHALL be empty when Notes does not tell them or answers the question with an error. A body SHALL be returned whatever characters it has. The answer SHALL have `locked`; for a locked note it SHALL have no `body_html` and no `body_text`, so that it does not look like an empty note.

#### Scenario: Store is not readable

- **WHEN** `get_note` is called without Full Disk Access
- **THEN** the answer tells a locked note from an empty one

##### Example: locked note without the store

- **GIVEN** no permission to read the store, and Notes reports note PK 3 as password protected
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: true`, the title, and neither `body_html` nor `body_text`

##### Example: folder cannot be read

- **GIVEN** no permission to read the store, and a Notes that answers the question for the folder of note PK 3 with error -1728
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has the title, and `folder` and `account` are empty

##### Example: body with a tab

- **GIVEN** no permission to read the store, and note PK 3 with a tab in its body
- **WHEN** `get_note` is called with `x-coredata://STORE-1/ICNote/p3`
- **THEN** the answer has `locked: false` and the body with its tab
