## Problem

#24 的第一輪審查：看資料夾沒有成功時不刪除的幾個分支（`undo` 新增、`redo` 刪除、`delete_notes_batch`）沒有測試守住，改壞後會謊報成功而測試仍全過。另有兩條規格對「讀資料夾逾時」說法不同，而且 script 把「不知道上層是什麼」當成已在「最近刪除」。

## Root Cause

測試的替身一開始就讓讀取失敗，`redo` 停在前面的讀取，走不到新 script 的分支；`undo` 新增則沒有這種測試。舊的表格列寫於看與刪還是兩段 script 的時候。

## Proposed Solution

- 每一個「看了但不能刪」的分支都有 Example 與測試。
- 舊表格列的步驟改成 script 現在問的第一件事：有沒有這則備忘錄。
- 上層是 `missing value` 時，script 答「資料夾不明」。

## Non-Goals

- 改變三個工具的回答。

## Success Criteria

- 把每一個分支各改壞一次，測試都會失敗；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 看資料夾沒有成功時的回答

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift
  - New: (none)
  - Removed: (none)
