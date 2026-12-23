import Foundation
import MCP
import Testing
@testable import CheAppleNotesMCP

/// Texts that the MCP library decodes as data. The arguments are decoded here as
/// the library does it, twice, because a value written in Swift would stay text.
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

    private func expectRefused(_ name: String, _ tool: String, _ json: String, notes: FakeNotes) async {
        do {
            _ = try await Self.call(tool, json, notes: notes)
            Issue.record("\(tool) accepted the text")
        } catch {
            #expect(error.localizedDescription == "\(name) looks like a data URL (data:…,…), and such a text does not arrive as it was sent. Nothing was done. A text that does not begin with \"data:\" arrives.")
        }
    }

    // spectra-scenario: mcp-arguments / Text has the form of a data URL / text of a new note
    @Test(arguments: ["data:text/plain,hello", "data: 5, 6", "data:,", "data:text/plain;base64,aGk=", #"data: 1, 2\nand more"#])
    func textOfANewNote(text: String) async throws {
        let notes = FakeNotes()
        let before = notes.notes
        for (tool, json, name) in [
            ("create_note", #"{"title": "T", "body_text": "\#(text)"}"#, "body_text"),
            ("create_note", #"{"title": "\#(text)", "body_text": "b"}"#, "title"),
            ("create_notes_batch", #"{"notes": [{"title": "A"}, {"title": "B", "body_html": "\#(text)"}]}"#, "notes[1].body_html"),
        ] {
            await expectRefused(name, tool, json, notes: notes)
        }
        #expect(notes.writes.isEmpty)
        #expect(notes.notes == before)
    }

    // spectra-scenario: mcp-arguments / Text has the form of a data URL / update with a title and such a body
    @Test func updateWithATitleAndSuchABody() async throws {
        let notes = FakeNotes()
        let before = notes.notes
        let json = #"{"id": "NOTE-3", "title": "New", "body_text": "data:text/plain,hello"}"#
        await expectRefused("body_text", "update_note", json, notes: notes)
        #expect(notes.writes.isEmpty)
        #expect(notes.notes == before)
    }

    // spectra-scenario: mcp-arguments / Text has the form of a data URL / such a text among ids, keywords and names
    @Test(arguments: [
        ("delete_notes_batch", #"{"ids": ["NOTE-3", "data:,x"]}"#, "ids[1]"),
        ("search_notes", #"{"keywords": ["Groceries", "data:,x"]}"#, "keywords[1]"),
        ("list_notes", #"{"folder": "data:,x"}"#, "folder"),
        ("create_note", #"{"title": "T", "folder": "data:,x"}"#, "folder"),
    ])
    func suchATextAmongIDsKeywordsAndNames(tool: String, json: String, name: String) async throws {
        let notes = FakeNotes()
        await expectRefused(name, tool, json, notes: notes)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: mcp-arguments / Text only contains such a part / data inside a text
    @Test(arguments: ["see data:text/plain,hello", " data:,x", "data: no comma", "<div>data:text/plain,hello</div>", "data: 50%, 20%", "data: a; b, c"])
    func dataInsideAText(text: String) async throws {
        let notes = FakeNotes()
        _ = try await Self.call("create_note", #"{"title": "T", "body_html": "\#(text)"}"#, notes: notes)
        #expect(notes.notes.values.contains { $0.title == "T" && $0.body == text })
    }

    // spectra-scenario: mcp-arguments / Text comes with --cli / the same texts with --cli
    @Test(arguments: ["data:text/plain,hello", "data: 5, 6", "data:,", "data:text/plain;base64,aGk="])
    func theSameTextsWithTheCommandLine(text: String) async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: false)
        let json = try CLIRunner.parseJSONInputToValues(#"{"tool": "create_note", "arguments": {"title": "JSON", "body_html": "\#(text)"}}"#)
        let options = try CLIRunner.parseOptions(["CheAppleNotesMCP", "--cli", "create_note", "--title", "Options", "--body_html", text], for: server)
        for input in [json, options] {
            _ = try await server.executeToolCall(name: input.tool, arguments: input.arguments)
        }
        #expect(notes.notes.values.filter { $0.body == text }.map(\.title).sorted() == ["JSON", "Options"])
    }

    // Each level took twice the time of the one inside it, about a minute for this value.
    @Test func aTextFarInsideIsFoundAtOnce() {
        let levels = 24
        let value = (0..<levels).reduce(Value.data(mimeType: nil, Data())) { inner, _ in .object(["a": inner]) }
        let clock = ContinuousClock()
        var found: String?
        let time = clock.measure { found = value.pathOfData() }
        #expect(found == Array(repeating: "a", count: levels).joined(separator: "."))
        #expect(time < .seconds(5))
    }
}
