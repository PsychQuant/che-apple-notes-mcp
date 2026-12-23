## Problem

`update_note` 同時給標題與內文時，標題會變成內文的第一行；只給內文時，原本的標題也會不見。`redo` 走同一段 AppleScript，結果相同（#13）。

## Root Cause

Notes 在寫入內文時會用第一行當標題，而 `NoteScriptBuilder.updateNote` 先寫標題、後寫內文，也不管只給內文時原本的標題。

## Proposed Solution

- 先寫內文，再寫標題。沒有給標題時，寫入內文之前先讀出原本的標題，之後寫回。
- `note-undo` 加一條要求，工具說明與 README 寫明只給內文時標題不變。

## Non-Goals

- 不改 `create_note` 與 `undo` 的行為。
- 不分辨 Notes 給空白備忘錄的預設標題與使用者打的標題。

## Success Criteria

- 新的 Example 都有測試，改動之前會失敗；`make test-unit` 全部通過。
- 在 Notes 裡用新建的測試備忘錄試過更新、`undo` 與 `redo`。

## Impact

- Affected specs: note-undo
- Affected code:
  - New: Tests/CheAppleNotesMCPTests/NoteTitleTests.swift
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/NoteScriptBuilderTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoFixture.swift, CHANGELOG.md, README.md
  - Removed: (none)
