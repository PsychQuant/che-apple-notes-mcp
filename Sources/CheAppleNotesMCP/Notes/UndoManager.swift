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
/// - `outcomeUnknown` → Notes answered the write with an error, so it may or may
///   not have been done; undo says so, and an older operation waits behind it
///
/// The stack is process-local (no persistence). Restarting the server resets
/// undo history.
final class UndoStack {

    /// What a step did, in words. The id is apart from the rest: the note can get
    /// another one, and a folder in the same sentence can have any name.
    struct Description {
        let before: String
        private(set) var noteID: String?
        var after = ""

        var text: String { before + (noteID ?? "") + after }

        func about(_ replaced: (String) -> String) -> Self {
            var new = self
            new.noteID = noteID.map(replaced)
            return new
        }
    }

    enum Operation {
        case create(id: String)
        case update(id: String, oldTitle: String, oldBodyHTML: String?, newTitle: String?, newBodyHTML: String?)
        /// `bodyHTML` is nil when Notes does not give it, as for a locked note.
        case delete(id: String, title: String, bodyHTML: String?, folderID: String)
        case move(id: String, fromFolderID: String, toFolder: String, toAccount: String?)
        /// `old` is what the note contained, when undo may no longer write it.
        case notCaptured(description: Description, reason: String, old: NoteContent? = nil)
        /// `old` is what the note contained just before, when the write can lose it.
        case outcomeUnknown(description: Description, old: NoteContent?)

        /// The note that the operation is about; nil when it holds no more than a description.
        var noteID: String? {
            switch self {
            case .create(let id), .update(let id, _, _, _, _), .delete(let id, _, _, _), .move(let id, _, _, _): return id
            case .notCaptured, .outcomeUnknown: return nil
            }
        }

        var description: Description {
            switch self {
            case .create(let id): return .init(before: "created note ", noteID: id)
            case .update(let id, _, _, _, _): return .updated(id)
            case .delete(let id, _, _, _): return .deleted(id)
            case .move(let id, _, let to, _): return .moved(id, to: to)
            case .notCaptured(let description, _, _), .outcomeUnknown(let description, _): return description
            }
        }

        var humanDescription: String {
            switch self {
            case .notCaptured(let description, let reason, _): return "\(description.text) (undo not available: \(reason))"
            case .outcomeUnknown(let description, _): return "\(description.text) (outcome not known: Notes answered with an error)"
            default: return description.text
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

    /// `undo` made the note again, and Notes gave it another id. Every step that
    /// names the old note is about the new one now.
    func replaceNote(_ id: String, with newID: String) {
        undoStack = undoStack.map { $0.replacingNote(id, with: newID) }
        redoStack = redoStack.map { $0.replacingNote(id, with: newID) }
    }

    /// `undo` may have made the note again, under an id that is not known. An older
    /// delete of the note would make it once more, so it gives only its content.
    func noteMayBeThereAgain(_ id: String) {
        undoStack = undoStack.map { op in
            guard case .delete(let deleted, let title, let bodyHTML, _) = op, deleted.lowercased() == id.lowercased() else { return op }
            return .notCaptured(
                description: op.description,
                reason: "an undo of a later delete may have made the note again, in the folder from which that later delete took it; look there before you make it yourself",
                old: .init(title: title, bodyHTML: bodyHTML)
            )
        }
    }

    /// The undo can never work: drop the operation, so that older ones can be
    /// reached.
    func discardUndo() {
        _ = undoStack.popLast()
    }

    /// The operation to do again. Undo gets it with `completeRedo(_:)`.
    func popForRedo() -> Operation? { redoStack.popLast() }

    /// The redo worked: offer the operation to undo.
    func completeRedo(_ op: Operation) { undoStack.append(op) }

    /// The redo did not happen: the later steps build on it.
    func abandonRedo() { redoStack.removeAll() }

    func history() -> [String] {
        undoStack.enumerated().map { "\($0): \($1.humanDescription)" }
    }

    func undoDepth() -> Int { undoStack.count }
    func redoDepth() -> Int { redoStack.count }
}

extension UndoStack.Description {
    /// Notes gives the id of a new note only with an answer that is not an error.
    static let unnamedCreate = Self(before: "created a note")
    static func updated(_ id: String) -> Self { .init(before: "updated note ", noteID: id) }
    static func deleted(_ id: String) -> Self { .init(before: "deleted note ", noteID: id) }
    static func moved(_ id: String, to folder: String) -> Self { .init(before: "moved note ", noteID: id, after: " to \(folder)") }
}

private extension UndoStack.Operation {
    func replacingNote(_ old: String, with new: String) -> Self {
        // Notes takes an id in any letter case, so a caller can name a note in two ways.
        func replaced(_ id: String) -> String { id.lowercased() == old.lowercased() ? new : id }
        switch self {
        case .create(let id):
            return .create(id: replaced(id))
        case .update(let id, let oldTitle, let oldBodyHTML, let newTitle, let newBodyHTML):
            return .update(
                id: replaced(id), oldTitle: oldTitle, oldBodyHTML: oldBodyHTML, newTitle: newTitle, newBodyHTML: newBodyHTML
            )
        case .delete(let id, let title, let bodyHTML, let folderID):
            return .delete(id: replaced(id), title: title, bodyHTML: bodyHTML, folderID: folderID)
        case .move(let id, let fromFolderID, let toFolder, let toAccount):
            return .move(id: replaced(id), fromFolderID: fromFolderID, toFolder: toFolder, toAccount: toAccount)
        case .notCaptured(let description, let reason, let old):
            return .notCaptured(description: description.about(replaced), reason: reason, old: old)
        case .outcomeUnknown(let description, let old):
            return .outcomeUnknown(description: description.about(replaced), old: old)
        }
    }
}
