## Problem

`delete_note` 看資料夾時 Notes 太慢回答（-1712），錯誤只有號碼（#80）：沒有說什麼都沒刪，也沒有說再呼叫一次可能永久刪除。`deleted: false` 的說明有這句警告，但沒有 Example 與測試守住。

## Root Cause

看資料夾失敗時，`delete_note` 把 Notes 的錯誤原樣丟出去；只有「Notes 沒說是哪個資料夾」那一種有自己的說明。

## Proposed Solution

- 看資料夾失敗時，錯誤保留號碼，並說明沒有刪除、先到 Notes 看備忘錄在哪裡、再呼叫一次可能永久刪除。
- Notes 說沒有這一則（-1728）時不加警告。
- `deleted: false` 的警告寫進 Example 與測試。

## Non-Goals

- 改變 `delete_note` 什麼時候不看資料夾就刪除。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 看資料夾失敗時，`delete_note` 的錯誤帶警告

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
