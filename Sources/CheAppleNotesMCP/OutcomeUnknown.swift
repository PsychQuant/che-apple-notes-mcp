import Foundation

/// Notes was asked for a change and did not confirm it: it answered with an error,
/// too late, or without the id of a new note. It can do that after it made the
/// change, in full or in part.
struct OutcomeUnknown: LocalizedError {
    let cause: Error
    /// The title and body from before the change as a JSON object, when they could be read.
    let details: String?

    var errorDescription: String? {
        let text = "\(cause.localizedDescription) The change may have been made all the same, in full or in part. Look in Notes before you call again; undo does not revert it."
        return details.map { "\(text)\n\($0)" } ?? text
    }
}
