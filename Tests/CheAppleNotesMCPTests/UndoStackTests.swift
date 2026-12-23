import Testing
@testable import CheAppleNotesMCP

@Suite struct UndoStackTests {

    @Test func recordPushesOntoUndoStack() {
        let stack = UndoStack()
        stack.record(.create(id: "abc"))
        #expect(stack.undoDepth() == 1)
        #expect(stack.redoDepth() == 0)
    }

    @Test func nextUndoLeavesTheStacksAlone() {
        let stack = UndoStack()
        stack.record(.create(id: "abc"))

        #expect(stack.nextUndo() != nil)
        #expect(stack.undoDepth() == 1)
        #expect(stack.redoDepth() == 0)
    }

    @Test func discardUndoDoesNotOfferRedo() {
        let stack = UndoStack()
        stack.record(.create(id: "abc"))

        stack.discardUndo()

        #expect(stack.undoDepth() == 0)
        #expect(stack.redoDepth() == 0)
    }

    @Test func completeUndoMovesEntryToRedoStack() {
        let stack = UndoStack()
        stack.record(.create(id: "abc"))

        stack.completeUndo()

        #expect(stack.undoDepth() == 0)
        #expect(stack.redoDepth() == 1)
    }

    @Test func popForRedoDoesNotOfferUndoYet() {
        let stack = UndoStack()
        stack.record(.create(id: "abc"))
        stack.completeUndo()

        #expect(stack.popForRedo() != nil)
        #expect(stack.undoDepth() == 0)
        #expect(stack.redoDepth() == 0)
    }

    @Test func completeRedoOffersUndo() {
        let stack = UndoStack()
        stack.record(.move(id: "abc", fromFolderID: "f", toFolder: "to", toAccount: nil))
        stack.completeUndo()

        if let op = stack.popForRedo() { stack.completeRedo(op) }

        #expect(stack.undoDepth() == 1)
        #expect(stack.redoDepth() == 0)
    }

    @Test func nextUndoOnEmptyReturnsNil() {
        let stack = UndoStack()
        #expect(stack.nextUndo() == nil)
    }

    @Test func popForRedoOnEmptyReturnsNil() {
        let stack = UndoStack()
        #expect(stack.popForRedo() == nil)
    }

    @Test func newRecordClearsRedoStack() {
        let stack = UndoStack()
        stack.record(.create(id: "a"))
        stack.completeUndo()
        #expect(stack.redoDepth() == 1)

        stack.record(.create(id: "b"))

        #expect(stack.redoDepth() == 0)
        #expect(stack.undoDepth() == 1)
    }

    @Test func overflowDropsOldestEntries() {
        let stack = UndoStack(maxDepth: 3)
        stack.record(.create(id: "a"))
        stack.record(.create(id: "b"))
        stack.record(.create(id: "c"))
        stack.record(.create(id: "d"))

        #expect(stack.undoDepth() == 3)

        let history = stack.history()
        #expect(history.count == 3)
        #expect(!history.contains(where: { $0.contains("created note a") }))
        #expect(history.contains(where: { $0.contains("created note d") }))
    }

    @Test func historyRendersEachOperationOnce() {
        let stack = UndoStack()
        stack.record(.create(id: "x"))
        stack.record(.delete(id: "y", title: "t", bodyHTML: "b", folderID: "f"))
        stack.record(.move(id: "z", fromFolderID: "src", toFolder: "dst", toAccount: nil))

        let history = stack.history()

        #expect(history.count == 3)
        #expect(history[0].contains("created note x"))
        #expect(history[1].contains("deleted note y"))
        #expect(history[2].contains("moved note z to dst"))
    }

    // spectra-scenario: note-undo / Note is made again under a new id / id in another letter case
    @Test func `A new id replaces the old one in any letter case`() {
        let stack = UndoStack()
        stack.record(.create(id: "x-coredata://store-1/icnote/p3"))
        stack.record(.notCaptured(description: .updated("x-coredata://STORE-1/ICNote/p30"), reason: "r"))

        stack.replaceNote("x-coredata://STORE-1/ICNote/p3", with: "new")

        #expect(stack.history() == [
            "0: created note new",
            "1: updated note x-coredata://STORE-1/ICNote/p30 (undo not available: r)",
        ])
    }

    // spectra-scenario: note-undo / Note is made again under a new id / id in the name of a folder
    @Test func `A new id does not change the name of a folder`() {
        let stack = UndoStack()
        stack.record(.move(id: "p3", fromFolderID: "f", toFolder: "about p3 only", toAccount: nil))
        stack.record(.notCaptured(description: .moved("P3", to: "about p3 only"), reason: "r"))
        stack.record(.outcomeUnknown(description: .moved("p3", to: "p3"), old: nil))

        stack.replaceNote("p3", with: "new")

        #expect(stack.history() == [
            "0: moved note new to about p3 only",
            "1: moved note new to about p3 only (undo not available: r)",
            "2: moved note new to p3 (outcome not known: Notes answered with an error)",
        ])
    }

    // spectra-scenario: note-undo / Undo meets an error / older delete in another letter case
    @Test func `A note that may be there again is found in any letter case`() {
        let stack = UndoStack()
        for id in ["x-coredata://store-1/icnote/p3", "x-coredata://STORE-1/ICNote/p30"] {
            stack.record(.delete(id: id, title: "t", bodyHTML: "b", folderID: "f"))
        }

        stack.noteMayBeThereAgain("x-coredata://STORE-1/ICNote/p3")

        let history = stack.history()
        #expect(history[0].hasPrefix("0: deleted note x-coredata://store-1/icnote/p3 (undo not available: "))
        #expect(history[1] == "1: deleted note x-coredata://STORE-1/ICNote/p30")
    }
}
