# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.7.0] - 2026-12-26

### Fixed

- A text in the form of a data URL, such as `data: 5, 6`, arrives as it was sent. The call was refused before, because the old MCP library decoded such a text.
- `make release-signed` no longer stops after Apple accepted the program because the Mac does not know it yet. The step `notarize` asks again every 30 seconds, for up to 15 minutes. When the time is over, the error says that Apple accepted the program and which step to run later. What the tools do does not change. (#109)

### Added

- MCP 2026-07-28, next to the older versions.

### Changed

- **macOS 15 is required**, because swift-sdk 1.0 needs it. 0.6.0 is the last version for macOS 13 and 14.
- An idle server no longer wakes up. It used to look for input every 10 ms, once for each open client session.
- swift-sdk 1.x through [che-mcp-kit-swift](https://github.com/PsychQuant/che-mcp-kit-swift), and Swift 6 language mode. Building needs Swift 6.2.3.

## [0.6.0] - 2026-12-24

Some calls that reported success before are refused now, for example a `delete_note` when the server cannot find out where the note is, and calls with an argument of the wrong type; "Changed" lists them. This version adds no tools.

### Changed

- `delete_note` deletes nothing when it cannot find out where the note is, because the read failed or Notes did not tell the folder. The call is an error that says so and what to do: look in Notes where the note is, then try again later or delete it there. It deleted the note all the same before, and that was permanent when the note was in Recently Deleted, for example after a first `delete_note` whose answer came too late. A note that Notes says is in Recently Deleted is still deleted permanently. `redo` and `delete_notes_batch` were like this already. (#98)
- An argument that has to be a number, a switch or a list and has another type is an error that names the argument, and nothing is done. `limit`, `pinned`, `locked`, `shared`, `include_body` and `keywords` counted as not given then, so `list_notes` with `"limit": "1"` answered with every note. `notes` and `ids` were refused before; only the text of the error is new. This holds over MCP and with `--cli`, where for example `--limit abc` and `--pinned 1` are refused now. A client that sends a number as text has to send it as a number. (#72, #49)
- With `--cli`, input that the tool cannot use is an error, and nothing is done. A word that belongs to no option was skipped: `create_note --title My note` made a note with the title `My`. So was a name that the tool does not have, for example `--limt 5`, as an option and in the JSON on the standard input, and options without the name of a tool next to such JSON. The same holds for a word in front of `--cli`, an option that is given twice, a field that an entry of `notes` does not have, and a field next to `tool` and `arguments` in the JSON. (#49)
- `match_mode`, `sort` and `range` with a value that is not one of their choices are errors that name the choices, over MCP and with `--cli`. `match_mode` `ALL` searched as `any`, and `sort` `ascending` sorted as `desc`. Only the text of the error is new for `range`. (#49)
- `search_notes` refuses a list or an object among its `keywords`. It searched for the other ones only. (#49)
- With `--cli`, JSON on the standard input whose `arguments` is not an object is an error. The tool ran as if it was called without arguments. (#74)
- A `limit` below 0 is an error in `list_notes`, `list_notes_quick` and `search_notes`, over MCP and with `--cli`. With Full Disk Access it counted as no limit, so the answer had every note; without it, `list_notes` answered with none. (#86)
- `delete_folder` refuses a folder that has another folder in it, and deletes nothing. It looked at the notes of the folder only, and what Notes does with a folder inside a deleted one, and with its notes, is not known. When Notes does not tell how many folders are inside, nothing is deleted either. (#89)
- Without Full Disk Access, `list_notes` refuses `folder_id`, `pinned`, `locked`, `sort`, the four date filters and `include_body` `true` with an error that names the argument, as it did for `shared`. It left them out and answered with the first notes of the folder. (#11)
- Without Full Disk Access, the notes of `list_notes` have `created_at` and `modified_at`, as with it, and no longer `creation_date` and `modification_date`. In `list_notes` and `get_note` these are dates such as `2030-01-01T00:00:00Z` now, which the date filters take; they were texts in the language of the system. Each folder and note that Notes gives has `missing_fields`, with the names of the fields that only the store can fill. (#11, #77)

### Added

- `make release-signed` makes the files of a release: it builds the program for arm64 and x86_64, signs it with a Developer ID and the hardened runtime, sends it to Apple for notarization, and packs it. A step that cannot do its work stops and says why. The steps of 0.3.0 to 0.5.0 were done by hand. What the tools do does not change. (#8, #104, #106)
- `Package.resolved` is in the repository, and `make release-signed` builds with the versions in it and no others. A build in a clean copy took the newest versions that `Package.swift` allows. No version changes with this. (#103)
- `make` no longer runs a build when it reads the Makefile, only for a target that needs to know the flags for it. `make clean` does not build first. (#8)

### Fixed

- `list_folders`, `list_notes`, `list_notes_quick` and `search_notes` name the accounts whose folders and notes they do not have, for example IMAP and Exchange accounts, which Notes keeps outside the store that this server reads. Nothing said so before. The names are a second text after the list, and on the standard error with `--cli`; the list is as it was. With Full Disk Access the server reads them from the second database of Notes, which it opens for reading only. The error of `list_notes` for an unknown folder names them too. (#37)
- That second text is also there when `search_notes` or `list_notes_quick` is called with `account` or `folder_id`, or `list_folders` with `folder_id`. The tools do not have these arguments, so the list was not limited by them, but the text was left out. (#94)
- The description of `undo` and the README say that Notes did not confirm a change, as the answers do. The README names the three ways in which that happens: an error, an answer that comes too late, and a new note without its id. (#96, #100)
- Without Full Disk Access, a note or folder with a tab in its name is in the lists. It was left out. A row that cannot be read is an error now. (#44)
- The server opens the Notes store when a call needs it, and tries again at the next call when that fails. It tried once, at its start, and after any failure, for example a store that was locked for a moment, it worked as if it had no Full Disk Access until it was restarted. Only a missing permission leads to the lists from Notes and to the message about Full Disk Access now. Any other failure is an error with the reason that SQLite gives, also for the lists, which came from Notes then without a word. A change that has to look an id up, as for the id of a note, is refused with this reason, and nothing is changed. `--setup` gives the reason too. (#40)
- `list_notes` with a `folder` whose name several folders have lists the notes of all of them. It listed those of the first one only, and nothing said that there were others. `account` narrows it to one account, and `folder_id` names one folder. The other filters, the order and `limit` apply to all these notes together. Without Full Disk Access the notes of every such folder are listed too, also when `folder` is not given: the folder is `Notes` then, and each account can have one. There, only `account` and `limit` count, and `shared` is refused, as before, and Notes does not tell upper from lower case in the name. (#38)
- `update_folder`, `delete_folder` and `prepare_share_folder` accept the `id` that `list_folders` gives with Full Disk Access. Notes does not know this id, so each call with it failed. When no folder in the store has such an id, the error is `folder not found` and Notes is not asked; when two have it, the error says so and gives another id for each of them if the store has one. Without Full Disk Access such an id is refused with that reason. An `x-coredata` id, as `create_folder` gives it, goes to Notes as before. (#22)
- `list_notes` with a `created_before` or `modified_before` that is the time that the tools give for a note has this note. It was left out when its time in the store is a part of a second later. The range has the whole last second now. A note of the last half thousandth of a second got the next second as its time, so `created_after` and `modified_after` could leave it out; the fraction is left out now and not rounded. (#78)
- With `--cli <tool>`, the value of an option reaches the tool also when it is `-v`, `--version`, `-h`, `--help` or `--setup`. `create_note --title -v` printed the version and made no note. In any other place the program still takes these five for itself. (#50)
- When Notes answers too late (`-1712`), or fails in another way, while `delete_note` looks where the note is, the error now says that nothing was deleted and that another `delete_note` could delete the note permanently. It had only the number. (#80)
- When `undo` does not make a note again because of a later delete of it, the `reason` now says that the note may be in the folder from which the later delete took it. It said "its folder", which was the wrong one when the note was moved between the two deletes. (#82)
- When Notes was not asked, because macOS does not let this server ask it (`-1743`), because it is not running (`-600`) or because a script does not compile, the error no longer says that the change may have been made, and `undo` goes on with the change before it. (#28)
- When `undo` makes a deleted note again, only the id of the note is replaced in the other steps. A folder with that id in its name was named wrongly in the description of a move. (#64)
- When Notes answers with an empty id for a new note, `create_note`, `create_notes_batch` and `undo` say that the note may have been made. They took the empty text for the id. This was not seen in Notes. (#64)
- An MCP call with a text that the library decoded as data, deep inside lists and objects, is refused at once. Each level took twice the time of the one before; the arguments of the tools have two levels at most. (#55)

### Known issues

- A note whose folder Notes never tells can only be deleted in Notes: `delete_note` ends in an error each time, and `delete_notes_batch` stops at it. This was not seen in Notes, only with a test double. (#98)
- With 0.1.0, writes to older notes that iCloud had synced from another device were reported to fail with `Can't get note id`. This was not checked again. (#7)
- Nobody has checked yet, on a Mac that has not given the permission, that macOS shows its dialog for Notes when the signed program asks for the first time, and that the answer lasts with the next release. (#102)
- The full list is in the [open issues](https://github.com/PsychQuant/che-apple-notes-mcp/issues).

## [0.5.0] - 2026-12-24

Arguments that a tool cannot use are errors now, and `delete_note` no longer loses a note that has just gone to Recently Deleted. Some calls that reported success before are refused: read "Changed" first. This version adds no tools.

### Changed

- A list or an object for an argument that has to be text is an error that names the argument, and nothing is done. It counted as not given: `create_note` made a note without its body and reported success, `update_note` changed only the title, and `create_notes_batch` made notes that were `Untitled`, empty or in the default folder. `list_notes` left out the filter, so it answered with the notes of every folder. This holds for every tool, over MCP and with the JSON that `--cli` takes, on the standard input or as the value of an option such as `--notes`. (#54, #35)
- `list_notes` with a `created_after`, `created_before`, `modified_after` or `modified_before` that it cannot read is an error that names the argument. It left out the filter and answered with the notes of every date, also for a date without a time such as `2030-01-01`. The date needs a time and a time zone, for example `2030-01-01T00:00:00Z`. (#34)
- `delete_note` no longer removes a note permanently that goes to Recently Deleted, by hand in Notes or by sync, just after the tool read it. It said that `undo` was available, although the note was gone. Now the note stays in Recently Deleted, and the answer has `deleted: false` with a `reason`. When Notes does not tell the folder at that point, the call is an error and nothing is deleted. A note that is in Recently Deleted when the tool reads it is still deleted permanently. (#69)

### Fixed

- `undo` no longer makes a deleted note a second time when the history has two deletes of it. When Notes answered with an error while `undo` made the note again, an older `delete_note` of the same note could make it once more. Now `undo` of the older one answers `undone: false` with the title and body of that time. (#66)

### Known issues

- When Notes answers too late (`-1712`) while `delete_note` looks where the note is, the error does not say that nothing was deleted, or that another `delete_note` can be permanent. If the note went to Recently Deleted in the meantime and Notes is still too slow, another call deletes it for good. After such an error, look in Notes first. Seen with a test double, not in Notes. (#80)
- When `undo` does not make a note again because of a later delete of it, the `reason` says to look in its folder. If the note was moved between the two deletes, it can be in the folder of the later delete. (#82)
- Over MCP, an argument that is not text and has a wrong type still counts as not given, for example `"limit": "1"`. (#72)
- `list_notes` with `created_before` or `modified_before` leaves out the note whose own time is given, because the times that the tools give have no fraction of a second. (#78)
- `list_notes` with the name of several folders looks at the first one only; `folder_id` names one folder. (#38)
- With Full Disk Access, `list_folders` and `list_notes` do not have the folders of accounts that Notes shows but that are not in its database. (#37)
- The folder tools do not accept the id that `list_folders` returns with Full Disk Access. (#22)
- Without Full Disk Access, some reads ignore filters or return fewer fields (#11), and a note or folder with a tab in its name is left out of the lists (#44).
- When the server cannot open the Notes database at its start, for whatever reason, it works as if it had no Full Disk Access until it is restarted. (#40)
- With `--cli`, a value that cannot be used, such as `--limit abc`, is ignored (#49), an option whose value is `-v`, `--version`, `-h`, `--help` or `--setup` is taken for that program option (#50), and JSON on the standard input whose `arguments` is not an object runs the tool without arguments (#74).
- With 0.1.0, writes to older notes that iCloud had synced from another device were reported to fail with `Can't get note id`. This was not checked again. (#7)
- The full list is in the [open issues](https://github.com/PsychQuant/che-apple-notes-mcp/issues).

## [0.4.0] - 2026-12-23

Corrections in the read tools, `update_note`, `undo` and `redo`, and `list_folders` works on macOS 27.4 again. Some calls behave differently: read "Changed" first. This version adds no tools.

### Changed

- `update_note` with a body alone keeps the title of the note. Before, Notes took the first line of the new body as the title. A call that counted on that has to give `title` now. With a title and a body, the note gets the given title, which the first line of the body replaced before. An empty `title` leaves the note without a title. `redo` of an update does the same. (#13)
- `list_notes` with a `folder` that does not exist is an error that names the folder. It answered with the notes of every folder. (#31)
- `list_folders` leaves out deleted folders, and `list_notes` with `folder` does not look at them. The Notes store keeps the rows of deleted folders, so the list had folders that Notes does not show, and for a name that a deleted folder also has, the answer could be an empty list. (#30)
- A read of the Notes store that fails is an error with the message of SQLite. It counted as the end of the rows, so with a store that was locked or damaged the read tools answered with an empty or shorter list, a note without its body, or `isShared: false`. `get_note` does not ask Notes instead when such a read fails. The tools that change notes said that the note does not exist; now they stop with the error before anything is changed, also in a batch. (#33)
- An MCP call with a text that has the form of a data URL, such as `data:text/plain,hello` or `data: 5, 6`, is an error that names the argument, and nothing is done. The MCP library decodes such a text as data, and the tools took it as not given: `create_note` made a note without the body and reported success, `update_note` left the old body, and `list_notes` lost the filter. (#48)
- `move_notes_batch` and `delete_notes_batch` refuse an entry of `ids` that is not text, for example a null, before any note is changed. An MCP call left out a null, a list or an object without a word. (#23)
- With `--cli`, a JSON null counts as not given, as in an MCP call. It counted as an empty text: `update_note` with `body_text: null` emptied the note, `list_notes` with `account: null` found nothing, a null in the `keywords` of `search_notes` found every note, and `create_note` refused a `body_html` next to a `body_text` that was null. (#23)
- With `--cli`, an option that takes text keeps it as typed. `--folder 007` looked for a folder `7`, `--title 1.50` made the title `1.5`, and the filter `--folder "[2024]"` was dropped. (#23)
- `undo` no longer passes over a change that Notes answered with an error, for example too late, although it may have made it. The history had no step for such a change, so `undo` reverted an older one that had nothing to do with it. Now it stops there, changes nothing and says that the outcome is not known; another `undo` reaches the older change. The error of the call says that the change may have been made and has the old title and body, also with `--cli`, which therefore reads a note before it changes it. The same holds for `redo`. (#16)
- When Notes says that a note does not exist after `update_note` wrote its body, or after `create_note` or `create_notes_batch` made it, the call no longer looks as if nothing had been changed. It ends like the other changes whose outcome is not known. An `undo` that wrote the old body and then stopped in this way returns the error and can be called again. Before, it answered that the note no longer exists, and could not be. (#52)
- `undo` after `redo` restores the note as it was just before the `redo`. It wrote back the title, the body or the folder from before the first change, so a change that was made in Notes between `undo` and `redo` was lost, and both calls reported success. `redo` now reads the note first, and changes nothing when Notes does not tell what `undo` would need: the answer is `redone: false` with a `reason`, or an error. (#17)

### Fixed

- `list_folders`, and `list_notes` with `folder`, work on macOS 27.4. They failed with `no such column: f.ZISHIDDENNOTECONTAINER`, because the Notes store no longer has that column. Without it, `is_hidden` is `false` for every folder. (#12)
- `list_folders` is right in the first call after the column for hidden folders was added or removed while the server was running. (#33)
- An empty list from Notes no longer stops the server. Without Full Disk Access, `list_notes` for a folder without notes ended the process, and the undo history was lost with it. (#15)
- Calls that read the Notes store at the same time no longer stop the server. They used one SQLite connection without taking turns, so two overlapping calls of `get_note` could end the process, and the undo history was lost with it. Now one call reads after the other, and a read that fails keeps its own error. (#19)
- When `undo` of a delete made the note again, because it was gone from Recently Deleted, `redo` and the other steps of the history go on with the new note. They named the old one: `redo` ended in an error, and `undo` of an older change answered that the note no longer exists. (#14)
- `undo` of a delete no longer makes the note twice. When the note was gone from Recently Deleted and Notes answered with an error after it made the note again, only a timeout counted as "it may have been made"; after another error the step stayed, and the next `undo` made a second note. Now every such error ends in `undone: false` with the old title and body. When Notes does not find a note under its old id just after `undo` moved it back, that is no longer an error either: `undo` answered that the note no longer exists, or made it again. (#59)
- `undo` of a create, `redo` of a delete and `delete_notes_batch` no longer lose a note that goes to Recently Deleted, by hand in Notes or by sync, just after they looked where it is. They asked for the folder with one script and deleted with another one, and Notes removes a note for good when it is deleted while it is in Recently Deleted. Now one script looks and deletes. (#24)

### Known issues

- `create_note` and `update_note` drop a text argument that is an array or an object and report success: a note without the body, or the old body. With `--cli`, a text such as `[1, 2]` counts as an array. (#54)
- `delete_note` can remove a note permanently when it goes to Recently Deleted just after the tool read it, and the answer still says that `undo` is available. Seen with a test double, not in Notes. (#69)
- `undo` can make a deleted note a second time when the history has two deletes of the same note. Seen with a test double, not in Notes. (#66)
- After `move_note` took a note out of Recently Deleted, `undo` asks Notes to move it back there. Whether Notes does that was not tried; if it refuses, `undo` cannot reach the older steps. (#62)
- `list_notes` drops a date filter that it cannot read, also a date without a time such as `2030-01-01`, and answers with the notes of every date. Give a full ISO 8601 date with a time and a time zone. (#34)
- `list_notes` with the name of several folders looks at the first one only; `folder_id` names one folder. (#38) It drops a `folder` that is an array or an object. (#35)
- With Full Disk Access, `list_folders` and `list_notes` do not have the folders of accounts that Notes shows but that are not in its database. (#37)
- The folder tools do not accept the id that `list_folders` returns with Full Disk Access. (#22)
- Without Full Disk Access, some reads ignore filters or return fewer fields (#11), and a note or folder with a tab in its name is left out of the lists (#44).
- When the server cannot open the Notes database at its start, for whatever reason, it works as if it had no Full Disk Access until it is restarted. (#40)
- With `--cli`, a value that cannot be used, such as `--limit abc`, is ignored (#49), and an option whose value is `-v`, `--version`, `-h`, `--help` or `--setup` is taken for that program option (#50).
- With 0.1.0, writes to older notes that iCloud had synced from another device were reported to fail with `Can't get note id`. This was not checked again. (#7)
- The full list is in the [open issues](https://github.com/PsychQuant/che-apple-notes-mcp/issues).

## [0.3.0] - 2026-12-23

`undo`, `redo` and the batch tools could lose notes or report success when nothing was done. This version fixes that. It adds no tools.

### Fixed

- `undo` after `delete_note`, `update_note` or `move_note` now restores the note. Before, it could report `undone: true` and change nothing, or lose the body, because the id that `list_notes` returns could not be looked up when the old state was read. (#10)
- `list_notes`, `get_note` and `search_notes` return the id that Notes.app uses (the store UUID, not the account identifier), so an id from a read tool works in the write tools, and `get_note` finds a note by that id in SQLite. (#10)
- AppleScript runs on the main thread. From another thread, Notes.app's answer could arrive many seconds late, or not before the timeout. (#10)
- Tools that change notes, and `undo` and `redo`, run one at a time. Calls that overlapped could mix up the undo history. (#10)
- `delete_notes_batch` and `move_notes_batch` take each note once, also when its ids differ in letter case. A note that was named twice was deleted twice, and the second time permanently. (#10)
- `update_note` in an MCP call with a null body no longer empties the note. (#10)
- `undo` of `create_note` no longer deletes a note that is already in Recently Deleted, which would remove it permanently, and a `redo` that is refused or ends in an error adds no step to undo and leaves nothing to redo. (#10)
- `redo` of `delete_note` no longer deletes a note that is already in Recently Deleted, which removed it permanently. It answers `redone: false` with a `reason`, also when Notes does not tell the folder of the note. (#18)
- `delete_notes_batch` no longer deletes a note that is already in Recently Deleted. A batch that stopped at an error could be called again, and that removed the notes it had deleted before permanently. Such a note stays there, and the answer names it in `already_in_recently_deleted`. (#21)
- `create_notes_batch`, `move_notes_batch` and `delete_notes_batch` say what was done when they stop at an error: which items were done, which one failed and which were not tried. (#21)
- `move_note` no longer reads a note after it moved it. When that read failed, a note that was moved was reported as not moved. (#21)
- Notes that `create_notes_batch` made before it stopped at an error can be undone. They were not in the undo history, so `undo` reverted an older write. (#21)
- Long texts can be written: a body of about 4,500 lines or more made AppleScript stop with "Stack overflow". (#10)
- A quotation mark followed by a combining mark is escaped. It ended the text early, and the rest was read as AppleScript. (#10)

### Changed

- `undo` of `delete_note` moves the same note back from Recently Deleted and keeps its id. A new note is made only when the original is gone; the result then has `restored_as`.
- `update_note`, `delete_note` and `move_note` return `undo_available`, and `undo_unavailable_reason` when it is `false`. `undo_limit` says what undo does not bring back. It speaks of attachments with every replaced body, whether or not the note had any.
- `get_note` finds the id that `create_note` returns in SQLite, so with Full Disk Access its `body_html` is the SQLite approximation, without formatting, and can lag a few seconds behind a write.
- `get_note` without Full Disk Access returns `locked` and leaves out the body of a locked note. `account` is the account, also for a note in a folder inside a folder, and a body can contain a tab.
- `get_share_metadata` also takes the `id` of a note.
- `undo` returns `undone: false` with a `reason` when the old state cannot be restored. An error that can pass, such as a timeout or a created note whose folder Notes does not tell, keeps the operation so that `undo` can be tried again. When a note that was updated or deleted is gone, the answer has its old title and body, if they could be read.
- Note tools also accept the note's `uuid`, and reject folder and account ids and ids with a character outside printable ASCII.
- `update_note` without a title and a body is an error. It answered `updated: true` and changed nothing.
- `create_notes_batch`, `move_notes_batch` and `delete_notes_batch` take their items one at a time and stop at the first one that fails. Before, each call was one script for the whole batch. (#21)
- `delete_notes_batch` is slower, because it looks where each note is before it deletes it. For 50 notes it took 4.1 seconds instead of 1.1 on one Mac, and `move_notes_batch` 1.9 instead of 1.1. `create_notes_batch` took about the same. (#21)

### Distribution

- The binary runs on Apple silicon and on Intel. The binary of 0.2.0 was for Apple silicon only.
- The released binary is signed with a Developer ID, uses the hardened runtime and is notarized by Apple. Releases up to 0.2.0 were ad-hoc signed. macOS can ask again for access to Notes, and Full Disk Access may have to be granted again, because the signature is a different one.

### Known issues

- On macOS 27, `list_notes` with a `folder` filter fails with `no such column: f.ZISHIDDENNOTECONTAINER`. `list_folders` uses the same query. `list_notes` without the filter works. (#12)
- Two read calls that overlap can stop the server, and the undo history is lost with it. (#19)
- Without Full Disk Access, `list_notes` for a folder without notes stops the server. (#15)
- With `--cli`, a JSON null counts as an empty text: `update_note` with a null body empties the note, and `--cli` has no undo. (#23)
- `update_note` with a title and a body: the title becomes the first line of the body. (#13)
- A write that times out after Notes did it is not in the undo history, so the next `undo` reverts an older write. (#16)
- `redo` followed by `undo` overwrites an edit that was made in between. (#17)
- The folder tools do not accept the id that `list_folders` returns with Full Disk Access. (#22)
- The batch tools leave out entries of `ids` that are not text without saying so. (#27)
- Without Full Disk Access, some reads ignore filters or return fewer fields. (#11)
- The full list is in the [open issues](https://github.com/PsychQuant/che-apple-notes-mcp/issues).

## [0.2.0] - 2026-04-22

### Added (Apple Notes Sharing, fully spec-driven)

- **6 new tools** for CloudKit share visibility + creation assistance:
  - `get_share_metadata` — reads ZICINVITATION row (shareURL, invitation counts, receivedDate, serverShareDataPresent) without deserializing the CKShare BLOB
  - `prepare_share_note` / `prepare_share_folder` — activate Notes.app, focus target, trigger `File → Share Note...` / `Share Folder...` menu so the user completes invitations manually (spec forbids auto-fill)
  - `list_folders` / `list_notes` / `search_notes` accept an optional `shared: bool?` filter
- **Read tools emit `shared: Bool`** on every folder and note (derived from AppleScript `shared` property + SQLite heuristic on `ZSERVERSHAREDATA` / `ZZONEOWNERNAME`)
- New capabilities `apple-notes-sharing-metadata` + `apple-notes-sharing-workflow` in `openspec/specs/`

### Changed

- `NotesStoreReader.getShareMetadata` uses a two-stage lookup: `ZICINVITATION` row (if exists) → heuristic fallback (`ZSERVERSHAREDATA IS NOT NULL OR ZZONEOWNERNAME IS NOT NULL`).
- `SQLQueries.listFolders` split into `listFoldersBase` + `listFoldersOrderSuffix` so the shared filter inserts predicates via composition instead of a fragile `replacingOccurrences` anchor search.
- `sharedRootObjectHeuristic` SQL now filters by `Z_ENT IN (:noteEntityID, :folderEntityID)` to defend against theoretical UUID collision across entity kinds.
- `handleGetShareMetadata` rejects AppleScript-URL-form identifiers (`x-coredata://…`) loudly with a `invalidArgument` error pointing callers at the raw `uuid` field, instead of silently returning `{isShared: false}`.
- AppleScript fallback path for `list_folders` / `list_notes` now throws `featureRequiresSQLite("…shared filter")` when the `shared` param is set but FDA is unavailable; previously dropped the filter silently.
- `deleteFolderRemovesAnEmptyFolder` E2E assertion switched from raw-string `contains` to `JSONDecoder` (the server uses prettyPrinted output, so `"deleted":true` never matched — regression since v0.1.0).

### Explicitly NOT Implemented (spec SHALL NOT)

- `create_share_link`, `invite_participant`, `revoke_share`, `list_participants` — Notes.app's CloudKit container is private; no public API path exists. The workflow-helper pair is the intended escape valve.

### Tests

- **112 unit tests** (up from 86 at v0.1.0) including new `NotesStoreReaderTests` (4 integration tests against temp SQLite fixtures) and `ServerHandlerTests` (5 handler error-path tests via a new `init(sqlite:)` test seam).
- **11 E2E tests** (up from 7), adding `ShareMetadataE2ETests`.

### Known Limits (carried from v0.1.0)

- Locked notes: body decode skipped (AES-encrypted)
- Pin/unpin writes: AppleScript limitation

## [0.1.0] - 2026-04-21

### Added

- Initial release
- **Dual-track architecture**: SQLite fast read + AppleScript safe write
- **18 MCP tools**:
  - Folders: `list_folders`, `create_folder`, `update_folder`, `delete_folder`
  - Notes: `list_notes`, `list_notes_quick`, `get_note`, `create_note`, `update_note`, `delete_note`, `move_note`
  - Search: `search_notes`
  - Batch: `create_notes_batch`, `move_notes_batch`, `delete_notes_batch`
  - Undo/Redo: `undo`, `redo`, `undo_history`
- **Body dual-track**: `body_text` or `body_html` input; both returned on read
- **Capability detection**: auto-probe Full Disk Access at startup, fall back to AppleScript for reads when denied
- **Account disambiguation**: `account` parameter for folder name collisions across iCloud / On My Mac
- `--cli` mode for direct tool invocation without MCP server
- `--setup` mode: probe FDA + trigger Automation permission dialog
- `--version` / `--help`

### Known Limits (v0.1.0)

- Locked notes: body decode skipped (AES-encrypted)
- Pin/unpin writes: AppleScript limitation
- Attachment writes: not supported
- Body HTML from SQLite: plaintext-fidelity only; v0.2.0 will render attribute runs
- 1 MB body cap
