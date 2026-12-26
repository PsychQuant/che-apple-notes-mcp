import Testing
@testable import CheAppleNotesMCP

/// Which words of the command line the program takes for itself.
@Suite struct LaunchModeTests {
    private static let own: [(String, LaunchMode)] = [
        ("--version", .version), ("-v", .version), ("--help", .help), ("-h", .help), ("--setup", .setup),
    ]

    // spectra-scenario: cli-mode / Value is an option of the program / note with such a title
    @Test(arguments: own)
    func `The value of an option belongs to the tool`(word: String, mode: LaunchMode) async throws {
        let words = ["--cli", "create_note", "--title", word, "--body_text", word]
        #expect(LaunchMode(words) == .cli)
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes, keepsUndoHistory: false)
        let call = try CheAppleNotesMCP.CLIRunner.readCall(["notes"] + words, standardInput: { nil }, for: server)
        _ = try await server.executeToolCall(name: call.tool, arguments: call.arguments)
        #expect(notes.notes.values.contains { $0.title == word && $0.body.contains(word) })
    }

    // spectra-scenario: cli-mode / Value is an option of the program / the five in another place
    @Test(arguments: own)
    func `In any other place the program takes them`(word: String, mode: LaunchMode) {
        #expect(LaunchMode([word]) == mode)
        #expect(LaunchMode([word, "--cli", "list_notes"]) == mode)
        #expect(LaunchMode(["--cli", word]) == mode)
        #expect(LaunchMode(["--cli", "--limit", word]) == mode)
        #expect(LaunchMode(["--cli", "list_notes", word]) == mode)
        #expect(LaunchMode(["--cli", "list_notes", "--limit", "5", word]) == mode)
    }

    @Test func `Without them the program is a server or runs one tool`() {
        #expect(LaunchMode([]) == .server)
        #expect(LaunchMode(["--other"]) == .server)
        #expect(LaunchMode(["--cli"]) == .cli)
        #expect(LaunchMode(["--cli", "list_notes", "--limit"]) == .cli)
        #expect(LaunchMode(["--setup", "--help", "-v"]) == .version)
    }
}
