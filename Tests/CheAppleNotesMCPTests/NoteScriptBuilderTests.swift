import Testing
@testable import CheAppleNotesMCP

@Suite struct NoteScriptBuilderTests {

    // MARK: - Folders

    @Test func listFoldersScriptIteratesAccountsAndFolders() {
        let s = NoteScriptBuilder.listFolders()
        #expect(s.contains("tell application \"Notes\""))
        #expect(s.contains("repeat with a in accounts"))
        #expect(s.contains("repeat with f in folders of a"))
    }

    @Test func listFoldersScriptReportsSharedFlag() {
        let s = NoteScriptBuilder.listFolders()
        #expect(s.contains("shared of f"))
    }

    @Test func createFolderUsesDefaultAccountWhenOmitted() {
        let s = NoteScriptBuilder.createFolder(title: "Inbox", account: nil)
        #expect(s.contains("at default account"))
        #expect(s.contains("\"Inbox\""))
    }

    @Test func createFolderScopesToNamedAccount() {
        let s = NoteScriptBuilder.createFolder(title: "Inbox", account: "iCloud")
        #expect(s.contains("at account \"iCloud\""))
    }

    @Test func renameFolderSetsNameByID() {
        let s = NoteScriptBuilder.renameFolder(id: "x-coredata://abc/ICFolder/p1", newTitle: "New")
        #expect(s.contains("set name of folder id \"x-coredata://abc/ICFolder/p1\""))
        #expect(s.contains("to \"New\""))
    }

    @Test func deleteFolderRefusesWhenNonEmpty() {
        let s = NoteScriptBuilder.deleteFolder(id: "folder-id")
        #expect(s.contains("count of notes of f"))
        #expect(s.contains("Folder is not empty"))
        #expect(s.contains("delete f"))
    }

    // MARK: - Notes CRUD

    @Test func createNoteIntoFolderAndAccount() {
        let s = NoteScriptBuilder.createNote(title: "T", bodyHTML: "<p>B</p>", folderName: "Inbox", account: "iCloud")
        #expect(s.contains("folder \"Inbox\" of account \"iCloud\""))
        #expect(s.contains("{name:\"T\", body:\"<p>B</p>\"}"))
    }

    @Test func createNoteDefaultsWhenNoTargetGiven() {
        let s = NoteScriptBuilder.createNote(title: "T", bodyHTML: "B", folderName: nil, account: nil)
        #expect(s.contains("default folder of default account"))
    }

    @Test func updateNoteEmitsOnlyRequestedFields() {
        let titleOnly = NoteScriptBuilder.updateNote(id: "id", newTitle: "NewT", newBodyHTML: nil)
        #expect(titleOnly.contains("set newTitle to \"NewT\""))
        #expect(!titleOnly.contains("set body of n"))

        let bodyOnly = NoteScriptBuilder.updateNote(id: "id", newTitle: nil, newBodyHTML: "<p>X</p>")
        #expect(bodyOnly.contains("set body of n to \"<p>X</p>\""))
        #expect(bodyOnly.contains("set newTitle to name of n"))
    }

    @Test func deleteNoteTargetsByID() {
        let s = NoteScriptBuilder.deleteNote(id: "abc")
        #expect(s.contains("delete note id \"abc\""))
    }

    @Test func moveNoteIncludesTargetAccount() {
        let s = NoteScriptBuilder.moveNote(id: "abc", toFolderName: "Done", account: "iCloud")
        #expect(s.contains("move note id \"abc\""))
        #expect(s.contains("folder \"Done\" of account \"iCloud\""))
    }

    @Test func moveNoteFallsBackWithoutAccount() {
        let s = NoteScriptBuilder.moveNote(id: "abc", toFolderName: "Done", account: nil)
        #expect(s.contains("to folder \"Done\""))
        #expect(!s.contains("of account"))
    }

    // MARK: - Notes read fallback

