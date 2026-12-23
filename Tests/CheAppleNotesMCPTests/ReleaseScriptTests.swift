import Foundation
import Testing

/// `scripts/release.sh`, as far as it goes without a signing identity, a build or a network.
@Suite struct ReleaseScriptTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let otherFiles = ["Sources/CheAppleNotesMCP/Entitlements.plist", "mcpb/PRIVACY.md", "Makefile"]
    private static let versionFiles = ["Sources/CheAppleNotesMCP/Version.swift", "Sources/CheAppleNotesMCP/Info.plist", "mcpb/manifest.json"]

    /// Stand-ins for the tools that look at the program or send it to Apple.
    private static let tools = [
        "lipo": "echo x86_64 arm64",
        "arch": #"echo "CheAppleNotesMCP $(sed -n 's/.*current = "\(.*\)".*/\1/p' Sources/CheAppleNotesMCP/Version.swift)""#,
        "codesign": """
            case "$*" in
                *--check-notarization*) exit "$REFUSED_BY_CODESIGN" ;;
                *--entitlements*) cat Sources/CheAppleNotesMCP/Entitlements.plist ;;
                *-dvv*) printf 'Identifier=com.checheng.CheAppleNotesMCP\\nflags=0x10000(runtime)\\nAuthority=Developer ID Application: Somebody\\n' >&2 ;;
            esac
            """,
        "spctl": #"echo "source=$SOURCE" >&2"#,
        "xcrun": #"echo "  status: $STATUS""#,
        "npx": "exit 0",
    ]

    /// Runs a step with a program in `dist` and the stand-ins, and gives the files that are there after it.
    private func runWithProgram(
        _ step: String, status: String = "Accepted", codesign: Int = 0, spctl: String = "Notarized Developer ID", entitlements: String? = nil
    ) throws -> (status: Int32, error: String, files: [String: String]) {
        let tools = try TemporaryDirectory()
        for (name, text) in Self.tools {
            let url = tools.url.appendingPathComponent(name)
            try Data("#!/bin/bash\n\(text)\n".utf8).write(to: url)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        var files: [String: String] = [:]
        let result = try run(step, environment: [
            "PATH": "\(tools.url.path):/usr/bin:/bin:/usr/sbin:/sbin", "NOTARY_PROFILE": "none",
            "STATUS": status, "REFUSED_BY_CODESIGN": "\(codesign)", "SOURCE": spctl,
        ]) { root in
            if let entitlements {
                try Data("<plist version=\"1.0\"><dict>\(entitlements)</dict></plist>".utf8)
                    .write(to: root.appendingPathComponent("Sources/CheAppleNotesMCP/Entitlements.plist"))
            }
            let dist = root.appendingPathComponent("dist")
            try FileManager.default.createDirectory(at: dist, withIntermediateDirectories: true)
            for name in ["CheAppleNotesMCP", "CheAppleNotesMCP.sha256", "che-apple-notes-mcp.mcpb"] {
                try Data("old".utf8).write(to: dist.appendingPathComponent(name))
            }
        } after: { root in
            let dist = root.appendingPathComponent("dist")
            for name in try FileManager.default.contentsOfDirectory(atPath: dist.path) {
                files[name] = String(decoding: try Data(contentsOf: dist.appendingPathComponent(name)), as: UTF8.self)
            }
        }
        return (result.status, result.error, files)
    }

    /// Runs the script, or another command, in a folder that has the script and the files that it reads.
    private func run(
        _ step: String, with command: String = "scripts/release.sh", environment: [String: String] = [:], change: (URL) throws -> Void = { _ in },
        after: (URL) throws -> Void = { _ in }
    ) throws -> (status: Int32, error: String, dist: Bool) {
        let directory = try TemporaryDirectory()
        for path in ["scripts/release.sh"] + Self.versionFiles + Self.otherFiles {
            let copy = directory.url.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: Self.root.appendingPathComponent(path), to: copy)
        }
        try change(directory.url)

        let process = Process()
        let error = Pipe()
        process.currentDirectoryURL = directory.url
        process.executableURL = command.hasPrefix("/") ? URL(fileURLWithPath: command) : directory.url.appendingPathComponent(command)
        process.arguments = [step]
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"].merging(environment) { $1 }
        process.standardOutput = FileHandle.nullDevice
        process.standardError = error
        try process.run()
        let text = String(decoding: error.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        try after(directory.url)
        let dist = FileManager.default.fileExists(atPath: directory.url.appendingPathComponent("dist").path)
        return (process.terminationStatus, text, dist)
    }

    // spectra-scenario: release-files / Program is signed / entitlements file
    @Test func `The program asks for Apple events and for nothing else`() throws {
        let url = Self.root.appendingPathComponent("Sources/CheAppleNotesMCP/Entitlements.plist")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        #expect(plist as? [String: Bool] == ["com.apple.security.automation.apple-events": true])
    }

    // spectra-scenario: release-files / Program is signed / entitlements of the program
    @Test(arguments: [
        "", "<key>com.apple.security.automation.apple-events</key><false/>",
        "<key>com.apple.security.automation.apple-events</key><true/><key>com.apple.security.get-task-allow</key><true/>",
    ])
    func `A program with other entitlements is refused`(entitlements: String) throws {
        let result = try runWithProgram("notarize", entitlements: entitlements)
        #expect(result.status == 1)
        #expect(result.error.contains("does not have the entitlement com.apple.security.automation.apple-events and no other one"))
    }

    // spectra-scenario: release-files / Something is missing / make release-signed without a build
    @Test func `make release-signed without its variables does not build first`() throws {
        let tools = try TemporaryDirectory()
        let swift = tools.url.appendingPathComponent("swift")
        try Data("#!/bin/bash\ntouch swift-was-called\n".utf8).write(to: swift)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: swift.path)
        var called = true
        let result = try run("release-signed", with: "/usr/bin/make", environment: ["PATH": "\(tools.url.path):/usr/bin:/bin:/usr/sbin:/sbin"], after: {
            called = FileManager.default.fileExists(atPath: $0.appendingPathComponent("swift-was-called").path)
        })
        #expect(result.status != 0)
        #expect(result.error.contains("Error: DEVELOPER_ID is not set."))
        #expect(!called)
    }

    // spectra-scenario: release-files / Program is not notarized / answer of Apple
    @Test func `Only the answer Accepted counts, and only when the program is notarized`() throws {
        #expect(try runWithProgram("notarize").status == 0)
        let invalid = try runWithProgram("notarize", status: "Invalid")
        #expect(invalid.status == 1)
        #expect(invalid.error.contains("Apple did not accept the file"))
        #expect(try runWithProgram("notarize", codesign: 3).status == 1)
        #expect(try runWithProgram("notarize", spctl: "Unnotarized Developer ID").status == 1)
    }

    // spectra-scenario: release-files / Program is not notarized / nothing is packed
    @Test(arguments: [(3, "Notarized Developer ID"), (0, "Unnotarized Developer ID")])
    func `A program that is not notarized is not packed`(codesign: Int, spctl: String) throws {
        let result = try runWithProgram("pack", codesign: codesign, spctl: spctl)
        #expect(result.status == 1)
        #expect(result.error.contains("notarized"))
        #expect(result.files == ["CheAppleNotesMCP": "old"])
    }

    // spectra-scenario: release-files / Program is not notarized / program that is notarized
    @Test func `A notarized program is packed and the hash has no name`() throws {
        let result = try runWithProgram("pack")
        #expect(result.status == 0, "\(result.error)")
        #expect(result.files["CheAppleNotesMCP.sha256"] == "cba06b5736faf67e54b07b561eae94395e774c517a7d910a54369e1263ccfbd4\n")
        #expect(result.files["che-apple-notes-mcp.mcpb"]?.hasPrefix("PK") == true)
    }

    // spectra-scenario: release-files / Something is missing / variable that is not set
    @Test(arguments: [("sign", "DEVELOPER_ID"), ("all", "DEVELOPER_ID"), ("notarize", "NOTARY_PROFILE")], [nil, ""])
    func `A step without its variable names it and makes nothing`(step: (name: String, variable: String), value: String?) throws {
        let result = try run(step.name, environment: value.map { [step.variable: $0] } ?? [:])
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("Error: \(step.variable) is not set."))
        #expect(!result.dist)
    }

    // spectra-scenario: release-files / Something is missing / identity that the keychain does not have
    @Test func `An identity that is not in the keychain is refused and not repeated`() throws {
        let result = try run("sign", environment: ["DEVELOPER_ID": "no such identity"])
        #expect(result.status == 1)
        #expect(result.error == "Error: the identity in DEVELOPER_ID is not in the keychain\n")
    }

    // spectra-scenario: release-files / Something is missing / step before the build
    @Test(arguments: ["notarize", "pack"])
    func `A step before the build says so`(step: String) throws {
        let result = try run(step, environment: ["NOTARY_PROFILE": "none"])
        #expect(result.status == 1)
        #expect(result.error == "Error: there is no dist/CheAppleNotesMCP; run the step build first\n")
    }

    // spectra-scenario: release-files / Program is built / versions that differ
    @Test(arguments: versionFiles)
    func `A build of files with different versions is refused`(path: String) throws {
        let result = try run("build") { root in
            let url = root.appendingPathComponent(path)
            let text = try String(contentsOf: url, encoding: .utf8)
            let version = try #require(text.firstMatch(of: /\d+\.\d+\.\d+/))
            try text.replacingCharacters(in: version.range, with: "99.0.0").write(to: url, atomically: true, encoding: .utf8)
        }
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("Error: the versions differ: "))
        #expect(result.error.contains("'99.0.0'"))
        #expect(!result.dist)
    }
}
