import Foundation
import Testing

/// `scripts/release.sh`, as far as it goes without a signing identity, a build or a network.
@Suite struct ReleaseScriptTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let versionFiles = ["Sources/CheAppleNotesMCP/Version.swift", "Sources/CheAppleNotesMCP/Info.plist", "mcpb/manifest.json"]

    /// Runs the script in a folder that has the script and the files with the version only.
    private func run(
        _ step: String, environment: [String: String] = [:], change: (URL) throws -> Void = { _ in }
    ) throws -> (status: Int32, error: String, dist: Bool) {
        let directory = try TemporaryDirectory()
        for path in ["scripts/release.sh"] + Self.versionFiles {
            let copy = directory.url.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: Self.root.appendingPathComponent(path), to: copy)
        }
        try change(directory.url)

        let process = Process()
        let error = Pipe()
        process.executableURL = directory.url.appendingPathComponent("scripts/release.sh")
        process.arguments = [step]
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"].merging(environment) { $1 }
        process.standardOutput = FileHandle.nullDevice
        process.standardError = error
        try process.run()
        let text = String(decoding: error.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        let dist = FileManager.default.fileExists(atPath: directory.url.appendingPathComponent("dist").path)
        return (process.terminationStatus, text, dist)
    }

    // spectra-scenario: release-files / Program is signed / entitlements file
    @Test func `The program asks for Apple events and for nothing else`() throws {
        let url = Self.root.appendingPathComponent("Sources/CheAppleNotesMCP/Entitlements.plist")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        #expect(plist as? [String: Bool] == ["com.apple.security.automation.apple-events": true])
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
