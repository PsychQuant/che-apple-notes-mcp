## Problem

帶了工具沒有的 `account` 或 `folder_id` 時，說明缺少哪些帳號的那段文字不見了。（#94）。

## Root Cause

判斷要不要附那段文字時，沒有看工具本身有沒有這兩個參數；清單則照 #49 的決定忽略它們。

## Proposed Solution

只有工具自己的 schema 有的參數才算數。

## Non-Goals

- 工具沒有的名稱在 MCP 上仍然忽略（#49），不改成錯誤。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 寫明工具沒有的參數不影響那段文字

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/OtherAccountsTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
