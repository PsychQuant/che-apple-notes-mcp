import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// Examples of `openspec/specs/note-undo/spec.md` about the batch tools.
@Suite struct BatchToolsTests {
    private let notes = FakeNotes()
    private let known = TestStore.noteID
    private let unknown = "x-coredata://STORE-1/ICNote/p99"

    private func makeServer() async -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
    }

    private func json(_ text: some StringProtocol) throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }

    private func call(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ args: [String: Value] = [:]
    ) async throws -> [String: Any] {
        try json(try await server.executeToolCall(name: tool, arguments: args))
    }

    /// Calls a tool that has to fail, and returns the text the client gets.
    private func failure(
        _ server: CheAppleNotesMCPServer, _ tool: String, _ args: [String: Value]
    ) async throws -> String {
        let error = await #expect(throws: (any Error).self) {
            try await server.executeToolCall(name: tool, arguments: args)
        }
        return try #require(error).localizedDescription
    }

    /// The object at the end of the text of a batch that stopped.
    private func details(_ text: String) throws -> [String: Any] {
        let start = try #require(text.range(of: "\n{"), "no details in: \(text)")
        return try json(text[start.lowerBound...])
    }

    private func create(_ server: CheAppleNotesMCPServer, _ title: String) async throws -> String {
        let made = try await call(server, "create_note", ["title": .string(title), "body_text": .string("x")])
        return try #require(made["id"] as? String)
    }

    private func ids(_ ids: String...) -> Value { .array(ids.map { .string($0) }) }

    private func entry(_ title: String, folder: String? = nil) -> Value {
        var fields: [String: Value] = ["title": .string(title), "body_text": .string("x")]
        if let folder { fields["folder"] = .string(folder) }
        return .object(fields)
    }

    // MARK: - Stopping

    // spectra-scenario: note-undo / Item in the middle fails / move stops
    @Test func `A move that stops says which notes were moved`() async throws {
        let server = await makeServer()
        let other = try await create(server, "B")

        let text = try await failure(
            server, "move_notes_batch", ["ids": ids(known, unknown, other), "folder": .string("Archive")]
        )
        let done = try details(text)
        #expect(text.contains("-1728"))
        #expect(done["moved"] as? [String] == [known])
        #expect(done["failed"] as? String == unknown)
        #expect(done["not_tried"] as? [String] == [other])
        #expect(notes.notes[known]?.folderID == TestStore.archiveID)
        #expect(notes.notes[other]?.folderID == TestStore.inboxID)
    }

    // spectra-scenario: note-undo / Item in the middle fails / delete stops
    @Test func `A delete that stops says which notes were deleted`() async throws {
        let server = await makeServer()
        let other = try await create(server, "B")

        let text = try await failure(server, "delete_notes_batch", ["ids": ids(known, unknown, other)])
        let done = try details(text)
        #expect(text.contains("-1728"))
        #expect(done["deleted"] as? [String] == [known])
        #expect(done["already_in_recently_deleted"] as? [String] == [])
        #expect(done["failed"] as? String == unknown)
        #expect(done["not_tried"] as? [String] == [other])
        #expect(notes.notes[known]?.folderID == FakeNotes.trashID)
        #expect(notes.notes[other]?.folderID == TestStore.inboxID)
    }

    // spectra-scenario: note-undo / Item in the middle fails / create stops
    @Test func `A create that stops leaves its notes in the undo history`() async throws {
        let server = await makeServer()
        let old = try await create(server, "Old")

        let text = try await failure(
            server, "create_notes_batch",
            ["notes": .array([entry("One"), entry("Two", folder: "No such folder"), entry("Three")])]
        )
        let done = try details(text)
        let one = try #require(notes.notes.first { $0.value.title == "One" }?.key)
        #expect(text.contains("-1728"))
        #expect(done["ids"] as? [String] == [one])
        #expect(done["count"] as? Int == 1)
        #expect(done["failed_index"] as? Int == 1)
        #expect(!notes.notes.values.contains { $0.title == "Three" })

        #expect(try await call(server, "undo")["undone"] as? Bool == true)
        #expect(notes.notes[one]?.folderID == FakeNotes.trashID)
        #expect(notes.notes[old]?.folderID == TestStore.inboxID)
    }

    // spectra-scenario: note-undo / Notes does not say whether the item was done / write or look fails
    @Test(
        arguments: ["create_notes_batch", "move_notes_batch", "delete_notes_batch"],
        [(number: -1712, doubt: true), (number: -609, doubt: true), (number: -1728, doubt: false), (number: -1743, doubt: false), (number: -600, doubt: false)]
    )
    func `A write that failed may have been done unless Notes was not asked or had nothing to write to`(
        tool: String, error: (number: Int, doubt: Bool)
    ) async throws {
        let server = await makeServer()
        notes.writeError = NotesController.ControllerError.executionFailed(number: error.number, message: "No.")

        let text = try await failure(
            server, tool, ["ids": ids(known), "folder": .string("Archive"), "notes": .array([entry("One")])]
        )
        #expect(text.contains("\(error.number)"))
        #expect(text.contains("may have been done") == error.doubt)
        #expect(notes.writes.count == 1)
    }

    // spectra-scenario: note-undo / Notes does not say whether the item was done / write or look fails
    @Test func `A look that is not answered in time deletes nothing`() async throws {
        let server = await makeServer()
        notes.readError = FakeNotes.timedOut

        let text = try await failure(server, "delete_notes_batch", ["ids": ids(known)])
        #expect(text.contains("-1712"))
        #expect(!text.contains("may have been done"))
        #expect(try details(text)["failed"] as? String == known)
        #expect(notes.writes.isEmpty)
    }

    // spectra-scenario: note-undo / Moved note is not found under its old id / moved notes cannot be found again
    @Test func `A note that is gone from its old id counts as moved`() async throws {
        let scripts = NotesController { source in
            let isRead = source.split(separator: "\n").contains { $0.contains("note id") && !$0.contains("move note id") }
            if isRead { throw FakeNotes.noSuchObject }
            return NSAppleEventDescriptor(string: "moved")
        }
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: scripts)

        let done = try await call(server, "move_notes_batch", ["ids": ids(known, unknown), "folder": .string("Archive")])
        #expect(done["moved_count"] as? Int == 2)
    }

    // MARK: - Notes in Recently Deleted

    // spectra-scenario: note-undo / Batch has a note that is in Recently Deleted / same call again
    @Test func `Repeating a delete that stopped loses no note`() async throws {
        let server = await makeServer()
        _ = try await failure(server, "delete_notes_batch", ["ids": ids(known, unknown)])

        let done = try details(try await failure(server, "delete_notes_batch", ["ids": ids(known, unknown)]))
        #expect(done["deleted"] as? [String] == [])
        #expect(done["already_in_recently_deleted"] as? [String] == [known])
        #expect(done["failed"] as? String == unknown)
        #expect(notes.writes == ["delete \(known)"])
        #expect(notes.notes[known]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Batch has a note that is in Recently Deleted / one of two is already there
    @Test func `A note in Recently Deleted stays there and the batch goes on`() async throws {
        let server = await makeServer()
        let other = try await create(server, "B")
        notes.notes[known]?.folderID = FakeNotes.trashID

        let done = try await call(server, "delete_notes_batch", ["ids": ids(known, other)])
        #expect(done["deleted_count"] as? Int == 1)
        #expect(done["already_in_recently_deleted"] as? [String] == [known])
        #expect(notes.notes[known]?.folderID == FakeNotes.trashID)
        #expect(notes.notes[other]?.folderID == FakeNotes.trashID)
    }

    // spectra-scenario: note-undo / Folder is not told to the batch / batch without a folder
    @Test func `A batch does not delete a note whose folder is not told`() async throws {
        let server = await makeServer()
        notes.hidesFolder = true

        let text = try await failure(server, "delete_notes_batch", ["ids": ids(known)])
        #expect(text.contains("did not say which folder"))
        #expect(try details(text)["failed"] as? String == known)
        #expect(notes.writes.isEmpty)
        #expect(notes.notes[known]?.folderID == TestStore.inboxID)
    }
}
