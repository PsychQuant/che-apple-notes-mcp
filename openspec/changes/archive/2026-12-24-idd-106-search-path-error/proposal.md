## Problem

`otool` 說檔案不是程式而以 0 結束時，發布的建置會停下，但沒有說原因（#106）。

## Root Cause

讀搜尋路徑的函式只以錯誤結束，沒有印出訊息；`otool` 的文字進了 pipe。

## Proposed Solution

函式讀不出搜尋路徑時，印出說明原因的 `Error:` 再停下。

## Non-Goals

- 什麼情形會停下不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 讀不出搜尋路徑時，錯誤說明原因

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift
  - New: (none)
  - Removed: (none)
