## Problem

情境「Redo meets an error」還寫著只有 -1728 表示什麼都沒做（#28）。

## Root Cause

清單放寬之後，這個情境沒有一起改。

## Proposed Solution

情境改說「錯誤表示什麼都沒做」，清單只寫在一個地方。

## Non-Goals

- 行為不變，程式已經這樣做。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `note-undo`: `redo` 遇到錯誤的情境

## Impact

- Affected specs: note-undo
- Affected code:
  - Modified: openspec/specs/note-undo/spec.md
  - New: (none)
  - Removed: (none)
