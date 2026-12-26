import Foundation
import CheMCPKit
import Testing
@testable import CheAppleNotesMCP

/// `delete_folder` hands a folder to Notes only when Notes says that it has no
/// notes and no folders. The script of the tool runs here, without Notes: its
/// folder is a record, and the delete is an error with a number of its own.
@Suite struct DeleteFolderTests {
    private static let askedToDelete = 4242

    /// The folder as a record of AppleScript. A field that is left out cannot be read.
    private func numberOfError(folder record: String) async throws -> (number: Int, message: String) {
        let notes = NotesController(runScript: { source in
            let script = source
                .replacingOccurrences(of: "tell application \"Notes\"", with: "tell me")
                .replacingOccurrences(of: "folder id \"\(TestStore.archiveID)\"", with: record)
                .replacingOccurrences(of: "notes of f", with: "notesInside of f")
                .replacingOccurrences(of: "folders of f", with: "foldersInside of f")
                .replacingOccurrences(of: "delete f\n", with: "error \"asked to delete\" number \(Self.askedToDelete)\n")
            try #require(!script.contains("Notes\""), "this test does not talk to Notes")
            try #require(script.contains(record))
            return try NotesController.execute(script)
        })
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        let error = await #expect(throws: NotesController.ControllerError.self) {
            _ = try await server.executeToolCall(name: "delete_folder", arguments: ["id": .string(TestStore.archiveID)])
        }
        guard case .executionFailed(let number, let message)? = error else { return (0, "") }
        return (number, message)
    }

    // spectra-scenario: notes-store-reading / Folder has something inside / notes, folders or neither
    @Test func `Only a folder without notes and without folders is deleted`() async throws {
        #expect(try await numberOfError(folder: "{notesInside:{}, foldersInside:{}}").number == Self.askedToDelete)

        let withNote = try await numberOfError(folder: "{notesInside:{1}, foldersInside:{}}")
        #expect(withNote.message == "Folder is not empty: it has notes. Nothing was deleted.")
        for folder in ["{notesInside:{}, foldersInside:{1}}", "{notesInside:{}, foldersInside:{1, 2}}"] {
            let withFolder = try await numberOfError(folder: folder)
            #expect(withFolder.message == "Folder is not empty: it has a folder inside it. Nothing was deleted.")
            #expect(withFolder.number != Self.askedToDelete)
        }
    }

    // spectra-scenario: notes-store-reading / Folder has something inside / Notes does not tell
    @Test(arguments: [
        "{notesInside:{}}", "{foldersInside:{}}", "{notesInside:{}, foldersInside:missing value}",
        "{notesInside:missing value, foldersInside:{}}",
    ])
    func `A folder that Notes does not count is not deleted`(folder: String) async throws {
        let number = try await numberOfError(folder: folder).number
        #expect(number != Self.askedToDelete)
        #expect(number != 0)
    }
}
