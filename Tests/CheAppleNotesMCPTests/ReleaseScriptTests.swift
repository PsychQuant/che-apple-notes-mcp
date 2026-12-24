import Foundation
import Testing

/// `scripts/release.sh`, as far as it goes without a signing identity, a compiler or a network.
@Suite struct ReleaseScriptTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let otherFiles = ["Sources/CheAppleNotesMCP/Entitlements.plist", "mcpb/PRIVACY.md", "Makefile"]
    private static let versionFiles = ["Sources/CheAppleNotesMCP/Version.swift", "Sources/CheAppleNotesMCP/Info.plist", "mcpb/manifest.json"]

    private static let path = "/usr/bin:/bin:/usr/sbin:/sbin"

    /// A folder with one bash script for each name, to stand in front of the real tools.
    private func makeTools(_ tools: [String: String]) throws -> TemporaryDirectory {
        let directory = try TemporaryDirectory()
        for (name, text) in tools {
            let url = directory.url.appendingPathComponent(name)
            try Data("#!/bin/bash\n\(text)\n".utf8).write(to: url)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        return directory
    }

    /// Stand-ins for the tools that look at the program or send it to Apple.
    private static let tools = [
        "lipo": "if [ $1 = -create ]; then cp \"$2\" \"$5\"; else echo x86_64 arm64; fi",
        "strip": "", "strings": "",
        // Builds a program when it may use the resolved versions only and they fit.
        "swift": """
            [ "$*" = "build -c release --force-resolved-versions --arch $6 --scratch-path $8" ] || exit 1
            [ -z "$SWIFT_ERROR" ] || { echo "$SWIFT_ERROR"; [ "$SWIFT_ERROR" = "linked, then failed" ] || exit 1; }
            mkdir -p "$8/out" && echo new > "$8/out/CheAppleNotesMCP" && chmod +x "$8/out/CheAppleNotesMCP"
            [ -z "$SWIFT_ERROR" ]
            """,
        // One search path of macOS, one inside the program, and one of the toolchain until it is removed.
        "otool": """
            case "$OTOOL" in
                fails) exit 1 ;;
                "no program") echo "$2: is not an object file"; exit 0 ;;
            esac
            printf 'Load command 1\n          cmd LC_RPATH\n         path /usr/lib/swift (offset 12)\n'
            printf 'Load command 2\n          cmd LC_RPATH\n         path @loader_path (offset 12)\n'
            [ -f "$2.removed" ] || printf 'Load command 3\n          cmd LC_RPATH\n         path /a toolchain/lib (offset 12)\n'
            """,
        "install_name_tool": "[ \"$*\" = \"-delete_rpath /a toolchain/lib $3\" ] || exit 1; [ \"$OTOOL\" = stays ] || touch \"$3.removed\"",
        "arch": #"echo "CheAppleNotesMCP $(sed -n 's/.*current = "\(.*\)".*/\1/p' Sources/CheAppleNotesMCP/Version.swift)""#,
        "codesign": """
            case "$*" in
                *--check-notarization*) [ "$(date +%s)" -ge "$KNOWN_AFTER" ] || exit "$REFUSED_BY_CODESIGN" ;;
                *--entitlements*) cat Sources/CheAppleNotesMCP/Entitlements.plist ;;
                *-dvv*) printf '%s\\n' "$SIGNATURE" >&2 ;;
            esac
            """,
        "spctl": #"[ "$(date +%s)" -lt "$KNOWN_AFTER" ] || SOURCE="Notarized Developer ID"; echo "source=$SOURCE" >&2"#,
        // A clock that starts at 0 and goes on only when the script sleeps, so that no test waits.
        "date": #"[ "$*" = +%s ] || exit 1; cat "$(dirname "$0")/clock" 2>/dev/null || echo 0"#,
        "sleep": #"now=$(date +%s); echo $((now + $1)) > "$(dirname "$0")/clock""#,
        "xcrun": #"echo "  status: $STATUS"; [ "$STATUS" = Accepted ]"#,
        "git": """
            case "$1" in
                clone) mkdir "${@: -1}" ;;
                -C) echo "$HEAD" ;;
                status) printf "$CHANGES" ;;
                rev-parse) echo "$HEAD" ;;
            esac
            """,
        "security": "echo '  1) 0123456789 \"Developer ID Application: Somebody\"'",
        "npm": """
            [[ "$*" =~ --before=20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9:]{8}[+][0-9]{2}:[0-9]{2}\\ .*\\ @anthropic-ai/mcpb@[0-9]+\\.[0-9]+\\.[0-9]+$ ]] || exit 1
            mkdir -p "$3/node_modules/.bin"
            printf '#!/bin/bash\\n[ "$1" = validate ] && [ -f "$2" ]\\n' > "$3/node_modules/.bin/mcpb"
            chmod +x "$3/node_modules/.bin/mcpb"
            """,
    ]

    private static let signature = "Identifier=com.checheng.CheAppleNotesMCP\nflags=0x10000(runtime)\nAuthority=Developer ID Application: Somebody"
    private static let oldFiles = ["CheAppleNotesMCP": "old", "CheAppleNotesMCP.sha256": "old", "che-apple-notes-mcp.mcpb": "old"]

    /// Runs a step with a program in `dist` and the stand-ins, and gives the files that are there after it, and how many seconds it slept.
    /// `codesign` and `spctl` are the answers about the notarization until the clock is at `knownAfter`; from then on both say yes.
    private func runWithProgram(
        _ step: String, status: String = "Accepted", codesign: Int = 0, spctl: String = "Notarized Developer ID", entitlements: String? = nil,
        knownAfter: Int = .max, changes: String = "", head: String = "built", signature: String = signature, otool: String = "", swift: String = ""
    ) throws -> (status: Int32, error: String, files: [String: String], package: [String], waited: Int) {
        let tools = try makeTools(Self.tools)
        var files: [String: String] = [:]
        var package: [String] = []
        let result = try run([step], environment: [
            "PATH": "\(tools.url.path):\(Self.path)", "NOTARY_PROFILE": "none", "DEVELOPER_ID": "Somebody",
            "CHANGES": changes, "HEAD": head, "STATUS": status, "REFUSED_BY_CODESIGN": "\(codesign)", "SOURCE": spctl,
            "KNOWN_AFTER": "\(knownAfter)", "SIGNATURE": signature, "OTOOL": otool, "SWIFT_ERROR": swift,
        ]) { root in
            if let entitlements {
                try Data("<plist version=\"1.0\"><dict>\(entitlements)</dict></plist>".utf8)
                    .write(to: root.appendingPathComponent("Sources/CheAppleNotesMCP/Entitlements.plist"))
            }
            let dist = root.appendingPathComponent("dist")
            try FileManager.default.createDirectory(at: dist, withIntermediateDirectories: true)
            for (name, text) in Self.oldFiles {
                try Data(text.utf8).write(to: dist.appendingPathComponent(name))
            }
            try Data("built\n".utf8).write(to: dist.appendingPathComponent(".commit"))
        } after: { root in
            let dist = root.appendingPathComponent("dist")
            for name in try FileManager.default.contentsOfDirectory(atPath: dist.path) where name != ".commit" {
                files[name] = String(decoding: try Data(contentsOf: dist.appendingPathComponent(name)), as: UTF8.self)
            }
            package = try namesInPackage(dist.appendingPathComponent("che-apple-notes-mcp.mcpb"))
        }
        let clock = try? String(contentsOf: tools.url.appendingPathComponent("clock"), encoding: .utf8)
        let waited = try clock.map { try #require(Int($0.trimmingCharacters(in: .whitespacesAndNewlines))) } ?? 0
        return (result.status, result.error, files, package, waited)
    }

    private func namesInPackage(_ url: URL) throws -> [String] {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-Z1", url.path]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let text = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return process.terminationStatus == 0 ? text.split(separator: "\n").map(String.init).sorted() : []
    }

    /// Runs the script, or another command, in a folder that has the script and the files that it reads.
    private func run(
        _ arguments: [String], with command: String = "scripts/release.sh", environment: [String: String] = [:], change: (URL) throws -> Void = { _ in },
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
        process.arguments = arguments
        process.environment = ["PATH": Self.path].merging(environment) { $1 }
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

    // spectra-scenario: release-files / Program is signed / other signature
    @Test(arguments: [
        (signature.replacingOccurrences(of: "com.checheng.CheAppleNotesMCP", with: "CheAppleNotesMCP-arm64"), "is not signed as com.checheng.CheAppleNotesMCP"),
        (signature.replacingOccurrences(of: "0x10000(runtime)", with: "0x0(none)"), "does not have the hardened runtime"),
        (signature.replacingOccurrences(of: "Developer ID Application", with: "Apple Development"), "is not signed with a Developer ID"),
    ], ["sign", "notarize", "pack"])
    func `A program with another signature is refused`(signature: (text: String, reason: String), step: String) throws {
        let result = try runWithProgram(step, signature: signature.text)
        #expect(result.status == 1)
        #expect(result.error.contains("Error: dist/CheAppleNotesMCP \(signature.reason)"))
    }

    // spectra-scenario: release-files / Something is missing / make release-signed without a build
    @Test func `make release-signed without its variables does not build first`() throws {
        let result = try runMake(["release-signed"])
        #expect(result.error.contains("Error: DEVELOPER_ID is not set."))
        #expect(result.builds == 0)
    }

    // spectra-scenario: release-files / Makefile is read / builds that a target starts
    @Test(arguments: [("release-signed", 0), ("clean", 0), ("build", 1), ("release", 1), ("install", 1), ("test", 1), ("test-unit", 1), ("test-e2e", 1)])
    func `Only a target that uses the flags starts a build to find them, and once`(target: String, builds: Int) throws {
        #expect(try runMake(["-n", target]).builds == builds)
    }

    /// Runs `make` with a stand-in for `swift` that counts its calls.
    private func runMake(_ arguments: [String]) throws -> (error: String, builds: Int) {
        let tools = try makeTools(["swift": "echo >>swift-calls"])
        var builds = 0
        let result = try run(arguments, with: "/usr/bin/make", environment: ["PATH": "\(tools.url.path):\(Self.path)"], after: {
            builds = (try? Data(contentsOf: $0.appendingPathComponent("swift-calls")).count) ?? 0
        })
        return (result.error, builds)
    }

    // spectra-scenario: release-files / Program is built / new build
    @Test func `A build replaces the files of an older one`() throws {
        let result = try runWithProgram("build")
        #expect(result.status == 0, "\(result.error)")
        #expect(result.files == ["CheAppleNotesMCP": "new\n"])
    }

    // spectra-scenario: release-files / Program is built / search paths that cannot be read or stay
    @Test(arguments: [
        ("fails", "the search paths of the program could not be read"), ("no program", "the search paths of the program could not be read"),
        ("stays", "the program still looks for libraries in:\n/a toolchain/lib"),
    ])
    func `A build whose search paths are not known to be right is refused`(otool: String, reason: String) throws {
        let result = try runWithProgram("build", otool: otool)
        #expect(result.status == 1)
        #expect(result.files == Self.oldFiles)
        #expect(result.error == "Error: \(reason)\n")
    }

    // spectra-scenario: release-files / Package versions are read / versions that do not fit
    @Test(arguments: [
        ("error: an out-of-date resolved file was detected at x", "Package.resolved is missing or does not fit Package.swift"),
        ("error: a resolved file is required when automatic dependency resolution is disabled", "Package.resolved is missing or does not fit Package.swift"),
        ("error: something else", "the build for arm64 ended in an error"), ("linked, then failed", "the build for arm64 ended in an error"),
    ])
    func `A build that ends in an error says why`(message: String, reason: String) throws {
        let result = try runWithProgram("build", swift: message)
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("\(message)\nError: \(reason)"))
        #expect(result.files == Self.oldFiles)
    }

    // spectra-scenario: release-files / Package versions are read / file in the repository
    @Test func `Git does not ignore the file with the package versions`() throws {
        let ignored = try String(contentsOf: Self.root.appendingPathComponent(".gitignore"), encoding: .utf8)
        #expect(!ignored.contains("Package.resolved"))
        #expect(FileManager.default.fileExists(atPath: Self.root.appendingPathComponent("Package.resolved").path))
    }

    // spectra-scenario: release-files / Files change after the build / setting that hides new files
    @Test func `A setting of git does not hide new files`() throws {
        let setting = ["GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": "status.showUntrackedFiles", "GIT_CONFIG_VALUE_0": "no"]
        let result = try run(["build"], environment: setting) { root in
            let git = try Process.run(URL(fileURLWithPath: "/usr/bin/git"), arguments: ["init", "-q", root.path])
            git.waitUntilExit()
        }
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("Error: there are changes that are not committed, and the release is made from the commit:\n?? "))
        #expect(!result.dist)
    }

    // spectra-scenario: release-files / Program is built / changes that are not committed
    @Test(arguments: [" M Package.swift", "?? Sources/CheAppleNotesMCP/New.swift"])
    func `A build with changes that are not committed is refused`(change: String) throws {
        let tools = try makeTools(["git": "[ \"$*\" = 'status --porcelain --untracked-files=normal' ] && echo '\(change)'"])
        let result = try run(["build"], environment: ["PATH": "\(tools.url.path):\(Self.path)"])
        #expect(result.status == 1)
        #expect(result.error == "Error: there are changes that are not committed, and the release is made from the commit:\n\(change)\n")
        #expect(!result.dist)
    }

    // spectra-scenario: release-files / Files change after the build / changes after the build
    @Test(arguments: ["sign", "notarize", "pack"])
    func `A later step with changes that are not committed is refused`(step: String) throws {
        let result = try runWithProgram(step, changes: " M mcpb/PRIVACY.md")
        #expect(result.status == 1)
        #expect(result.error == "Error: there are changes that are not committed, and the release is made from the commit:\n M mcpb/PRIVACY.md\n")
        #expect(result.files == Self.oldFiles)
    }

    // spectra-scenario: release-files / Files change after the build / another commit
    @Test(arguments: ["sign", "notarize", "pack"])
    func `A later step on another commit is refused`(step: String) throws {
        let result = try runWithProgram(step, head: "other")
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("Error: dist/CheAppleNotesMCP was built from built, and other is checked out;"))
        #expect(result.files == Self.oldFiles)
    }

    // spectra-scenario: release-files / Files change after the build / the same commit
    @Test func `The later steps work on the commit that was built`() throws {
        for step in ["sign", "notarize", "pack"] {
            let result = try runWithProgram(step)
            #expect(result.status == 0, "\(step): \(result.error)")
        }
    }

    // spectra-scenario: release-files / Program is not notarized / answer of Apple
    @Test func `Only the answer Accepted counts, and no other one is waited for`() throws {
        let accepted = try runWithProgram("notarize")
        #expect(accepted.status == 0, "\(accepted.error)")
        #expect(accepted.waited == 0)
        let invalid = try runWithProgram("notarize", status: "Invalid", codesign: 3)
        #expect(invalid.status == 1)
        #expect(invalid.error.contains("Apple did not accept the file"))
        #expect(invalid.error.contains("xcrun notarytool log"))
        #expect(invalid.waited == 0)
    }

    private static let notKnown = [
        (codesign: 3, spctl: "Notarized Developer ID", reason: "Apple has not notarized dist/CheAppleNotesMCP"),
        (codesign: 0, spctl: "Unnotarized Developer ID", reason: "macOS does not accept dist/CheAppleNotesMCP as notarized"),
    ]

    // spectra-scenario: release-files / Program is not notarized / Mac that knows it later
    @Test(arguments: notKnown)
    func `A Mac that knows the answer of Apple some minutes later is asked again`(answer: (codesign: Int, spctl: String, reason: String)) throws {
        let result = try runWithProgram("notarize", codesign: answer.codesign, spctl: answer.spctl, knownAfter: 220)
        #expect(result.status == 0, "\(result.error)")
        #expect(result.waited == 240)
    }

    // spectra-scenario: release-files / Program is not notarized / Mac that does not know it in time
    @Test(arguments: notKnown)
    func `A Mac that does not know the answer of Apple in time is an error that says what to do`(answer: (codesign: Int, spctl: String, reason: String)) throws {
        let result = try runWithProgram("notarize", codesign: answer.codesign, spctl: answer.spctl)
        #expect(result.status == 1)
        #expect(result.waited == 900)
        #expect(result.error.hasPrefix("Error: Apple accepted the file, but this Mac does not find it notarized after 15 minutes:\n\(answer.reason)\n"))
        #expect(result.error.contains("run scripts/release.sh pack later"))
        #expect(result.files == Self.oldFiles)
    }

    // spectra-scenario: release-files / Program is not notarized / nothing is packed
    @Test(arguments: [(3, "Notarized Developer ID"), (0, "Unnotarized Developer ID")])
    func `A program that is not notarized is not packed`(codesign: Int, spctl: String) throws {
        let result = try runWithProgram("pack", codesign: codesign, spctl: spctl)
        #expect(result.status == 1)
        #expect(result.error.contains("notarized"))
        #expect(result.files == ["CheAppleNotesMCP": "old"])
        #expect(result.waited == 0)
    }

    // spectra-scenario: release-files / Program is not notarized / program that is notarized
    @Test func `A notarized program is packed and the hash has no name`() throws {
        let result = try runWithProgram("pack")
        #expect(result.status == 0, "\(result.error)")
        #expect(result.files["CheAppleNotesMCP.sha256"] == "cba06b5736faf67e54b07b561eae94395e774c517a7d910a54369e1263ccfbd4\n")
        #expect(result.package == ["PRIVACY.md", "manifest.json", "server/", "server/CheAppleNotesMCP"])
    }

    // spectra-scenario: release-files / Something is missing / variable that is not set
    @Test(arguments: [("sign", "DEVELOPER_ID"), ("all", "DEVELOPER_ID"), ("notarize", "NOTARY_PROFILE")], [nil, ""])
    func `A step without its variable names it and makes nothing`(step: (name: String, variable: String), value: String?) throws {
        let result = try run([step.name], environment: value.map { [step.variable: $0] } ?? [:])
        #expect(result.status == 1)
        #expect(result.error.hasPrefix("Error: \(step.variable) is not set."))
        #expect(!result.dist)
    }

    // spectra-scenario: release-files / Something is missing / identity that the keychain does not have
    @Test func `An identity that is not in the keychain is refused and not repeated`() throws {
        let tools = try makeTools(["security": "echo '  1) 0123456789 \"Developer ID Application: Somebody\"'"])
        let result = try run(["sign"], environment: ["DEVELOPER_ID": "no such identity", "PATH": "\(tools.url.path):\(Self.path)"])
        #expect(result.status == 1)
        #expect(result.error == "Error: the identity in DEVELOPER_ID is not in the keychain\n")
    }

    // spectra-scenario: release-files / Something is missing / step before the build
    @Test(arguments: ["notarize", "pack"])
    func `A step before the build says so`(step: String) throws {
        let result = try run([step], environment: ["NOTARY_PROFILE": "none"])
        #expect(result.status == 1)
        #expect(result.error == "Error: there is no dist/CheAppleNotesMCP; run the step build first\n")
    }

    // spectra-scenario: release-files / Program is built / versions that differ
    @Test(arguments: versionFiles)
    func `A build of files with different versions is refused`(path: String) throws {
        var version = ""
        let result = try run(["build"]) { root in
            let url = root.appendingPathComponent(path)
            let text = try String(contentsOf: url, encoding: .utf8)
            let match = try #require(text.firstMatch(of: /\d+\.\d+\.\d+/))
            version = String(match.output)
            try text.replacingCharacters(in: match.range, with: "99.0.0").write(to: url, atomically: true, encoding: .utf8)
        }
        #expect(result.status == 1)
        let told = Self.versionFiles.map { "\($0 == path ? "99.0.0" : version)" }
        #expect(result.error == "Error: the versions differ: Version.swift '\(told[0])', Info.plist '\(told[1])', mcpb/manifest.json '\(told[2])'\n")
        #expect(!result.dist)
    }
}
