import Foundation

/// A batch tool stopped at an item that failed. The items before it were done,
/// so the text says which; a caller that repeats the whole call needs to know.
struct BatchStopped: LocalizedError {
    let tool: String
    /// The id of a note, or the entry of `notes`.
    let item: String
    let cause: Error
    /// Notes was asked to do the item, and the error does not say that it did not.
    let mayHaveBeenDone: Bool
    /// What was done, as a JSON object.
    let details: String

    var errorDescription: String? {
        let doubt = mayHaveBeenDone ? " This item may have been done all the same." : ""
        return "\(tool) stopped at \(item). \(cause.localizedDescription)\(doubt)\n\(details)"
    }
}
