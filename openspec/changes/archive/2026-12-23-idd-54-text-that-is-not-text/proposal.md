## Problem

寫入工具的文字參數收到陣列或物件時，當作沒有給，卻回報成功：`create_note` 建出沒有內文的備忘錄，`update_note` 只改標題（#54）。

## Root Cause

handler 用 `stringValue` 讀文字，陣列與物件在那裡是 `nil`，與「沒有給」分不開。

## Proposed Solution

- 呼叫進到 handler 之前，凡是 schema 宣告為文字的參數收到陣列或物件，就指名拒絕，什麼都不做。每個工具都一樣，不必逐一列出。
- `create_notes_batch` 的 `notes` 裡，每一筆的五個文字欄位照同一條規則，錯誤寫出是哪一筆的哪一欄。

## Non-Goals

- 數字與 true／false 仍照舊變成文字；null 仍是沒有給。
- 不是文字的參數（`limit`、`pinned`、`keywords` 等）收到錯的型別。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `mcp-arguments`: 不是文字的文字參數要拒絕

## Impact

- Affected specs: mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/Server.swift, CHANGELOG.md
  - New: Tests/CheAppleNotesMCPTests/NotTextTests.swift
  - Removed: (none)
