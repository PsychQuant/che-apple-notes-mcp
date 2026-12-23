## Problem

第三輪驗證：沒有識別碼的帳號可能配到資料庫裡同樣沒有識別碼的帳號而被略過；同名的另一個帳號，句子會讓人以為說的是資料庫裡的那一個；規格沒有寫識別碼是哪一個；隱私文字少寫了讀取的欄位（#37）。

## Root Cause

空字串也拿去比對；句子說「這些帳號」，沒有說是資料庫以外的帳號。

## Proposed Solution

把略過的條件寫成一條性質：只有搬走的標記，或資料庫裡也有的、不是空的識別碼。用一張表測試標記、識別碼與資料庫的所有組合。句子改說「資料庫以外的其他帳號」。

## Non-Goals

- 驗證標記為搬走的帳號真的在資料庫裡。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 略過帳號的條件與句子

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/OlderNotesStore.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/OtherAccountsTests.swift, mcpb/PRIVACY.md
  - New: (none)
  - Removed: (none)