    // spectra-scenario: notes-store-reading / Several folders have the name / script without the store
    @Test func listNotesInFolderReadsEveryFolderWithTheName() {
        #expect(NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: nil, limit: nil) == """
            tell application "Notes"
                set found to (every folder whose name is "Inbox")
                if found is {} then get folder "Inbox" -- the error of Notes for a folder that does not exist
                set out to {}
                repeat with f in found
                    repeat with n in notes of f
                        set end of out to (id of n) & "\t" & (name of n) & "\t" & ((creation date of n) as string) & "\t" & ((modification date of n) as string) & "\t" & ((shared of n) as string)
                    end repeat
                end repeat
                return out
            end tell
            """)
        let inAccount = NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: "Home", limit: 2)
        #expect(inAccount.contains("""
                set found to (every folder of account "Home" whose name is "Inbox")
                if found is {} then get folder "Inbox" of account "Home"
            """.trimmingCharacters(in: .whitespaces)))
        #expect(inAccount.contains("repeat with n in notes of f\nif (count of out) ≥ 2 then exit repeat\n"))
    }

    @Test func listNotesInFolderScriptReportsSharedFlag() {
        let s = NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: nil, limit: nil)
        #expect(s.contains("shared of n"))
    }

    @Test func getNoteFullScriptReportsSharedFlag() {
        let s = NoteScriptBuilder.getNoteFull(id: "note-1")
        #expect(s.contains("shared of p"))
    }

    // MARK: - Undo

    @Test func getNoteFullReturnsAListSoThatTabsInTheBodyAreSafe() {
        let s = NoteScriptBuilder.getNoteFull(id: "note-1")
        #expect(s.contains("return {name of p, noteBody,"))
        #expect(!s.contains("\t"))
    }

    /// Each property read is an Apple event of its own, and Notes can take
    /// seconds to answer one while it is in the background.
    @Test func getNoteFullReadsTheNoteInOneEvent() throws {
        let s = NoteScriptBuilder.getNoteFull(id: "note-1")
        let oneRead = try #require(s.range(of: "set p to properties of note id \"note-1\""))
        let fallback = try #require(s.range(of: "on error"))
        let afterFallback = try #require(s.range(of: "container:c}\n    end try", range: fallback.upperBound..<s.endIndex))
        #expect(oneRead.lowerBound < fallback.lowerBound)
        for part in [s[..<fallback.lowerBound], s[afterFallback.upperBound...]] {
            #expect(part.range(of: #"\bof n\b"#, options: .regularExpression) == nil)
        }
    }

    @Test func moveNoteToFolderIDUsesTheID() {
        let s = NoteScriptBuilder.moveNote(id: "n1", toFolderID: "f1")
        #expect(s.contains("move note id \"n1\" to folder id \"f1\""))
    }

    @Test func restoreNoteWritesTheBodyBeforeTheTitle() throws {
        let s = NoteScriptBuilder.restoreNote(id: "n1", title: "Old", bodyHTML: "<div>b</div>")
        let body = try #require(s.range(of: "set body of n to \"<div>b</div>\""))
        let title = try #require(s.range(of: "set name of n to newTitle"))
        #expect(body.lowerBound < title.lowerBound)
    }

    @Test func restoreNoteWithoutBodyLeavesTheBodyAlone() {
        let s = NoteScriptBuilder.restoreNote(id: "n1", title: "Old", bodyHTML: nil)
        #expect(!s.contains("set body"))
    }

    @Test func recreateNoteDoesNotGiveTheTitleTwice() {
        let s = NoteScriptBuilder.recreateNote(title: "T", bodyHTML: "<div>T</div>", folderID: "f1")
        #expect(s.contains("with properties {body:\"<div>T</div>\"} at folder id \"f1\""))
        #expect(!s.contains("{name:"))
    }

    @Test func undoScriptsEscapeTheirInput() {
        let s = NoteScriptBuilder.restoreNote(id: "n\"1", title: "a\"b", bodyHTML: "c\"d")
        #expect(s.contains("note id \"n\\\"1\""))
        #expect(s.contains("\"a\\\"b\""))
        #expect(s.contains("\"c\\\"d\""))
    }

    @Test func listNotesInFolderLimitEmitsExit() {
        let s = NoteScriptBuilder.listNotesInFolder(folderName: "Inbox", account: "iCloud", limit: 10)
        #expect(s.contains("count of out) ≥ 10"))
        #expect(s.contains("of account \"iCloud\""))
    }

    @Test func getNoteBodyReturnsBodyProperty() {
        let s = NoteScriptBuilder.getNoteBody(id: "note-1")
        #expect(s.contains("return body of note id \"note-1\""))
    }

    // MARK: - Share workflow helpers (#4)

    @Test func prepareShareNoteActivatesAndOpensShareMenu() {
        let s = NoteScriptBuilder.prepareShareNote(id: "x-coredata://abc/ICNote/p1")
        // Step 1: activate Notes under a bounded timeout so we can report
        // "Notes.app did not activate" if it never comes forward.
        #expect(s.contains("with timeout of"))
        #expect(s.contains("activate"))
        // Step 2: focus the note so the Share menu item targets the right one.
        #expect(s.contains("show note id \"x-coredata://abc/ICNote/p1\""))
        // Step 3: System Events triggers File → Share Note... menu item.
        #expect(s.contains("tell application \"System Events\""))
        #expect(s.contains("tell process \"Notes\""))
        #expect(s.contains("Share Note"))
        // Spec scenarios require specific error strings on failure.
        #expect(s.contains("share menu unavailable"))
        #expect(s.contains("Notes.app did not activate"))
    }

    @Test func prepareShareFolderActivatesAndOpensShareMenu() {
        let s = NoteScriptBuilder.prepareShareFolder(id: "x-coredata://abc/ICFolder/p9")
        #expect(s.contains("with timeout of"))
        #expect(s.contains("activate"))
        // Folder variant uses `show folder id` + Share Folder... menu item.
        #expect(s.contains("show folder id \"x-coredata://abc/ICFolder/p9\""))
        #expect(s.contains("Share Folder"))
        // Folder-specific error per spec.
        #expect(s.contains("folder not found"))
        #expect(s.contains("share menu unavailable"))
        #expect(s.contains("Notes.app did not activate"))
    }

    @Test func specialCharactersInTitleAreQuotedSafely() {
        let s = NoteScriptBuilder.createNote(title: "say \"hi\"", bodyHTML: "", folderName: nil, account: nil)
        #expect(s.contains("\"say \\\"hi\\\"\""))
    }
}
