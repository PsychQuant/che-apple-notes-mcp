## Problem

`--cli` 後面沒有寫工具名稱時，`--limit -v` 的 `-v` 被當成選項的值，答案是「Missing tool name」；以前會顯示版本（#50 的第一輪驗證）。

## Root Cause

`LaunchMode` 只要看到 `--cli`，就把每個 `--` 開頭的字後面那一個當成值，沒有看有沒有寫工具名稱。

## Proposed Solution

只有 `--cli` 後面是工具名稱時，才跳過選項的值。

## Non-Goals

- 改變寫了工具名稱時的行為。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-mode`: 沒有寫工具名稱時，這五個字屬於程式

## Impact

- Affected specs: cli-mode
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/LaunchMode.swift, Tests/CheAppleNotesMCPTests/LaunchModeTests.swift
  - New: (none)
  - Removed: (none)
