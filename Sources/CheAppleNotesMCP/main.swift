import Foundation
import CheMCPKit

let mode = LaunchMode(Array(CommandLine.arguments.dropFirst()))

if mode == .version {
    print(AppVersion.versionString)
    exit(0)
}

if mode == .help {
    print(AppVersion.helpMessage)
    exit(0)
}

if mode == .setup {
    if ProcessInfo.processInfo.environment["TERM"] == nil || getppid() == 1 {
        print("WARNING: --setup appears to be running in a non-interactive session.")
        print("Permission dialogs cannot appear here. Run this command from Terminal.app instead.\n")
    }

    print("CheAppleNotesMCP Setup — probing permissions...\n")

    // 1. Probe SQLite (Full Disk Access)
    let storeAccess = Capabilities.probeSQLiteAccess()
    switch storeAccess {
    case .granted:
        print("SQLite read access: ✓ granted (fast path enabled)")
    case .failed(let reason):
        print("SQLite read access: ✗ failed, and not for a missing permission: \(reason)")
        print("  The read tools answer with this error until the store can be read. They try again at each call.\n")
    case .denied:
        print("SQLite read access: ✗ denied (will use AppleScript fallback — slower)")
        print("  To enable the fast read path, grant Full Disk Access:")
        print("    1. Open System Settings → Privacy & Security → Full Disk Access")
        print("    2. Click + and add: ~/bin/CheAppleNotesMCP")
        print("    3. Restart any process that uses this binary\n")
    }

    // 2. Probe + request Automation (Notes.app)
    print("Requesting Automation permission for Notes.app...")
    let asOK = Capabilities.probeAppleScriptAccess()
    if asOK {
        print("Automation (Notes.app): ✓ granted\n")
    } else {
        print("Automation (Notes.app): ✗ denied or cancelled")
        print("  System Settings → Privacy & Security → Automation → CheAppleNotesMCP → Notes.app\n")
    }

    if storeAccess == .granted && asOK {
        print("All set. You can now use che-apple-notes-mcp.")
    } else {
        print("Some checks did not pass. The server will still run but with reduced capability.")
    }
    exit(0)
}

if mode == .cli {
    let server = try await CheAppleNotesMCPServer(keepsUndoHistory: false)
    await CLIRunner.run(server: server, args: CommandLine.arguments)
    exit(0)
}

let server = try await CheAppleNotesMCPServer()
await server.run()
