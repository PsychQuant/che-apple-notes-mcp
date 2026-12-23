import Foundation
import MCP
import SQLite3
import Testing
@testable import CheAppleNotesMCP

/// The date filters of `list_notes`, on a store whose note is of 2020-01-01.
@Suite struct DateFilterTests {
    private static let names = ["created_after", "created_before", "modified_after", "modified_before"]

    private let directory: TemporaryDirectory

    init() throws {
        directory = try TemporaryDirectory()
    }

    private func makeServer() async throws -> CheAppleNotesMCPServer {
        _ = try TestStore.makeReader(in: directory)
        let url = directory.url.appendingPathComponent("NoteStore.sqlite")
        let date = try #require(ISO8601DateFormatter().date(from: "2020-01-01T00:00:00Z")).timeIntervalSinceReferenceDate
        var db: OpaquePointer?
        try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }
        let sql = "UPDATE ZICCLOUDSYNCINGOBJECT SET ZCREATIONDATE3 = \(date), ZMODIFICATIONDATE1 = \(date) WHERE Z_PK = 3"
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
        return await CheAppleNotesMCPServer(sqlite: try NotesStoreReader(at: url))
    }

    // spectra-scenario: notes-store-reading / Date cannot be read / dates that cannot be read
    @Test(arguments: names, ["2030-01-01", "2030-01-01T00:00:00", "2030-01-01T00:00:00.000Z", "next-week", "", 2030] as [Value])
    func `A date that cannot be read is refused`(name: String, value: Value) async throws {
        for server in [try await makeServer(), await CheAppleNotesMCPServer(sqlite: nil, notes: FakeNotes())] {
            let error = await #expect(throws: NotesServerError.self) {
                _ = try await server.executeToolCall(name: "list_notes", arguments: [name: value])
            }
            let text = error?.errorDescription ?? ""
            #expect(text.hasPrefix("\(name) cannot be read as a date."), "\(text)")
            #expect(text.contains("2030-01-01T00:00:00Z"), "\(text)")
        }
    }

    // spectra-scenario: notes-store-reading / Date can be read / dates that can be read
    @Test(arguments: names)
    func `A date with a time and a time zone filters`(name: String) async throws {
        let server = try await makeServer()
        for (date, isLater) in [("2030-01-01T00:00:00Z", true), ("2010-01-01T00:00:00+08:00", false)] {
            let answer = try await server.executeToolCall(name: "list_notes", arguments: [name: .string(date)])
            #expect(answer.contains("Groceries") == (name.hasSuffix("before") == isLater), "\(name) \(date)")
        }
    }
}
