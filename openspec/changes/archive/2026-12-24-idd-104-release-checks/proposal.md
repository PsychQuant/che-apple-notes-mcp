## Problem

`otool` 失敗時，移除工具鏈路徑的步驟被略過而建置繼續；簽章的三個檢查沒有會失敗的測試；git 的設定可以讓新檔案不被發現（#104）。

## Root Cause

`for` 的清單裡，指令失敗與沒有路徑是同一個結果；測試的替身永遠回答正確的簽章；`git status` 照執行者的設定。

## Proposed Solution

讀路徑的函式在 `otool` 失敗或找不到程式時結束於錯誤，移除之後再讀一次；測試給出不對的簽章；`git status` 明確要求列出新檔案。

## Non-Goals

- 建置、簽章與公證的指令不變。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 工具失敗時停下、簽章不對時的 Example、不受 git 設定影響

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: scripts/release.sh, Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift
  - New: (none)
  - Removed: (none)
