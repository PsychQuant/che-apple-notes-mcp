## Problem

規格只說 `make release-signed` 不先建置，沒有說其他 target；公證失敗時可能沒有說明；檢查 manifest 的工具只固定最上層的版本（#8）。

## Root Cause

第 1 輪的修正只涵蓋被指出的那一個 target 與那一個套件。

## Proposed Solution

規格與測試涵蓋每個 target；公證指令失敗時也說明；以日期固定底下的套件。

## Non-Goals

- 建置與簽章的步驟不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: Makefile 讀取時不建置；公證指令失敗；固定底下的套件

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: Makefile, scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, CHANGELOG.md
  - New: (none)
  - Removed: (none)
