## Problem

簽好的程式只檢查有沒有那一個 entitlement；`make release-signed` 會先建置才說缺少變數（#8）。

## Root Cause

檢查只看一個 key；Makefile 一被讀取就執行 `swift build`。

## Proposed Solution

比對整份 entitlements；Makefile 只在用到時才建置；檢查 manifest 的工具固定版本。

## Non-Goals

- Swift 套件的版本是否固定另由維護者決定。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: entitlements 只能有這一個；缺少變數時不先建置；固定下載的工具版本

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
