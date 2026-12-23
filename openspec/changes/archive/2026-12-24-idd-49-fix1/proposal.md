## Problem

第一輪驗證找到 `--cli` 仍會忽略的輸入（#49）：`--match_mode ALL` 照 `any` 搜尋、`--sort ascending` 照 `desc` 排序，經 MCP 也一樣；寫在 `--cli` 前面的字；`create_notes_batch` 的一筆裡它沒有的欄位。修的時候又看到兩種：給兩次的選項只算最後一次，JSON 裡把 `arguments` 寫成 `args` 時照沒有參數執行。

## Root Cause

schema 以清單列出的值沒有人檢查，handler 只比對其中一個；讀選項從 `--cli` 之後才開始；檢查名稱只看最外層。

## Proposed Solution

- 不在清單裡的值回指名的錯誤，MCP 與 `--cli` 都是。
- 上面其餘的輸入在 `--cli` 回指名的錯誤，什麼都不做。
- 多出來的字，錯誤寫出它前面的選項：少寫的值通常在那裡。
- JSON 裡工具沒有的名稱，值是 null 時算沒有給。

## Non-Goals

- 經 MCP 呼叫時，工具沒有的參數名稱。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `cli-mode`: 其餘用不到的輸入也要拒絕
- `mcp-arguments`: 不在清單裡的值要拒絕

## Impact

- Affected specs: cli-mode, mcp-arguments
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/CLIRunner.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/CLIRunnerTests.swift, README.md, CHANGELOG.md
  - New: (none)
  - Removed: (none)
