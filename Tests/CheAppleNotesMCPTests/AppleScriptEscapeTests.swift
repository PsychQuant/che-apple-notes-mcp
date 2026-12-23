import Testing
@testable import CheAppleNotesMCP

@Suite struct AppleScriptEscapeTests {

    @Test func simpleStringGetsQuoted() {
        #expect(AppleScriptEscape.quote("hello") == "\"hello\"")
    }

    @Test func quoteCharacterIsBackslashEscaped() {
        #expect(AppleScriptEscape.quote("say \"hi\"") == "\"say \\\"hi\\\"\"")
    }

    /// One term per line would make AppleScript run out of stack on a long text.
    @Test func newlineStaysInsideTheLiteral() {
        #expect(AppleScriptEscape.quote("line1\nline2") == "\"line1\\rline2\"")
    }

    @Test func emptyStringRoundTrips() {
        #expect(AppleScriptEscape.quote("") == "\"\"")
    }

    @Test func backslashIsDoubledFirst() {
        // "\\" becomes "\\\\" in the quoted form, and " still gets escaped to \"
        #expect(AppleScriptEscape.quote("a\\b") == "\"a\\\\b\"")
    }

    @Test func onlyQuoteCharacter() {
        #expect(AppleScriptEscape.quote("\"") == "\"\\\"\"")
    }

    @Test func aBackslashBeforeALetterIsNotReadAsANewline() {
        #expect(AppleScriptEscape.quote("a\\rb\nc") == "\"a\\\\rb\\rc\"")
    }

    /// For Swift the quote and the mark are one character, not equal to a quote.
    @Test func aQuoteBeforeACombiningMarkIsEscaped() {
        #expect(Array(AppleScriptEscape.quote("\"\u{301}").unicodeScalars) == ["\"", "\\", "\"", "\u{301}", "\""])
    }

    @Test func nullByteIsStripped() {
        #expect(AppleScriptEscape.quote("a\u{0000}b") == "\"ab\"")
    }
}
