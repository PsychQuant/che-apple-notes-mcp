## Problem

第二輪驗證：日期的 Example 把 Mac 時區的時刻與 UTC 寫成同一個數字（#77）。

## Root Cause

例子只在時區是 UTC 的 Mac 上成立。

## Proposed Solution

例子改寫成同一時刻的 UTC，並附 UTC+8 的值。測試本來就依這台 Mac 的時區計算，不必改。

## Non-Goals

- 改變程式：回答的日期是對的。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 日期例子的時區

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/WithoutStoreTests.swift
  - New: (none)
  - Removed: (none)
