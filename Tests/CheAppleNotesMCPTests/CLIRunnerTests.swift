import Foundation
import MCP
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
        let input = try CLIRunner.parseJSONInputToValues("{\"tool\": \"\(tool)\", \"arguments\": \(arguments)}")
        return await answer(input.tool, input.arguments)
    }

    private func options(_ tool: String, _ options: String...) async throws -> String {
        let input = try CLIRunner.parseOptions(["CheAppleNotesMCP", "--cli", tool] + options, for: server)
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
}
