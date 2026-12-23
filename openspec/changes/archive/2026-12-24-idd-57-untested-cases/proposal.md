## Problem

結果不明的寫入有兩種情形沒有測試，README 有兩列說得不夠準（#57）。

## Root Cause

#16 的最後一輪留下來的。

## Proposed Solution

補 Example 與測試，改 README 兩列。

## Non-Goals

- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 兩個 Example

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/UnknownOutcomeTests.swift, README.md
  - New: (none)
  - Removed: (none)
