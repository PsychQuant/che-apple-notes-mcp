## Problem

`folder` 與 `folder_id` 的兩個情境寫得太寬，照字面會互相矛盾（#75）。

## Root Cause

情境沒有提到另一個參數。

## Proposed Solution

一個限定沒有 `folder_id` 的呼叫，一個改成「不論有沒有資料夾叫這個名稱」。

## Non-Goals

- 行為不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 兩個情境的範圍

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: openspec/specs/notes-store-reading/spec.md
  - New: (none)
  - Removed: (none)
