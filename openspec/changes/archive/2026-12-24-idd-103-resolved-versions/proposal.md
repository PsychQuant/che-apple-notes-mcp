## Problem

在乾淨的複本建置時，SwiftPM 會拿 `Package.swift` 當時允許的最新版本；發布的程式可能用到沒有測過的套件版本，舊的發布也無法用同樣的套件重建（#103）。

## Root Cause

`Package.resolved` 被 git 忽略，複本裡沒有這個檔案。

## Proposed Solution

`Package.resolved` 放進 repo，內容是 0.5.0 之後 main 的單元測試實際用過的版本；發布建置加上 `--force-resolved-versions`，不符時停下並說明原因。

## Non-Goals

- 不升級任何套件。
- 平常的 `make` 與測試的指令不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 發布只用 repo 裡的套件版本

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: .gitignore, scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, README.md, CHANGELOG.md
  - New: Package.resolved
  - Removed: (none)
