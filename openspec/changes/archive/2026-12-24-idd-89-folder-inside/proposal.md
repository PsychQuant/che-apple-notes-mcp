## Problem

`delete_folder` 只看資料夾自己有沒有備忘錄，不看裡面有沒有別的資料夾。一個自己沒有備忘錄、但有子資料夾的資料夾，仍會交給 Notes 刪除（#89）。

## Root Cause

`NoteScriptBuilder.deleteFolder` 的腳本只比較 `count of notes`。

## Proposed Solution

腳本再問 `count of folders`，大於 0 就以錯誤結束，不刪除。讀不到數量時腳本在那裡結束，也不刪除。不必知道 Notes 會怎麼處理子資料夾。

## Non-Goals

- 刪除資料夾與它裡面的東西。
- 把資料夾的刪除放進 `undo`。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: `delete_folder` 只刪裡面什麼都沒有的資料夾

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md, README.md, mcpb/manifest.json
  - New: Tests/CheAppleNotesMCPTests/DeleteFolderTests.swift
  - Removed: (none)
