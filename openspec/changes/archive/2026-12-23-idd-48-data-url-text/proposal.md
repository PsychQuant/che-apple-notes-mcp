## Problem

MCP 呼叫裡，整串長得像 data URL 的文字（`data:text/plain,hello`，也包括 `data: 5, 6`）會不見。`create_note` 回報成功，備忘錄的內文卻是空的；`update_note` 只改標題、留著舊內文，仍回 `updated: true`；`list_notes` 的 `folder` 是這種文字時，過濾條件會消失。

## Root Cause

MCP 函式庫在伺服器看到請求之前，就把這種字串解碼成資料（`Value.data`），不看工具的 schema。`Value.stringValue` 對它回 nil，各工具把 nil 當作沒有給。解碼之後原文已經不在，重新編碼也得不回來。

## Proposed Solution

- 每個呼叫都會經過的 `executeToolCall`，在交給工具之前檢查參數：任何一層有這種值就回錯誤，指出是哪個參數，什麼都不做。
- 錯誤說明怎麼避開：文字不要以 `data:` 開頭。

## Non-Goals

- 原樣送達。那需要改函式庫，或自己寫一層傳輸，在函式庫解碼之前改寫訊息。
- 文字參數收到陣列或物件時的處理（#35）不變。

## Success Criteria

- 每個 Example 都有測試，修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

- `mcp-arguments`: MCP 呼叫的參數送到工具時的意思

### Modified Capabilities

(none)

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md, README.md
  - New: Tests/CheAppleNotesMCPTests/DataURLTextTests.swift
  - Removed: (none)
