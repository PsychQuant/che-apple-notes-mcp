## Problem

#69 的第一輪審查：Notes 不說資料夾時，`delete_note` 停下並說「可以再呼叫一次」。照做時，如果備忘錄已在「最近刪除」或 Notes 仍不說資料夾，會永久移除它。

## Root Cause

這句話沿用自 `undo`。`undo` 每次都用會看資料夾的 script，重試是安全的；`delete_note` 讀到備忘錄在「最近刪除」、或讀不到資料夾時，會直接刪除。

## Proposed Solution

- 訊息改成：先在 Notes 看備忘錄在哪裡，因為再呼叫一次可能永久刪除它。

## Non-Goals

- 改變 `delete_note` 什麼時候刪除。

## Success Criteria

- 測試檢查這一則錯誤有警告；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 資料夾不明時的錯誤要警告再呼叫一次可能是永久刪除

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DeleteRaceTests.swift
  - New: (none)
  - Removed: (none)
