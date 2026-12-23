## Problem

伺服器沒有 SQLite 資料庫可讀時（例如沒有 Full Disk Access），`list_notes` 與 `list_folders` 向 Notes 要清單。Notes 回答空清單時，整個伺服器行程停掉，記憶體裡的 undo 歷史也一起消失。最平常的情況是用 `list_notes` 列一個沒有備忘錄的資料夾。

## Root Cause

`NotesController.runReturningList` 的迴圈範圍是 `1...max(desc.numberOfItems, 0)`。清單是空的時候，這是 `1...0`，Swift 的閉區間不能是空的，行程因此停掉。

## Proposed Solution

- 清單是空的時候不建立範圍，回傳空清單。

## Non-Goals

- `create_notes_batch` 給空陣列時已經不經過這個迴圈（#21），行為不變；只加一個測試守住。
- 找不到資料夾時 Notes 的錯誤照舊。

## Success Criteria

- 新的 Example 有測試，修正前讓行程停掉、修正後通過；`make test-unit` 全部通過。

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NotesController.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/EmptyListTests.swift
  - Removed: (none)
