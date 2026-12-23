## Problem

規格說 `update_note` 最後一次寫入之後不再問 Notes；內文的第一行就是標題時，還會讀一次標題（#60）。

## Root Cause

句子寫得比程式寬。

## Proposed Solution

改成標題寫好、或發現已經是要的那個之後，就不再問。

## Non-Goals

- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: 改寫一句

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: openspec/specs/note-undo/spec.md
  - New: (none)
  - Removed: (none)
