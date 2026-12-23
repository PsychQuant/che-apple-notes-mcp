## Problem

`sign` 與 `pack` 從工作目錄拿 entitlements、manifest 與隱私說明，建置之後改過的檔案會進到發布的套件裡；新增而沒有加進 git 的檔案不會擋下建置；`strings` 失敗時路徑檢查會通過（#8）。

## Root Cause

只有 `build` 檢查有沒有未 commit 的改動，而且略過新檔案；路徑檢查放在 `if` 的條件裡，工具失敗與沒有找到是同一個結果。

## Proposed Solution

每一步都要求 `git status` 沒有列出東西，後面三步還要求目前的 commit 就是建置的那一個；路徑檢查在工具失敗時停下。

## Non-Goals

- 建置、簽章與公證的指令不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 每一步都用同一個 commit 的檔案

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
