## Problem

#52 的第二輪審查找到四件事：

- 只改標題時，更新的 script 寫完還會問 Notes 這則備忘錄的 id。那時的 -1728 被說成「做了一部分」：標題本來就相同、什麼都沒寫時也一樣，和規格相反；只改標題的更新在 `undo` 時會留住步驟，規格沒有這個例外。
- 那條路沒有測試。
- Scenario「Write ends in an error」的 WHEN 排除了所有 -1728。
- CHANGELOG 沒有寫 `undo` 的改變。

## Root Cause

更新的 script 最後一行 `return id of n` 再問一次 Notes，但沒有呼叫端使用它的答案。

## Proposed Solution

- 更新的 script 寫完之後不再問 Notes，回傳呼叫時給的 id。
- 規格寫明這件事，WHEN 只排除第一個改動之前的 -1728。
- CHANGELOG 補上 `undo`。

## Non-Goals

- 重新建立備忘錄、與 `undo` 搬移的 script（#59）。
- 建立的 script：呼叫端需要新備忘錄的 id，所以一定要問。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `update_note` 寫完之後不再問 Notes

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/AppleScript/NoteScriptBuilder.swift, Tests/CheAppleNotesMCPTests/PartialWriteTests.swift, Tests/CheAppleNotesMCPTests/NoteTitleTests.swift, Tests/CheAppleNotesMCPTests/NoteUndoTextTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
