## 1. 規格與測試

- [x] 1.1 A JSON null SHALL count as not given：null in the JSON of an option、null among the keywords 兩個 Example 寫成測試，並確認把 null 換回空字串時會失敗。驗證：`CLIRunnerTests`。
- [x] 1.2 An option that takes text SHALL be handed over as typed：寫明程式本身的五個旗標不會到達工具。驗證：對照 `main.swift`。
- [x] 1.3 CHANGELOG 補上 `keywords`，並寫對 MCP 呼叫略過哪些 id。驗證：對照程式。
