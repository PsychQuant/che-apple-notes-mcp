import Foundation

/// In-memory record of write operations to enable undo/redo.
///
/// Each `Operation` stores enough info to invert itself:
/// - `create` → invert = delete by id
/// - `update` → invert = write back the old title, and the old body if it changed
/// - `delete` → invert = move back out of Recently Deleted, or make a note from
///   the captured body when the note is gone
/// - `move`   → invert = move back to the source folder, by folder id
/// - `notCaptured` → cannot be inverted; it keeps its place in the history so
///   that undo says so instead of reverting an older operation
///
/// The stack is process-local (no persistence). Restarting the server resets
/// undo history.
final class UndoStack {

    enum Operation {
        case create(id: String)
        case update(id: String, oldTitle: String, oldBodyHTML: String?, newTitle: String?, newBodyHTML: String?, attachments: Int = 0)
        /// `bodyHTML` is nil when Notes does not give it, as for a locked note.
        case delete(id: String, title: String, bodyHTML: String?, folderID: String, attachments: Int = 0)
        case move(id: String, fromFolderID: String, toFolder: String, toAccount: String?)
        case notCaptured(description: String, reason: String)

        var humanDescription: String {
            switch self {
            case .create(let id): return "created note \(id)"
            case .update(let id, _, _, _, _, _): return "updated note \(id)"
            case .delete(let id, _, _, _, _): return "deleted note \(id)"
            case .move(let id, _, let to, _): return "moved note \(id) to \(to)"
            case .notCaptured(let description, let reason): return "\(description) (undo not available: \(reason))"
            }
        }
    }

    private var undoStack: [Operation] = []
    private var redoStack: [Operation] = []
    private let maxDepth: Int

    init(maxDepth: Int = 50) {
        self.maxDepth = maxDepth
    }

    func record(_ op: Operation) {
        undoStack.append(op)
        if undoStack.count > maxDepth {
            undoStack.removeFirst(undoStack.count - maxDepth)
        }
        redoStack.removeAll()
    }

    /// The operation that the next undo reverts. It stays on the stack until
    /// `completeUndo()` or `discardUndo()`, so an undo that fails is not lost.
    func nextUndo() -> Operation? { undoStack.last }

    /// The undo worked: offer the operation to redo.
    func completeUndo() {
        guard let op = undoStack.popLast() else { return }
        redoStack.append(op)
    }

    /// The undo can never work: drop the operation, so that older ones can be
    /// reached.
    func discardUndo() {
        _ = undoStack.popLast()
    }

    /// The operation to do again. It is offered to undo, except a create: redo
    /// refuses that, so there is nothing new to revert.
    func popForRedo() -> Operation? {
        guard let op = redoStack.popLast() else { return nil }
        if case .create = op { return op }
        undoStack.append(op)
        return op
    }

    func history() -> [String] {
        undoStack.enumerated().map { "\($0): \($1.humanDescription)" }
    }

    func undoDepth() -> Int { undoStack.count }
    func redoDepth() -> Int { redoStack.count }
}
