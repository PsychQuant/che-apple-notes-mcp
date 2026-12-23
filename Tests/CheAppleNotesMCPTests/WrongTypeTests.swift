import MCP
import Testing
@testable import CheAppleNotesMCP

/// Arguments that are a number, a switch or a list by the schema and arrive as something else.
@Suite struct WrongTypeTests {
    /// Written out, and compared with the schemas below, so that a wrong schema does not go unseen.
    private static let expected: [String: [String: String]] = [
        "list_folders": ["shared": "true or false"],
        "list_notes": [
            "pinned": "true or false", "locked": "true or false", "include_body": "true or false",
            "shared": "true or false", "limit": "a whole number",
        ],
        "list_notes_quick": ["include_body": "true or false", "limit": "a whole number"],
        "search_notes": ["shared": "true or false", "limit": "a whole number", "keywords": "a list"],
        "create_notes_batch": ["notes": "a list"],
        "move_notes_batch": ["ids": "a list"],
        "delete_notes_batch": ["ids": "a list"],
    ]
    private static let right: [String: Value] = ["true or false": true, "a whole number": 1, "a list": ["x"]]
    private static let others: [Value] = ["1", "true", "", "abc", 1, 1.5, 0.0, true, ["x"], [], ["a": 1], [:]]

    private let notes = FakeNotes()
    /// Kept for the whole test: the store in it is read by every call.
    private let directory: TemporaryDirectory

    init() throws {
        directory = try TemporaryDirectory()
    }

    private func makeServer() async throws -> CheAppleNotesMCPServer {
        await CheAppleNotesMCPServer(sqlite: try TestStore.makeReader(in: directory), notes: notes)
    }

    private func sameType(_ a: Value, _ b: Value) -> Bool {
        switch (a, b) {
        case (.bool, .bool), (.int, .int), (.array, .array): return true
        default: return false
        }
    }

    // spectra-scenario: mcp-arguments / Argument has another type / limit as a text
    @Test func `A limit that is a text is an error and not a list without a limit`() async throws {
        let server = try await makeServer()
        let (tool, options) = try CLIRunner.parseOptions(["notes", "--cli", "list_notes", "--limit", "abc"], for: server)
        for arguments in [["limit": "1"], options] {
            let error = await #expect(throws: NotesServerError.self) {
                _ = try await server.executeToolCall(name: tool, arguments: arguments)
            }
            #expect(error?.errorDescription == "limit is not a whole number. Nothing was done.")
        }
    }

    // spectra-scenario: mcp-arguments / Argument has another type / every such argument of every tool
    @Test func `Every number, switch and list of every tool is checked`() async throws {
        let server = try await makeServer()
        let before = notes.notes
        for (tool, arguments) in Self.expected {
            for (name, kind) in arguments {
                let right = try #require(Self.right[kind])
                for value in Self.others where !sameType(value, right) {
                    // The other arguments are right, so only this one can stop the call.
                    var call: [String: Value] = ["range": "recent", "keyword": "Groceries", "folder": "Inbox"]
                    call[name] = value
                    let error = await #expect(throws: NotesServerError.self, "\(tool) \(name) \(value)") {
                        _ = try await server.executeToolCall(name: tool, arguments: call)
                    }
                    #expect(error?.errorDescription == "\(name) is not \(kind). Nothing was done.", "\(tool) \(name) \(value)")
                }
            }
        }
        #expect(notes.writes.isEmpty)
        #expect(notes.notes == before)
    }

    @Test func `The list of this suite has every argument that is not text`() async {
        let server = await CheAppleNotesMCPServer(sqlite: nil, notes: notes)
        for tool in server.tools {
            guard case .object(let schema) = tool.inputSchema, case .object(let properties)? = schema["properties"] else { continue }
            let texts = server.textArguments(of: tool.name)
            #expect(Set(properties.keys).subtracting(texts) == Set(Self.expected[tool.name, default: [:]].keys), "\(tool.name)")
        }
    }

    // spectra-scenario: mcp-arguments / Argument has its type or is null / right values and null
    @Test func `Right values work, and null counts as not given`() async throws {
        let server = try await makeServer()
        let all = try await server.executeToolCall(name: "list_notes", arguments: [:])
        #expect(try await server.executeToolCall(name: "list_notes", arguments: ["limit": 0]).filter { !$0.isWhitespace } == "[]")
        #expect(all.contains("Groceries"))
        for name in ["limit", "pinned", "locked", "include_body", "shared"] {
            #expect(try await server.executeToolCall(name: "list_notes", arguments: [name: .null]) == all)
        }
        let one = try await server.executeToolCall(name: "search_notes", arguments: ["keyword": "Groceries"])
        #expect(try await server.executeToolCall(name: "search_notes", arguments: ["keyword": "Groceries", "keywords": .null]) == one)
        #expect(try await server.executeToolCall(name: "search_notes", arguments: ["keywords": ["Groceries"], "shared": false, "limit": 5]) == one)
    }
}
