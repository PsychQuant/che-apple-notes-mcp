## Problem

第二輪驗證：兩個資料庫都有的帳號只比對名稱。名稱寫法不同時仍會被說成讀不到；另一個同名的帳號則會被略過（#37）。

## Root Cause

兩個資料庫的名稱來自不同欄位，名稱也不是唯一的。

## Proposed Solution

不再比對名稱。Notes 在較舊的資料庫裡標記已經搬走的帳號，也記下每個帳號在系統裡的識別碼；有標記的，或識別碼與資料庫裡某個帳號相同的，才不列入。

## Non-Goals

- 合併兩個資料庫的帳號：只需要說出讀不到的。

## Success Criteria

- 新的測試修正前失敗、修正後通過；`make test-unit` 全部通過。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `notes-store-reading`: 以標記與識別碼判斷資料庫是否已有這個帳號

## Impact

- Affected specs: notes-store-reading
- Affected code:
  - Modified: Sources/CheAppleNotesMCP/NotesSQLite/OlderNotesStore.swift, Sources/CheAppleNotesMCP/NotesSQLite/NotesStore.swift, Sources/CheAppleNotesMCP/Server.swift, Tests/CheAppleNotesMCPTests/OtherAccountsTests.swift
  - New: (none)
  - Removed: (none)
