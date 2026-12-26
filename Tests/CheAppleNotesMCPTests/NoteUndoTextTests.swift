import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Runs the script that writes a title and a body back. A script object takes
/// the place of the note, so the text goes through AppleScript and no
/// application is asked.
private final class ScriptRunningNotes: FakeNotes, @unchecked Sendable {
    private(set) var written: (body: String, title: String)?

    override func restoreNote(id: String, title: String, bodyHTML: String?) throws {
        let script = NoteScriptBuilder.restoreNote(id: id, title: title, bodyHTML: bodyHTML)
            .replacingOccurrences(of: "tell application \"Notes\"", with: "tell store")
            .replacingOccurrences(of: "set n to note id \"\(id)\"", with: "set n to store")
            .replacingOccurrences(of: "return \"\(id)\"", with: "return {body of n, name of n}")
        let title = AppleScriptEscape.quote(notes[id]?.title ?? "")
        let store = "script store\n    property body : \"\"\n    property name : \(title)\nend script\n"
        let result = try NotesController().runReturningList(store + script)
        try #require(result.count == 2)
        written = (result[0], result[1])
    }
}

/// SplitMix64, so that a failure can be repeated from its seed.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite struct NoteUndoTextTests {

    /// Update and undo a note with this title and body, and return what the
    /// script wrote back.
    private func writtenBack(title: String, body: String) async throws -> (body: String, title: String) {
        let notes = ScriptRunningNotes()
        notes.notes[TestStore.noteID] = .init(title: title, body: body, folderID: TestStore.inboxID)
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: ["id": .string(TestStore.noteID), "body_html": .string("<div>other</div>")]
        )
        let answer = try await server.executeToolCall(name: "undo", arguments: [:])
        #expect(answer.contains("\"undone\" : true"))
        return try #require(notes.written)
    }

    // spectra-scenario: note-undo / Update is undone / long body
    @Test func `A body of 20,000 lines is written back`() async throws {
        let body = (1...20_000).map { "<div>line \($0)</div>" }.joined(separator: "\n")
        let written = try await writtenBack(title: "Long", body: body)
        #expect(written.body.split(separator: "\r").count == 20_000)
        #expect(written.body == body.replacingOccurrences(of: "\n", with: "\r"))
    }

    // spectra-scenario: note-undo / Update is undone / titles that AppleScript takes for equal
    @Test(arguments: [("Budget…", "Budget..."), ("（草稿）", "(草稿)"), ("メモ", "めも"), ("ＡＢＣ", "ABC")])
    func `A title is written back when AppleScript takes it for equal`(old: String, new: String) async throws {
        let notes = ScriptRunningNotes()
        notes.notes[TestStore.noteID]?.title = old
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        _ = try await server.executeToolCall(
            name: "update_note", arguments: ["id": .string(TestStore.noteID), "title": .string(new)]
        )
        #expect(notes.notes[TestStore.noteID]?.title == new)
        _ = try await server.executeToolCall(name: "undo", arguments: [:])
        #expect(notes.written?.title == old)
    }

    private static let pieces = [
        "\n", "\n", "\n\n", "\"", "\\", "\\n", "\\r", "\\\"", "\t", "\r", " & return & ", "¬", "«data»", "--", "(*", "*)",
        "end tell", "<div>", "</div>", "&quot;", "a", "Z", "0", " ", "é", "中文", "👩‍👩‍👧", "\u{301}", "{", "}", "|", "$(x)"
    ]

    /// Scalar by scalar: for Swift a line break and a combining mark after it are
    /// one character, which a search for a line break does not find.
    private static func withReturns(_ text: String) -> [Unicode.Scalar] {
        text.unicodeScalars.map { $0 == "\n" ? "\r" : $0 }
    }

    /// What AppleScript reads from the literal.
    private static func read(_ text: String) throws -> [Unicode.Scalar] {
        Array(try NotesController().runReturningString("return \(AppleScriptEscape.quote(text))").unicodeScalars)
    }

    // spectra-scenario: note-undo / Text is put into a script / characters that end or change a literal
    @Test(arguments: [
        ("a\"\u{301}b", "a\"\u{301}b"), ("a\\rb", "a\\rb"), ("a\tb", "a\tb"), ("a\nb", "a\rb"), ("a\0b", "ab"),
        ("\u{FEFF}a\u{FEFF}b", "a\u{FEFF}b")
    ])
    func `A literal is read as the text`(text: String, expected: String) throws {
        #expect(try Self.read(text) == Array(expected.unicodeScalars))
    }

    /// A copy of the whole text for each quotation mark would take minutes.
    @Test(.timeLimit(.minutes(1))) func `Escaping takes time in proportion to the length`() {
        let literal = AppleScriptEscape.quote(String(repeating: "\"", count: 4_000_000))
        #expect(literal.utf8.count == 8_000_002)
    }

    // spectra-scenario: note-undo / Text is put into a script / 20,000 lines
    @Test func `A literal of 20,000 lines is read as the text`() throws {
        let text = (1...20_000).map { "line \($0)" }.joined(separator: "\n")
        #expect(try Self.read(text) == Self.withReturns(text))
    }

    /// Line breaks become `\r`, which is how AppleScript writes them; every other
    /// character has to come back, whatever the text and its length.
    @Test(arguments: [UInt64](1...40))
    func `Random text comes back from the script`(seed: UInt64) async throws {
        var generator = SeededGenerator(state: seed)
        let length = seed % 8 == 0 ? Int.random(in: 20_000...60_000, using: &generator) : Int.random(in: 0...200, using: &generator)
        let body = (0..<length).map { _ in Self.pieces.randomElement(using: &generator)! }.joined()
        let title = (0..<8).map { _ in Self.pieces.randomElement(using: &generator)! }.joined()

        let written = try await writtenBack(title: title, body: body)

        #expect(
            Array(written.body.unicodeScalars) == Self.withReturns(body),
            "seed \(seed), \(length) pieces, body \(body.prefix(400).debugDescription)"
        )
        #expect(Array(written.title.unicodeScalars) == Self.withReturns(title), "seed \(seed), title \(title.debugDescription)")
    }
}
