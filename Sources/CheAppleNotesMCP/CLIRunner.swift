import Foundation
import CheMCPKit

/// Handles --cli mode: parse CLI args or stdin JSON, dispatch to tool handler, print result.
enum CLIRunner {

    enum CLIError: LocalizedError {
        case missingToolName
        case danglingKey(String)
        case missingToolField
        case invalidJSON(String)
        case strayWord(String, after: String?)
        case wordBeforeCLI(String)
        case repeatedOption(String)
        case unknownField(String)
        case argumentsNotObject
        case unknownName(String, of: String, has: [String])

        var errorDescription: String? {
            switch self {
            case .missingToolName:
                return "Missing tool name. Usage: CheAppleNotesMCP --cli <tool_name> [--key value ...]"
            case .danglingKey(let key):
                return "Argument '--\(key)' has no value. All arguments require a value."
            case .missingToolField:
                return "JSON input must contain a 'tool' field. Expected: {\"tool\":\"...\",\"arguments\":{...}}"
            case .invalidJSON(let detail):
                return "Invalid JSON input: \(detail)"
            case .strayWord(let word, let option):
                let place = option.map { ", after \($0)" } ?? ""
                return "\"\(word)\" belongs to no option\(place). A value with a space needs quotation marks. Nothing was done."
            case .wordBeforeCLI(let word):
                return "\"\(word)\" is in front of --cli. Options belong after the name of the tool. Nothing was done."
            case .repeatedOption(let option):
                return "\(option) is given more than once. Nothing was done."
            case .unknownField(let name):
                return "JSON input has only the fields \"tool\" and \"arguments\", and not \"\(name)\". Nothing was done."
            case .argumentsNotObject:
                return "\"arguments\" has to be an object. Nothing was done."
            case .unknownName(let name, let owner, let names):
                let takes = names.isEmpty ? "none" : names.joined(separator: ", ")
                return "\(owner) has no argument \"\(name)\". It takes \(takes). Nothing was done."
            }
        }
    }

    static func parseArgs(_ args: [String]) throws -> (tool: String, arguments: [String: String]) {
        guard let cliIndex = args.firstIndex(of: "--cli"),
              cliIndex + 1 < args.count
        else {
            throw CLIError.missingToolName
        }

        let toolName = args[cliIndex + 1]

        var arguments: [String: String] = [:]
        var last: String?
        var i = cliIndex + 2
        while i < args.count {
            let arg = args[i]
            guard arg.hasPrefix("--") else {
                throw CLIError.strayWord(arg, after: last)
            }
            let key = String(arg.dropFirst(2))
            guard i + 1 < args.count else {
                throw CLIError.danglingKey(key)
            }
            guard arguments[key] == nil else {
                throw CLIError.repeatedOption(arg)
            }
            arguments[key] = args[i + 1]
            last = "\(arg) \"\(args[i + 1])\""
            i += 2
        }

        return (toolName, arguments)
    }

