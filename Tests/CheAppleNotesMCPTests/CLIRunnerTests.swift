import Foundation
import CheMCPKit
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// Input of `--cli`, as JSON and as options, on the test store and with a
/// stand-in for Notes (#23).
@Suite struct CLIRunnerTests {
    private let directory: TemporaryDirectory
    private let notes = FakeNotes()
    private let server: CheAppleNotesMCPServer

    init() async throws {
        directory = try TemporaryDirectory()
        _ = try TestStore.makeReader(in: directory)
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        for column in ["ZPARENT", "ZSORTORDER"] {
            let sql = "ALTER TABLE ZICCLOUDSYNCINGOBJECT ADD COLUMN \(column) INTEGER"
            try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
        }
        sqlite3_close(db)
        server = await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url), notes: notes, keepsUndoHistory: false)
    }

    /// What the tool answers to JSON on standard input, or the text of the error.
    private func json(_ tool: String, _ arguments: String) async throws -> String {
        let input = try CheAppleNotesMCP.CLIRunner.parseJSONInputToValues("{\"tool\": \"\(tool)\", \"arguments\": \(arguments)}")
        return await answer(input.tool, input.arguments)
    }

    private func options(_ tool: String, _ options: String...) async throws -> String {
        let input = try CheAppleNotesMCP.CLIRunner.parseOptions(["CheAppleNotesMCP", "--cli", tool] + options, for: server)
        return await answer(input.tool, input.arguments)
    }

    private func answer(_ tool: String, _ arguments: [String: Value]) async -> String {
        do { return try await server.executeToolCall(name: tool, arguments: arguments) } catch { return "Error: \(error.localizedDescription)" }
    }

    // spectra-scenario: cli-mode / JSON input has a null / null body of an update
    @Test func aNullBodyLeavesTheBodyOfTheNoteAlone() async throws {
        let before = notes.notes
        let answer = try await json("update_note", #"{"id": "NOTE-3", "title": "Groceries", "body_text": null}"#)
        #expect(answer.contains("\"updated\" : true"))
        #expect(notes.notes == before)
        #expect(try await json("update_note", #"{"id": "NOTE-3", "body_text": null}"#)
            == "Error: update_note needs a title, body_text or body_html")
        #expect(notes.writes == ["update \(TestStore.noteID)"])
    }

    // spectra-scenario: cli-mode / JSON input has a null / null filter
    @Test(arguments: ["account", "folder", "folder_id", "limit", "pinned", "created_after"])
    func aNullFilterIsNoFilter(argument: String) async throws {
        let all = try await json("list_notes", "{}")
        #expect(all.contains("Groceries"))
        #expect(try await json("list_notes", "{\"\(argument)\": null}") == all)
    }

    // spectra-scenario: cli-mode / JSON input has a null / null next to the other body
    @Test func aNullBodyIsNotASecondBody() async throws {
        let entry = #"{"title": "New", "body_text": null, "body_html": "<div>x</div>"}"#
        #expect(try await json("create_note", entry).contains("\"id\""))
        #expect(try await json("create_notes_batch", "{\"notes\": [\(entry)]}").contains("\"count\" : 1"))
        #expect(notes.notes.values.filter { $0.body.contains("<div>x</div>") }.count == 2)
    }

    // spectra-scenario: cli-mode / JSON input has a null / null in the JSON of an option
    @Test func aNullInTheJSONOfAnOptionIsNotABody() async throws {
        let entries = #"[{"title": "New", "body_text": null, "body_html": "<div>x</div>"}]"#
        #expect(try await options("create_notes_batch", "--notes", entries).contains("\"count\" : 1"))
        #expect(notes.notes.values.filter { $0.body.contains("<div>x</div>") }.count == 1)
    }

    // spectra-scenario: cli-mode / JSON input has a null / null among the keywords
    @Test func aNullAmongTheKeywordsIsLeftOut() async throws {
        for (keywords, expected) in [
            (#"["zzz", null]"#, "[\n\n]"),
            (#"["Groceries", null]"#, try await json("search_notes", #"{"keyword": "Groceries"}"#)),
            ("[null]", "Error: provide 'keyword' or 'keywords'")
        ] {
            #expect(try await json("search_notes", "{\"keywords\": \(keywords)}") == expected)
            #expect(try await options("search_notes", "--keywords", keywords) == expected)
        }
        #expect(try await json("search_notes", #"{"keyword": "Groceries"}"#).contains("NOTE-3"))
    }

    // spectra-scenario: note-undo / An entry of ids is not text / entry that is not text
    @Test(arguments: ["move_notes_batch", "delete_notes_batch"], ["null", "7", #"{"id": "NOTE-3"}"#])
    func aBatchWithAnIdThatIsNotTextIsRefused(tool: String, entry: String) async throws {
        let refusal = "Error: ids[1] is not text. No note was changed."
        #expect(try await json(tool, "{\"ids\": [\"NOTE-3\", \(entry)], \"folder\": \"Archive\"}") == refusal)
        #expect(try await options(tool, "--ids", "[\"NOTE-3\", \(entry)]", "--folder", "Archive") == refusal)
        // The library decodes the arguments of an MCP call like this.
        let ids = try JSONDecoder().decode(Value.self, from: Data("[\"NOTE-3\", \(entry)]".utf8))
        #expect(await answer(tool, ["ids": ids, "folder": "Archive"]) == refusal)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: cli-mode / Text looks like something else / names that look like something else
    @Test(arguments: ["007", "1.50", "[2024]", "true"])
    func anOptionThatTakesTextKeepsTheTextAsTyped(name: String) async throws {
        #expect(try await options("list_notes", "--folder", name) == "Error: There is no folder named \"\(name)\".")
        _ = try await options("create_note", "--title", name, "--body_text", name)
        #expect(notes.notes.values.contains { $0.title == name && $0.body.contains(name) })
    }

    // spectra-scenario: cli-mode / Text looks like something else / options that take a number or a list
    @Test func anOptionThatTakesANumberOrAListIsRead() async throws {
        #expect(try await options("list_notes", "--limit", "0") == "[\n\n]")
        #expect(try await options("delete_notes_batch", "--ids", "[\"NOTE-3\"]").contains("\"deleted_count\" : 1"))
    }

    // MARK: - Input that cannot be used

    /// What `--cli` answers to these words, with JSON on the standard input or without it.
    private func run(_ words: [String], input: String? = nil) async -> String {
        do {
            let call = try CheAppleNotesMCP.CLIRunner.readCall(["CheAppleNotesMCP", "--cli"] + words, standardInput: { input }, for: server)
            return await answer(call.tool, call.arguments)
        } catch { return "Error: \(error.localizedDescription)" }
    }

    private func run(_ words: String...) async -> String { await run(words) }

    // spectra-scenario: cli-mode / Option or word cannot be used / value of another type
    @Test func aValueOfAnotherTypeNamesItsOption() async {
        for value in ["abc", "0.0", "", "[1]"] {
            #expect(await run("list_notes", "--limit", value) == "Error: limit is not a whole number. Nothing was done.")
        }
        for value in ["TRUE", "yes", "1"] {
            #expect(await run("list_notes", "--pinned", value) == "Error: pinned is not true or false. Nothing was done.")
        }
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / title without quotation marks
    @Test func aWordThatBelongsToNoOptionIsRefused() async {
        let rest = "A value with a space needs quotation marks. Nothing was done."
        let message = "Error: \"note\" belongs to no option, after --title \"My\". \(rest)"
        #expect(await run("create_note", "--title", "My", "note") == message)
        #expect(await run("create_note", "--title", "My", "note", "--body_text", "x") == message)
        #expect(await run("create_note", "note", "--title", "My") == "Error: \"note\" belongs to no option. \(rest)")
        // The option without a value is the mistake here, so the error has to name it.
        #expect(await run("list_notes", "--pinned", "--limit", "5")
            == "Error: \"5\" belongs to no option, after --pinned \"--limit\". \(rest)")
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / name that the tool does not have
    @Test func anArgumentThatTheToolDoesNotHaveIsRefused() async {
        #expect(await run("list_notes_quick", "--range", "today", "--limt", "5")
            == "Error: list_notes_quick has no argument \"limt\". It takes include_body, limit, range. Nothing was done.")
        #expect(await run("undo", "--id", "NOTE-3") == "Error: undo has no argument \"id\". It takes none. Nothing was done.")
        #expect(await run("no_such_tool", "--id", "NOTE-3") == "Error: Unknown tool: no_such_tool")
        let json = #"{"tool": "list_notes_quick", "arguments": {"range": "today", "limt": 5}}"#
        #expect(await run([], input: json) == "Error: list_notes_quick has no argument \"limt\". It takes include_body, limit, range. Nothing was done.")
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / options next to JSON input
    @Test func optionsWithoutAToolAreNotIgnoredNextToJSON() async {
        let json = #"{"tool": "list_notes", "arguments": {}}"#
        #expect(await run([], input: json).contains("Groceries"))
        #expect(await run(["--limit", "0"], input: json).hasPrefix("Error: Missing tool name."))
        #expect(await run([], input: " \n").hasPrefix("Error: Missing tool name."))
        #expect(await run([]).hasPrefix("Error: Missing tool name."))
        for words in [["--limit", "0", "--cli"], ["--limit", "0", "--cli", "list_notes"]] {
            let error = #expect(throws: CheAppleNotesMCP.CLIRunner.CLIError.self) {
                _ = try CheAppleNotesMCP.CLIRunner.readCall(["CheAppleNotesMCP"] + words, standardInput: { json }, for: server)
            }
            #expect(error?.errorDescription == "\"--limit\" is in front of --cli. Options belong after the name of the tool. Nothing was done.")
        }
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / option that is given twice
    @Test func anOptionThatIsGivenTwiceIsRefused() async {
        #expect(await run("create_note", "--title", "A", "--title", "B") == "Error: --title is given more than once. Nothing was done.")
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / other field next to the tool
    @Test func anotherFieldNextToTheToolIsRefused() async throws {
        #expect(await run([], input: #"{"tool": "list_notes", "args": {"limit": 0}}"#)
            == "Error: JSON input has only the fields \"tool\" and \"arguments\", and not \"args\". Nothing was done.")
        let all = try await options("list_notes")
        #expect(await run([], input: #"{"tool": "list_notes", "args": null}"#) == all)
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / field that an entry of notes does not have
    @Test func aFieldThatAnEntryDoesNotHaveIsRefused() async {
        let entries = #"[{"title": "A"}, {"title": "B", "body": "text"}]"#
        let message = "Error: notes[1] has no argument \"body\". It takes account, body_html, body_text, folder, title. Nothing was done."
        #expect(await run("create_notes_batch", "--notes", entries) == message)
        #expect(await run([], input: "{\"tool\": \"create_notes_batch\", \"arguments\": {\"notes\": \(entries)}}") == message)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: cli-mode / Option or word cannot be used / unknown name with null
    @Test func aNameThatIsNotGivenStopsNothing() async throws {
        let all = try await options("list_notes")
        #expect(await run([], input: #"{"tool": "list_notes", "arguments": {"limt": null}}"#) == all)
    }

    // spectra-scenario: mcp-arguments / Argument is not in the list of the schema / other text for each of them
    @Test func aValueThatIsNotInTheListOfTheSchemaIsRefused() async {
        let calls: [(String, [String: Value], String)] = [
            ("search_notes", ["keyword": "Groceries", "match_mode": "ALL"], "match_mode is not one of any, all"),
            ("search_notes", ["keyword": "Groceries", "match_mode": ""], "match_mode is not one of any, all"),
            ("list_notes", ["sort": "ascending"], "sort is not one of asc, desc"),
            ("list_notes", ["sort": true], "sort is not one of asc, desc"),
            ("list_notes_quick", ["range": "yesterday"], "range is not one of recent, today, this_week, pinned"),
        ]
        for (tool, arguments, message) in calls {
            #expect(await answer(tool, arguments) == "Error: \(message). Nothing was done.")
        }
        #expect(await run("search_notes", "--keyword", "Groceries", "--match_mode", "al")
            == "Error: match_mode is not one of any, all. Nothing was done.")
    }

    // spectra-scenario: mcp-arguments / Argument is not in the list of the schema / values of the list and null
    @Test func aValueOfTheListIsTaken() async {
        for (tool, arguments) in [
            ("search_notes", ["keyword": "Groceries", "match_mode": "any"]), ("search_notes", ["keyword": "Groceries", "match_mode": "all"]),
            ("search_notes", ["keyword": "Groceries", "match_mode": .null]),
            ("list_notes", ["sort": "asc"]), ("list_notes", ["sort": "desc"]), ("list_notes", ["sort": .null]),
        ] as [(String, [String: Value])] {
            #expect(await answer(tool, arguments).contains("Groceries"))
        }
        for range in ["recent", "today", "this_week", "pinned"] {
            #expect(await !answer("list_notes_quick", ["range": .string(range)]).hasPrefix("Error"))
        }
    }

    // spectra-scenario: mcp-arguments / Keyword is a list or an object / object among the keywords
    @Test func aKeywordThatIsNotTextIsRefused() async throws {
        for entry in [#"{"a": "Groceries"}"#, #"["Groceries"]"#] {
            let keywords = "[\"Groceries\", \(entry)]"
            let message = "Error: keywords[1] is not text. Nothing was done."
            #expect(await run("search_notes", "--keywords", keywords) == message)
            #expect(await run([], input: "{\"tool\": \"search_notes\", \"arguments\": {\"keywords\": \(keywords)}}") == message)
            // The library decodes the arguments of an MCP call like this.
            let value = try JSONDecoder().decode(Value.self, from: Data(keywords.utf8))
            #expect(await answer("search_notes", ["keywords": value]) == message)
        }
        #expect(await run("search_notes", "--keywords", "[7, true]") == "[\n\n]")
    }

    // spectra-scenario: cli-mode / JSON arguments are not an object / list, text, number and switch
    @Test(arguments: [#"[{"folder": "Inbx"}]"#, "[]", #""folder""#, "7", "true"])
    func argumentsThatAreNotAnObjectAreRefused(arguments: String) async {
        #expect(await run([], input: "{\"tool\": \"list_notes\", \"arguments\": \(arguments)}")
            == "Error: \"arguments\" has to be an object. Nothing was done.")
    }

    // spectra-scenario: cli-mode / JSON arguments are not an object / null and nothing
    @Test(arguments: [#"{"tool": "list_notes"}"#, #"{"tool": "list_notes", "arguments": null}"#, #"{"tool": "list_notes", "arguments": {}}"#])
    func noArgumentsAreNoArguments(input: String) async throws {
        #expect(await run([], input: input) == (try await options("list_notes")))
    }
}

