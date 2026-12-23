## Problem

備忘錄的時間在一秒的最後 0.5 毫秒時，工具給的是下一秒，拿它當 `created_after` 或 `modified_after` 會漏掉這一則（#78 第一輪驗證）。

## Root Cause

`ISO8601DateFormatter` 先四捨五入到毫秒，才拿掉小數。

## Proposed Solution

給時間之前先捨去小數；`created_before` 與 `modified_before` 的說明寫明包含那一整秒。

## Non-Goals

- 讓工具給出或接受小數秒。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 工具給的時間不會晚於資料庫裡的時間

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DateFilterTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
