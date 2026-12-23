## Problem

發布用的檔案靠手動步驟做出來；repo 裡沒有 script、make target 與 entitlements 檔（#8）。

## Root Cause

0.3.0 到 0.5.0 的建置、簽章、公證與打包都是逐行輸入，沒有寫進 repo。

## Proposed Solution

把 0.4.0 與 0.5.0 實際用的步驟寫成 `scripts/release.sh`（build、sign、notarize、pack、all）與 `make release-signed`；簽章身分與公證 profile 從環境變數讀。

## Non-Goals

- 不改版本號、不建 tag、不建 GitHub release、不同步 marketplace。
- 送公證的那一步這次不執行。
- 權限對話框要由人看（#102）。

## Success Criteria

- 缺少環境變數時不做任何事就失敗，並指出是哪一個變數。
- 兩個架構建置、簽章在本機完成，`codesign` 的檢查通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

- `release-files`: 發布用的檔案怎麼做出來，以及什麼情況下不做

### Modified Capabilities

(none)

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: Makefile, Package.swift, README.md, CHANGELOG.md
  - New: scripts/release.sh, Sources/CheAppleNotesMCP/Entitlements.plist, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift
  - Removed: (none)
