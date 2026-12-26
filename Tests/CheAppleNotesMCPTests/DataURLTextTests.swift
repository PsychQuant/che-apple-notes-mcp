import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Texts in the form of a data URL. swift-sdk before 1.0 decoded them as data, so they did not arrive as they were sent.
/// The arguments are decoded here as the library does it, twice, because a value written in Swift would stay text.
@Suite struct DataURLTextTests {

    private static func arguments(_ json: String) throws -> [String: Value] {
        let received = try JSONDecoder().decode([String: Value].self, from: Data(json.utf8))
        return try JSONDecoder().decode([String: Value].self, from: JSONEncoder().encode(received))
    }

    private static func call(_ tool: String, _ json: String, notes: FakeNotes) async throws -> String {
        let directory = try TemporaryDirectory()
        let server = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: notes)
        return try await server.executeToolCall(name: tool, arguments: arguments(json))
    }

    // spectra-scenario: mcp-arguments / Text has the form of a data URL / text of a new note
    @Test(arguments: [
        "data:text/plain,hello", "data: 5, 6", "data:,", "data:text/plain;base64,aGk=", #"data: 1, 2\nand more"#,
        "see data:text/plain,hello", " data:,x", "data: no comma", "<div>data:text/plain,hello</div>", "data: 50%, 20%", "data: a; b, c",
    ])
    func textOfANewNote(text: String) async throws {
        let notes = FakeNotes()
        _ = try await Self.call("create_note", #"{"title": "T", "body_html": "\#(text)"}"#, notes: notes)
        _ = try await Self.call("create_notes_batch", #"{"notes": [{"title": "A"}, {"title": "B", "body_html": "\#(text)"}]}"#, notes: notes)
        let sent = text.replacingOccurrences(of: #"\n"#, with: "\n")
        #expect(notes.notes.values.filter { $0.body == sent }.map(\.title).sorted() == ["B", "T"])
    }

    // spectra-scenario: mcp-arguments / Text has the form of a data URL / update with such a body
    @Test func updateWithSuchABody() async throws {
        let notes = FakeNotes()
        _ = try await Self.call("update_note", #"{"id": "NOTE-3", "title": "New", "body_html": "data:text/plain,hello"}"#, notes: notes)
        #expect(notes.notes[TestStore.noteID]?.title == "New")
        #expect(notes.notes[TestStore.noteID]?.body == "data:text/plain,hello")
    }

    // spectra-scenario: mcp-arguments / Text comes with --cli / the same texts with --cli
    @Test(arguments: ["data:text/plain,hello", "data: 5, 6", "data:,", "data:text/plain;base64,aGk="])
    func theSameTextsWithTheCommandLine(text: String) async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: false)
        let json = try CheAppleNotesMCP.CLIRunner.parseJSONInputToValues(#"{"tool": "create_note", "arguments": {"title": "JSON", "body_html": "\#(text)"}}"#)
        let options = try CheAppleNotesMCP.CLIRunner.parseOptions(["CheAppleNotesMCP", "--cli", "create_note", "--title", "Options", "--body_html", text], for: server)
        for input in [json, options] {
            _ = try await server.executeToolCall(name: input.tool, arguments: input.arguments)
        }
        #expect(notes.notes.values.filter { $0.body == text }.map(\.title).sorted() == ["JSON", "Options"])
    }
}
