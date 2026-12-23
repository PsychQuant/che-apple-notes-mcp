## Problem

找 data URL 文字的檢查每深一層時間加倍，規格與 README 的用字太寬，兩個規則沒有測試（#55）。

## Root Cause

`.lazy.compactMap{}.first` 對找到的那一項多跑一次；文字沒有對照函式庫實際解碼的範圍。

## Proposed Solution

改成一般的迴圈。用字改成「函式庫當成 data URL 的文字」。補上 `--cli` 與整句訊息的測試。

## Non-Goals

- 改變哪些文字會被拒絕。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `mcp-arguments`: 用字與 `--cli` 的 Example

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/DataURLTextTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
