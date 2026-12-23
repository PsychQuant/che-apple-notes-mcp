## Problem

「只打包公證過的程式」沒有自動檢查（#8）。

## Root Cause

這一條的情境需要公證過的檔案，原本只用手動執行確認。

## Proposed Solution

以替身工具寫成 Example 與測試。

## Non-Goals

- script 的行為不變；沒有送出任何東西到 Apple。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-files`: 公證與打包的 Example

## Impact

- Affected specs: release-files
- Affected code:
  - Modified: Tests/CheAppleNotesMCPTests/ReleaseScriptTests.swift
  - New: (none)
  - Removed: (none)
