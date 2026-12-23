## Problem

小於 0 的 `limit` 沒有被拒絕。有資料庫時它等於沒有上限，回答裡有每一則備忘錄；沒有資料庫時 `list_notes` 一則也不回（#86）。

## Root Cause

三個有 `limit` 的工具都把整數直接交下去。SQLite 把 `LIMIT -1` 當成沒有上限；AppleScript 的迴圈在 `0 ≥ -1` 時就結束。

## Proposed Solution

schema 的 `limit` 加上 `minimum` 0，呼叫工具之前照 schema 檢查，太小就指名拒絕。

## Non-Goals

- `limit` 的上限。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `mcp-arguments`: 小於 0 的 `limit` 指名拒絕

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/WrongTypeTests.swift, CHANGELOG.md, README.md
  - New: (none)
  - Removed: (none)