    static func inferValue(_ str: String) -> Value {
        if str == "true" { return .bool(true) }
        if str == "false" { return .bool(false) }
        if let intVal = Int(str) { return .int(intVal) }
        if str.contains("."), let dblVal = Double(str) { return .double(dblVal) }
        if (str.hasPrefix("[") || str.hasPrefix("{")),
           let data = str.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data)
        {
            return jsonToValue(parsed)
        }
        return .string(str)
    }

    /// The tool and its arguments, from options. An argument that the tool takes
    /// as text stays as typed: a folder can have the name `007`.
    static func parseOptions(
        _ args: [String], for server: CheAppleNotesMCPServer
    ) throws -> (tool: String, arguments: [String: Value]) {
        let (tool, options) = try parseArgs(args)
        let texts = server.textArguments(of: tool)
        var arguments: [String: Value] = [:]
        for (key, value) in options {
            arguments[key] = texts.contains(key) ? .string(value) : inferValue(value)
        }
        return (tool, arguments)
    }

    static func jsonToValue(_ obj: Any) -> Value {
        switch obj {
        case let str as String:
            return .string(str)
        case let num as NSNumber:
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                return .bool(num.boolValue)
            }
            if num.doubleValue == Double(num.intValue) && !"\(num)".contains(".") {
                return .int(num.intValue)
            }
            return .double(num.doubleValue)
        case let arr as [Any]:
            return .array(arr.map { jsonToValue($0) })
        case let dict as [String: Any]:
            return .object(dict.mapValues { jsonToValue($0) })
        case is NSNull:
            return .null
        default:
            return .string("\(obj)")
        }
    }

    static func parseJSONInputToValues(_ input: String) throws -> (tool: String, arguments: [String: Value]) {
        guard let data = input.data(using: .utf8),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            throw CLIError.invalidJSON("could not parse as JSON object")
        }

        guard let toolName = json["tool"] as? String else {
            throw CLIError.missingToolField
        }

        if let unknown = json.filter({ !["tool", "arguments"].contains($0.key) && !($0.value is NSNull) }).keys.min() {
            throw CLIError.unknownField(unknown)
        }

        switch json["arguments"] {
        case nil, is NSNull:
            return (toolName, [:])
        case let arguments as [String: Any]:
            return (toolName, arguments.mapValues(jsonToValue))
        default:
            throw CLIError.argumentsNotObject
        }
    }

    /// The call that the options, or the JSON on the standard input, ask for.
    /// - Parameter standardInput: its text, or nil when it is a terminal.
    static func readCall(
        _ args: [String], standardInput: () -> String?, for server: CheAppleNotesMCPServer
    ) throws -> (tool: String, arguments: [String: Value]) {
        // The first word is the path of the program.
        if args.count > 1, args[1] != "--cli" { throw CLIError.wordBeforeCLI(args[1]) }
        let call: (tool: String, arguments: [String: Value])
        if hasToolNameInArgs(args) {
            call = try parseOptions(args, for: server)
        } else {
            // Options without the name of a tool would be ignored next to the JSON.
            guard args.last == "--cli",
                  let input = standardInput()?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !input.isEmpty
            else {
                throw CLIError.missingToolName
            }
            call = try parseJSONInputToValues(input)
        }
        // An unknown tool is an error of the call itself.
        guard let names = server.argumentNames(of: call.tool) else { return call }
        try refuseUnknownNames(in: call.arguments, of: call.tool, has: names)
        if names.contains("notes"), case .array(let entries)? = call.arguments["notes"] {
            for (index, entry) in entries.enumerated() {
                guard case .object(let fields) = entry else { continue }
                try refuseUnknownNames(in: fields, of: "notes[\(index)]", has: CheAppleNotesMCPServer.noteEntryFields)
            }
        }
        return call
    }

    /// A name with the value null is not given, so it stops nothing.
    private static func refuseUnknownNames(in fields: [String: Value], of owner: String, has names: Set<String>) throws {
        if let unknown = fields.filter({ $0.value != .null && !names.contains($0.key) }).keys.min() {
            throw CLIError.unknownName(unknown, of: owner, has: names.sorted())
        }
    }

    private static func hasToolNameInArgs(_ args: [String]) -> Bool {
        guard let cliIndex = args.firstIndex(of: "--cli"),
              cliIndex + 1 < args.count
        else { return false }
        return !args[cliIndex + 1].hasPrefix("--")
    }

    static func run(server: CheAppleNotesMCPServer, args: [String]) async {
        do {
            let (toolName, mcpArgs) = try readCall(args, standardInput: {
                guard isatty(fileno(stdin)) == 0 else { return nil }
                return String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8)
            }, for: server)

            let result = try await server.executeToolCall(name: toolName, arguments: mcpArgs)
            print(result)
            // Not on the standard output, which has the JSON and nothing else.
            if let notice = server.notice(after: toolName, arguments: mcpArgs) {
                FileHandle.standardError.write(Data((notice + "\n").utf8))
            }
        } catch {
            let errorJSON: [String: Any] = [
                "error": true,
                "message": error.localizedDescription,
            ]
            if let data = try? JSONSerialization.data(withJSONObject: errorJSON, options: [.sortedKeys]),
               let str = String(data: data, encoding: .utf8)
            {
                print(str)
            } else {
                let escaped = error.localizedDescription
                    .replacingOccurrences(of: "\\", with: "\\\\")
                    .replacingOccurrences(of: "\"", with: "\\\"")
                    .replacingOccurrences(of: "\n", with: "\\n")
                print("{\"error\":true,\"message\":\"\(escaped)\"}")
            }
            exit(1)
        }
    }
}
