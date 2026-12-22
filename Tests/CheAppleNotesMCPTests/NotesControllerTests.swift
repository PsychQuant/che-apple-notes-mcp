import Foundation
import Testing
@testable import CheAppleNotesMCP

private func onMain() -> Bool { Thread.isMainThread }

/// These tests run AppleScript that does not talk to any application.
@Suite("NotesControllerTests")
struct NotesControllerTests {

    /// The server handles a tool call on a thread of the Swift concurrency
    /// pool. The reply to an Apple event sent from there comes many seconds late.
    // spectra-scenario: note-undo / Call arrives on another thread / script from another thread
    @Test func scriptsRunOnTheMainThreadWhenCalledFromAnotherThread() async throws {
        let (caller, script) = await Task.detached {
            (onMain(), NotesController.onMainThread { onMain() })
        }.value
        #expect(!caller)
        #expect(script)
    }

    @Test @MainActor func scriptsRunDirectlyWhenCalledFromTheMainThread() throws {
        #expect(try NotesController().runReturningString("return \"ok\"") == "ok")
    }

    @Test func errorsKeepTheirNumberAcrossThreads() async throws {
        let error = await Task.detached {
            #expect(throws: NotesController.ControllerError.self) {
                try NotesController().run("error \"gone\" number -1728")
            }
        }.value
        #expect(error?.isNoSuchObject == true)
    }
}
