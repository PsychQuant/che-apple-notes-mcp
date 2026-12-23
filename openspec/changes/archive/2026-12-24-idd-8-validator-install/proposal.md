## Problem

檢查 manifest 的工具可能用到這台 Mac 已裝好的版本，底下的套件就不是固定的那一天；幾個測試沒有檢查 Example 寫的全部內容（#8）。

## Root Cause

`npx` 會先用本機已安裝的版本；測試只檢查了 Example 的一部分。

## Proposed Solution

每次裝到暫存資料夾再執行；測試逐一對照 Example；路徑檢查涵蓋更多資料夾；寫明建置不用 Makefile 的旗標。

## Non-Goals

- 建置、簽章與公證的步驟不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 工具裝到暫存資料夾；建置不用 Makefile 的旗標

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, README.md
  - New: (none)
  - Removed: (none)
