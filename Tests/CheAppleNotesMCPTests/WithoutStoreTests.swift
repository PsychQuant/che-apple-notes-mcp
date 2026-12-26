import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// The answers of a server that may not read the store, so that Notes gives them.
/// A script stands in for Notes: it runs in this process and talks to no application.
@Suite struct WithoutStoreTests {
    private let directory: TemporaryDirectory

    init() throws {
        directory = try TemporaryDirectory()
    }

    /// 2030-01-02 03:04:05 in the time zone of this Mac, as a date of AppleScript.
    private static let makeDate = """
        set d to current date
        set day of d to 1
        set year of d to 2030
        set month of d to 1
        set day of d to 2
        set time of d to 3 * hours + 4 * minutes + 5

        """
    private static var date: String {
        let parts = DateComponents(year: 2030, month: 1, day: 2, hour: 3, minute: 4, second: 5)
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: Calendar(identifier: .gregorian).date(from: parts)!)
    }

    private func server(answering list: String) async -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: nil, notes: NotesController { _ in
            try NotesController.execute(Self.makeDate + "return \(list)")
        })
    }

    private func rows(_ server: CheAppleNotesMCPServer, _ tool: String, _ arguments: [String: Value] = [:]) async throws -> [[String: Any]] {
        let text = try await server.executeToolCall(name: tool, arguments: arguments)
        let answer = try JSONSerialization.jsonObject(with: Data(text.utf8))
        return try #require(answer as? [[String: Any]] ?? (answer as? [String: Any]).map { [$0] })
    }

    // spectra-scenario: notes-store-reading / Row of a list comes from Notes / name with a tab
    @Test func `A tab in a name does not take the row out of the list`() async throws {
        let notes = try await rows(await server(answering: """
            {{"id-1", "a\\tb", d, d, false}, {"id-2", "Plain", d, d, true}}
            """), "list_notes", ["folder": "Inbox"])
        #expect(notes.map { $0["title"] as? String } == ["a\tb", "Plain"])
        #expect(notes.map { $0["shared"] as? Bool } == [false, true])

        let folders = try await rows(await server(answering: """
            {{"Ho\\tme", "In\\tbox", "id-3", true}}
            """), "list_folders")
        #expect(folders.map { $0["title"] as? String } == ["In\tbox"])
        #expect(folders.map { $0["account_name"] as? String } == ["Ho\tme"])
        #expect(folders.map { $0["shared"] as? Bool } == [true])
    }

    // spectra-scenario: notes-store-reading / Row of a list comes from Notes / row that cannot be read
    @Test func `A row that cannot be read is an error and not left out`() async throws {
        for (tool, list) in [
            ("list_notes", "{{\"id-1\", \"One\", d, d, false}, {\"id-2\", \"Two\"}}"), ("list_notes", "{{missing value, \"One\", d, d, false}}"),
            ("list_folders", "{{\"Home\", \"Inbox\", \"id-3\", false}, \"Archive\"}"),
        ] {
            let server = await server(answering: list)
            let error = await #expect(throws: NotesController.ControllerError.self) {
                _ = try await server.executeToolCall(name: tool, arguments: [:])
            }
            #expect(error?.errorDescription?.contains("a row of the list cannot be read") == true)
        }
    }

    // spectra-scenario: notes-store-reading / Answer comes from Notes / same names as from the store
    @Test func `The fields have the names of the store, and those that are missing are listed`() async throws {
        let store = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory, dated: true), notes: FakeNotes())
        let full = "{\"Plain\", \"<div>x</div>\", d, d, \"Inbox\", \"Home\", \"false\", \"id-3\", \"false\", \"true\"}"
        for (tool, arguments, list) in [
            ("list_folders", [:], "{{\"Home\", \"Inbox\", \"id-3\", false}}"),
            ("list_notes", ["folder": "Inbox"], "{{\"id-1\", \"Plain\", d, d, false}}"),
            ("get_note", ["id": .string(TestStore.noteID)], full),
        ] as [(String, [String: Value], String)] {
            let row = try #require(try await rows(await server(answering: list), tool, arguments).first)
            let missing = try #require(row["missing_fields"] as? [String])
            #expect(missing == missing.sorted())
            let given = Set(row.keys).subtracting(["source", "missing_fields"])
            #expect(given.isDisjoint(with: missing), "\(tool)")
            let fromStore = Set(try #require(try await rows(store, tool, arguments).first).keys)
            // The test store has no body to decode.
            #expect(given.union(missing).subtracting(["body_html", "body_text"]) == fromStore.subtracting(["body_html", "body_text", "body_decode_error"]), "\(tool)")
            #expect(row["source"] as? String == "applescript")
        }
    }

    // spectra-scenario: notes-store-reading / Date comes from Notes / form of the date
    @Test func `A date from Notes has the form of a date from the store and can be a filter`() async throws {
        let note = try #require(try await rows(await server(answering: "{{\"id-1\", \"Plain\", d, d, false}}"), "list_notes").first)
        let full = "{\"Plain\", \"<div>x</div>\", d, d, \"Inbox\", \"Home\", \"false\", \"id-3\", \"false\", \"true\"}"
        let one = try #require(try await rows(await server(answering: full), "get_note", ["id": .string(TestStore.noteID)]).first)
        for row in [note, one] {
            #expect(row["created_at"] as? String == Self.date)
            #expect(row["modified_at"] as? String == Self.date)
        }
        let store = await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: FakeNotes())
        #expect(try await rows(store, "list_notes", ["created_after": .string(Self.date)]).isEmpty)
    }

    // spectra-scenario: notes-store-reading / Answer comes from Notes / date that Notes does not tell
    @Test func `A date that Notes does not tell is one of the missing fields`() async throws {
        let row = try #require(try await rows(await server(answering: "{{\"id-1\", \"Plain\", missing value, d, false}}"), "list_notes").first)
        #expect(row["created_at"] == nil)
        #expect(row["modified_at"] as? String == Self.date)
        #expect((row["missing_fields"] as? [String])?.contains("created_at") == true)
    }

    // spectra-scenario: notes-store-reading / Filter needs the store / each argument without the store
    @Test func `An argument that only the store can honour is refused by name`() async throws {
        let notes = FakeNotes()
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let date: Value = "2030-01-01T00:00:00Z"
        for (name, values) in [
            "folder_id": ["FOLDER-2", .string(TestStore.inboxID)], "pinned": [true, false], "locked": [true, false],
            "created_after": [date], "created_before": [date], "modified_after": [date], "modified_before": [date],
            "shared": [true, false], "sort": ["asc", "desc"], "include_body": [true],
        ] as [String: [Value]] {
            for value in values {
                let error = await #expect(throws: NotesServerError.self, "\(name) \(value)") {
                    _ = try await server.executeToolCall(name: "list_notes", arguments: ["folder": "Inbox", name: value])
                }
                #expect(error?.errorDescription?.hasPrefix("Feature 'list_notes \(name)") == true, "\(name) \(value)")
                #expect(error?.errorDescription?.contains("requires Full Disk Access") == true)
            }
        }
        #expect(notes.listingScripts.isEmpty)

        for honoured in [["include_body": false], ["pinned": .null, "sort": .null], ["account": "Home", "limit": 2]] as [[String: Value]] {
            _ = try await server.executeToolCall(name: "list_notes", arguments: honoured)
        }
        #expect(notes.listingScripts.count == 3)
    }
}
