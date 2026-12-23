import Foundation

/// Escape arbitrary strings for safe inclusion inside AppleScript source as
/// double-quoted literals.
enum AppleScriptEscape {

    /// One literal, whatever the length: a term for each line, joined with
    /// `& return &`, makes AppleScript run out of stack at about 4,500 lines.
    /// A line break becomes `\r`, the value of `return`.
    ///
    /// The text is read scalar by scalar, as AppleScript reads it. For Swift a
    /// quote and a combining mark after it are one character, which is not equal
    /// to a quote; it would stay unescaped and end the literal.
    static func quote(_ s: String) -> String {
        var literal = String.UnicodeScalarView("\"".unicodeScalars)
        for scalar in s.unicodeScalars {
            switch scalar {
            // One scalar at a time: `append(contentsOf:)` copies the whole text.
            case "\n":
                literal.append("\\")
                literal.append("r")
            case "\\", "\"":
                literal.append("\\")
                literal.append(scalar)
            case "\0": continue  // would end the source
            default: literal.append(scalar)
            }
        }
        literal.append("\"")
        return String(literal)
    }
}
