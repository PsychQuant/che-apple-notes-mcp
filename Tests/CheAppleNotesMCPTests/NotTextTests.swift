import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Arguments that are text by the schema and arrive as a list or an object.
@Suite struct NotTextTests {
    private static let notText: [Value] = [.array(["a", "b"]), .object(["text": "a"]), .array([]), .object([:])]

    private let notes = FakeNotes()

    private func call(_ tool: String, _ arguments: [String: Value]) async throws -> String {
        let directory = try TemporaryDirectory()
        let server = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: notes)
        return try await server.executeToolCall(name: tool, arguments: arguments)
    }

    private func expectRefused(_ name: String, _ tool: String, _ arguments: [String: Value]) async {
        let before = notes.notes
        let error = await #expect(throws: NotesServerError.self, "\(tool) \(name)") {
            _ = try await call(tool, arguments)
        }
        #expect(error?.errorDescription == "\(name) is not text. Nothing was done.")
        #expect(notes.writes.isEmpty)
        #expect(notes.notes == before)
    }

    // spectra-scenario: mcp-arguments / Text argument is a list or an object / list or object for the text of a note
    @Test func `A body that is not text does not make or change a note`() async {
        await expectRefused("body_text", "create_note", ["title": "T", "body_text": ["a", "b"]])
        await expectRefused("body_text", "update_note", ["id": "NOTE-3", "title": "New", "body_text": ["text": "a"]])
    }

    // spectra-scenario: mcp-arguments / Text argument is a list or an object / JSON input of the command line
    @Test(arguments: [
        #"{"tool": "create_note", "arguments": {"title": "T", "body_text": ["a", "b"]}}"#,
        #"{"tool": "update_note", "arguments": {"id": "NOTE-3", "title": "New", "body_text": {"text": "a"}}}"#,
    ])
    func `JSON input of the command line is checked too`(input: String) async throws {
        let (tool, arguments) = try CheAppleNotesMCP.CLIRunner.parseJSONInputToValues(input)
        await expectRefused("body_text", tool, arguments)
    }

    /// Written down here, because a list that comes from the schema does not show what the schema lacks.
    private static let textArguments: [String: Set<String>] = [
        "list_folders": ["account"], "create_folder": ["title", "account"], "update_folder": ["id", "title"], "delete_folder": ["id"],
        "list_notes": ["folder", "folder_id", "account", "created_after", "created_before", "modified_after", "modified_before", "sort"],
        "list_notes_quick": ["range"], "get_note": ["id"], "search_notes": ["keyword", "match_mode"],
        "create_note": ["title", "body_text", "body_html", "folder", "account"], "update_note": ["id", "title", "body_text", "body_html"],
        "delete_note": ["id"], "move_note": ["id", "folder", "account"],
        "create_notes_batch": [], "move_notes_batch": ["folder", "account"], "delete_notes_batch": [],
        "get_share_metadata": ["identifier"], "prepare_share_note": ["id"], "prepare_share_folder": ["id"],
        "undo": [], "redo": [], "undo_history": [],
    ]

    // spectra-scenario: mcp-arguments / Entry of a batch has a list or an object / entry in the JSON of an option
    @Test func `An entry in the JSON of an option is checked too`() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let entries = #"[{"title": "A"}, {"title": "B", "body_text": ["a", "b"]}]"#
        let input = try CheAppleNotesMCP.CLIRunner.parseOptions(["CheAppleNotesMCP", "--cli", "create_notes_batch", "--notes", entries], for: server)
        await expectRefused("notes[1].body_text", input.tool, input.arguments)
    }

    // spectra-scenario: mcp-arguments / Text argument is a list or an object / every text argument of every tool
    @Test func `Every text argument of every tool is checked`() async {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let found = Dictionary(uniqueKeysWithValues: server.tools.map { ($0.name, server.textArguments(of: $0.name)) })
        #expect(found == Self.textArguments)
        for tool in server.tools {
            for name in server.textArguments(of: tool.name) {
                for value in Self.notText {
                    await expectRefused(name, tool.name, [name: value])
                }
            }
        }
    }

    // spectra-scenario: mcp-arguments / Entry of a batch has a list or an object / list or object in an entry of a batch
    @Test(arguments: ["title", "body_text", "body_html", "folder", "account"])
    func `A field that is not text stops the batch before the first note`(field: String) async {
        for value in Self.notText {
            await expectRefused("notes[1].\(field)", "create_notes_batch", ["notes": [["title": "A"], .object([field: value])]])
        }
    }

    // spectra-scenario: mcp-arguments / Text argument is something else / values that still count as text
    @Test func `Numbers, switches and nulls are taken as before`() async throws {
        let entry: [String: Value] = ["title": 7, "body_text": true, "folder": .null]
        _ = try await call("create_note", entry)
        _ = try await call("create_notes_batch", ["notes": [.object(entry)]])
        let made = notes.notes.values.filter { $0.title == "7" }
        #expect(made.count == 2)
        #expect(made.allSatisfy { $0.body.contains("true") && $0.folderID == TestStore.inboxID })
    }
}
