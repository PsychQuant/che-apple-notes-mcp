import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Notes answers with an empty list, for example for a folder without notes.
/// The scripts here run in this process and do not talk to any application.
@Suite("EmptyListTests")
struct EmptyListTests {

    private static func controller(answering script: String) -> NotesController {
        NotesController { _ in try NotesController.execute(script) }
    }

    private static func rows(_ answer: String) throws -> [Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [Any])
    }

    @Test func anEmptyListIsAnEmptyList() throws {
        #expect(try Self.controller(answering: "return {}").runReturningList("") == [])
    }

    @Test func aListKeepsItsItemsInOrder() throws {
        #expect(try Self.controller(answering: "return {\"a\", \"b\"}").runReturningList("") == ["a", "b"])
        #expect(try Self.controller(answering: "return {\"a\"}").runReturningList("") == ["a"])
    }

    // spectra-scenario: notes-store-reading / Notes has nothing to list / folder without notes
    @Test func aToolAnswersWithAnEmptyListAndTheServerGoesOn() async throws {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: Self.controller(answering: "return {}"))
        let notes = try await server.executeToolCall(name: "list_notes", arguments: ["folder": .string("Inbox")])
        #expect(try Self.rows(notes).isEmpty)
        let folders = try await server.executeToolCall(name: "list_folders", arguments: [:])
        #expect(try Self.rows(folders).isEmpty)
    }

    /// The call that the issue was found with. It does not read a list from Notes any more.
    @Test func createNotesBatchWithoutNotesMakesNothing() async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let answer = try await server.executeToolCall(name: "create_notes_batch", arguments: ["notes": .array([])])
        let result = try #require(try JSONSerialization.jsonObject(with: Data(answer.utf8)) as? [String: Any])
        #expect(result["count"] as? Int == 0)
        #expect(result["ids"] as? [String] == [])
        #expect(notes.writes.isEmpty)
    }
}
