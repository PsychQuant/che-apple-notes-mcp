## 1. 輸入的轉換

- [x] 1.1 A JSON null SHALL count as not given：null body of an update、null filter、null next to the other body 三個 Example 先寫成測試並看到失敗，再讓 `CLIRunner.jsonToValue` 保留 null。驗證：`CLIRunnerTests`。
- [x] 1.2 An option that takes text SHALL be handed over as typed：names that look like something else、options that take a number or a list 兩個 Example 先寫成測試，再讓命令列選項照工具的 schema 決定是否照打的字交出。驗證：`CLIRunnerTests`。

## 2. 批次工具

- [x] 2.1 [after: 1.1] Batch tools SHALL refuse an id that is not text：entry that is not text 這個 Example 先寫成測試，MCP 呼叫與 `--cli` 都測，再讓 `resolveNoteIDs` 在寫入之前拒絕。驗證：`CLIRunnerTests`。

## 3. 文件

- [x] 3.1 [after: 1.1, 1.2, 2.1] CHANGELOG 寫明三項改變。驗證：對照兩份規格的 requirement。
