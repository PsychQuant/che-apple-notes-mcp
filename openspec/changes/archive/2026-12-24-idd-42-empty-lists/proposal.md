## Problem

空列表的情境寫「任何讀取工具」，但 `get_note` 收到空列表是錯誤（#42）。

## Root Cause

情境寫得比要求寬。

## Proposed Solution

情境指名 `list_notes` 與 `list_folders`，條件和要求的第一句一致。

## Non-Goals

- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 情境指名兩個工具

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: openspec/specs/notes-store-reading/spec.md
  - New: (none)
  - Removed: (none)
