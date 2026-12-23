import Foundation

/// Compose AppleScript source for Notes.app operations.
///
/// Conventions:
/// - IDs are the `x-coredata://...` URL, which corresponds to `ZIDENTIFIER` in
///   SQLite. Targets use `note id "..."` rather than name lookup for
///   reliability.
/// - `account` parameter disambiguates when folder names collide across
///   accounts (iCloud vs On My Mac). Omit to use the first match.
/// - Results are returned as AppleScript records/lists that parse to Swift via
///   NSAppleEventDescriptor conversion, or as bare strings for single-value
///   returns.
enum NoteScriptBuilder {

    // MARK: - Folders

    static func listFolders() -> String {
        """
        tell application "Notes"
            set out to {}
            repeat with a in accounts
                set aname to name of a
                repeat with f in folders of a
                    set fname to name of f
                    set fid to id of f
                    set fshared to (shared of f) as string
                    set end of out to aname & "\t" & fname & "\t" & fid & "\t" & fshared
                end repeat
            end repeat
            return out
        end tell
        """
    }

    static func createFolder(title: String, account: String?) -> String {
        let target = account.map { "account \(AppleScriptEscape.quote($0))" } ?? "default account"
        return """
        tell application "Notes"
            set f to make new folder with properties {name:\(AppleScriptEscape.quote(title))} at \(target)
            return id of f
        end tell
        """
    }

    static func renameFolder(id: String, newTitle: String) -> String {
        """
        tell application "Notes"
            set name of folder id \(AppleScriptEscape.quote(id)) to \(AppleScriptEscape.quote(newTitle))
            return id of folder id \(AppleScriptEscape.quote(id))
        end tell
        """
    }

    /// Looks into the folder and deletes in one script. What Notes does with the
    /// folders inside a deleted folder is not known, so one of them is enough to
    /// refuse. When Notes does not tell a count, the script ends there in an error.
    static func deleteFolder(id: String) -> String {
        """
        tell application "Notes"
            set f to folder id \(AppleScriptEscape.quote(id))
            if (count of notes of f) > 0 then error "Folder is not empty: it has notes. Nothing was deleted."
            if (count of folders of f) > 0 then error "Folder is not empty: it has a folder inside it. Nothing was deleted."
            delete f
            return "deleted"
        end tell
        """
    }

    // MARK: - Notes (write)

    static func createNote(title: String, bodyHTML: String, folderName: String?, account: String?) -> String {
        let target: String
        switch (folderName, account) {
        case (let f?, let a?):
            target = "folder \(AppleScriptEscape.quote(f)) of account \(AppleScriptEscape.quote(a))"
        case (let f?, nil):
            target = "folder \(AppleScriptEscape.quote(f))"
        case (nil, let a?):
            target = "default folder of account \(AppleScriptEscape.quote(a))"
        case (nil, nil):
            target = "default folder of default account"
        }
        let lines = [
            "tell application \"Notes\"",
            "    set n to make new note with properties {name:\(AppleScriptEscape.quote(title)), body:\(AppleScriptEscape.quote(bodyHTML))} at \(target)"
        ] + afterFirstChange(["return id of n"]) + ["end tell"]
        return lines.joined(separator: "\n")
    }

    /// The body goes first: writing it makes Notes take the title from the
    /// first line. Without a new title, the note keeps the one it has.
    /// Does not ask for the id after the writes: when that fails, the script
    /// fails although the note was updated.
    static func updateNote(id: String, newTitle: String?, newBodyHTML: String?) -> String {
        var lines = [
            "tell application \"Notes\"",
            "    set n to note id \(AppleScriptEscape.quote(id))",
            "    set newTitle to \(newTitle.map(AppleScriptEscape.quote) ?? "name of n")"
        ]
        if let html = newBodyHTML {
            lines.append("    set body of n to \(AppleScriptEscape.quote(html))")
            lines += afterFirstChange(writeNewTitle)
        } else {
            lines += writeNewTitle.map { "    " + $0 }
        }
        return (lines + ["    return \(AppleScriptEscape.quote(id))", "end tell"]).joined(separator: "\n")
    }

    /// Error -1728 means that there is no such note or folder, so that nothing was
    /// done. It does not mean that once a script has changed something, so from
    /// there on the script ends in another error.
    private static func afterFirstChange(_ lines: [String]) -> [String] {
        ["    try"] + lines.map { "        " + $0 } + [
            "    on error m number e",
            "        if e is -1728 then error m & \" (error -1728 after a part of the change)\" number -2700",
            "        error m number e",
            "    end try"
        ]
    }

    static func deleteNote(id: String) -> String {
        """
        tell application "Notes"
            delete note id \(AppleScriptEscape.quote(id))
            return "deleted"
        end tell
        """
    }

    /// Looks at the folder and deletes in one script, because Notes removes a note
    /// for good when it is deleted in Recently Deleted, and a note can go there
    /// between two scripts. Everything before the delete ends in an answer and
    /// not in an error, so an error means that Notes was asked to delete. The
    /// container is read first: in one line with its properties, Notes answers
    /// with a folder that has no name.
    static func deleteNoteOutsideRecentlyDeleted(id: String) -> String {
        let note = "note id \(AppleScriptEscape.quote(id))"
        return """
        tell application "Notes"
            set isGone to missing value
            try
                if not (exists \(note)) then error "There is no such note." number -1728
                try
                    set c to container of \(note)
                    set f to properties of c
                    set folderName to name of f
                    if folderName is not "" then
                        set hasName to id of folderName is id of "Recently Deleted"
                        if hasName then
                            set a to container of f
                            if a is missing value then error "Notes did not say what the folder is in."
                            set hasName to class of a is not folder
                        end if
                        set isGone to hasName
                    end if
                end try
            on error m number e
                return {"not asked", m, e as string}
            end try
            if isGone is missing value then return {"folder not told"}
            if isGone then return {"in Recently Deleted"}
            delete \(note)
            return {"deleted"}
        end tell
        """
    }

    /// Does not read the note after the move: when that fails, the script fails
    /// although the note was moved.
    static func moveNote(id: String, toFolderName: String, account: String?) -> String {
        let target: String
        if let a = account {
            target = "folder \(AppleScriptEscape.quote(toFolderName)) of account \(AppleScriptEscape.quote(a))"
        } else {
            target = "folder \(AppleScriptEscape.quote(toFolderName))"
        }
        return """
        tell application "Notes"
            move note id \(AppleScriptEscape.quote(id)) to \(target)
            return "moved"
        end tell
        """
    }

    // MARK: - Notes (read fallback — used when SQLite unavailable)

    static func listNotesInFolder(folderName: String, account: String?, limit: Int?) -> String {
        let name = AppleScriptEscape.quote(folderName)
        let place = account.map { " of account \(AppleScriptEscape.quote($0))" } ?? ""
        let limitClause = limit.map { "\nif (count of out) ≥ \($0) then exit repeat" } ?? ""
        return """
        tell application "Notes"
            set found to (every folder\(place) whose name is \(name))
            if found is {} then get folder \(name)\(place) -- the error of Notes for a folder that does not exist
            set out to {}
            repeat with f in found
                repeat with n in notes of f\(limitClause)
                    set end of out to (id of n) & "\t" & (name of n) & "\t" & ((creation date of n) as string) & "\t" & ((modification date of n) as string) & "\t" & ((shared of n) as string)
                end repeat
            end repeat
            return out
        end tell
        """
    }

    // MARK: - Share workflow helpers (#4)

    /// Activate Notes.app, focus the target note, then trigger the
    /// `File → Share Note...` menu item via System Events. The user finishes
    /// the share (invitee, permission, Send) manually per spec — the tool
    /// never auto-fills anything.
    ///
    /// The script layers three try/on-error blocks so each failure mode
    /// surfaces with a distinct message matching the spec scenarios:
    /// - Activate timeout → "Notes.app did not activate"
    /// - `show note` fails → bubbles the AS error (likely unknown id)
    /// - Menu item missing → "share menu unavailable"
    static func prepareShareNote(id: String) -> String {
        let idLit = AppleScriptEscape.quote(id)
        return """
        with timeout of 5 seconds
            try
                tell application "Notes" to activate
            on error
                error "Notes.app did not activate"
            end try
        end timeout
        tell application "Notes"
            show note id \(idLit)
        end tell
        tell application "System Events"
            tell process "Notes"
                try
                    click menu item "Share Note..." of menu "File" of menu bar 1
                on error
                    try
                        click menu item "Share Note…" of menu "File" of menu bar 1
                    on error
                        error "share menu unavailable"
                    end try
                end try
            end tell
        end tell
        return "prepared"
        """
    }

    /// Folder variant: activate Notes.app, show the folder, trigger
    /// `File → Share Folder...`. Separate error messages let the caller
    /// distinguish an invalid folder id from a missing menu item.
    static func prepareShareFolder(id: String) -> String {
        let idLit = AppleScriptEscape.quote(id)
        return """
        with timeout of 5 seconds
            try
                tell application "Notes" to activate
            on error
                error "Notes.app did not activate"
            end try
        end timeout
        tell application "Notes"
            try
                show folder id \(idLit)
            on error
                error "folder not found"
            end try
        end tell
        tell application "System Events"
            tell process "Notes"
                try
                    click menu item "Share Folder..." of menu "File" of menu bar 1
                on error
                    try
                        click menu item "Share Folder…" of menu "File" of menu bar 1
                    on error
                        error "share menu unavailable"
                    end try
                end try
            end tell
        end tell
        return "prepared"
        """
    }

    static func getNoteBody(id: String) -> String {
        """
        tell application "Notes"
            return body of note id \(AppleScriptEscape.quote(id))
        end tell
        """
    }

    /// Single-roundtrip metadata + body fetch. Returns a list of text items, not
    /// tab-separated text, because a body can contain a tab: title, body_html,
    /// creation_date, modification_date, folder_name, account_name, shared,
    /// folder_id, locked, folder_is_top_level (empty when not known).
    ///
    /// The container of a note in a nested folder is a folder whose container is
    /// again a folder, so the account is found by walking up.
    static func getNoteFull(id: String) -> String {
        """
        tell application "Notes"
            try
                set p to properties of note id \(AppleScriptEscape.quote(id))
                set isLocked to password protected of p
                set noteBody to ""
                if not isLocked then set noteBody to body of p
            on error
                set n to note id \(AppleScriptEscape.quote(id))
                set isLocked to password protected of n
                set noteBody to ""
                if not isLocked then set noteBody to body of n
                set c to missing value
                try
                    set c to container of n
                end try
                set p to {name:name of n, creation date:creation date of n, modification date:modification date of n, shared:shared of n, container:c}
            end try
            set folderName to ""
            set folderID to ""
            set accountName to ""
            set isTopLevel to ""
            try
                set f to properties of (container of p)
                set folderName to name of f
                set folderID to id of f
                set a to container of f
                set isTopLevel to (class of a is not folder) as string
                repeat while class of a is folder
                    set a to container of a
                end repeat
                set accountName to name of a
            end try
            return {name of p, noteBody, (creation date of p) as string, (modification date of p) as string, folderName, accountName, (shared of p) as string, folderID, isLocked as string, isTopLevel}
        end tell
        """
    }

    // MARK: - Notes (undo)

    static func noteExists(id: String) -> String {
        """
        tell application "Notes"
            return (exists note id \(AppleScriptEscape.quote(id))) as string
        end tell
        """
    }

    /// Does not read the note after the move, as the move by folder name.
    static func moveNote(id: String, toFolderID: String) -> String {
        """
        tell application "Notes"
            move note id \(AppleScriptEscape.quote(id)) to folder id \(AppleScriptEscape.quote(toFolderID))
            return "moved"
        end tell
        """
    }

    static func restoreNote(id: String, title: String, bodyHTML: String?) -> String {
        updateNote(id: id, newTitle: title, newBodyHTML: bodyHTML)
    }

    /// The body that Notes returns starts with the title line, so the note is
    /// made from the body alone; giving the title too would repeat that line.
    static func recreateNote(title: String, bodyHTML: String, folderID: String) -> String {
        let lines = [
            "tell application \"Notes\"",
            "    set n to make new note with properties {body:\(AppleScriptEscape.quote(bodyHTML))} at folder id \(AppleScriptEscape.quote(folderID))"
        ] + afterFirstChange(["set newTitle to \(AppleScriptEscape.quote(title))"] + writeNewTitle + ["return id of n"]) + ["end tell"]
        return lines.joined(separator: "\n")
    }

    /// Compares code points: for AppleScript `…` is equal to three dots, and a
    /// full-width letter to a half-width one, also when it is considering case.
    private static let writeNewTitle = [
        "set currentTitle to name of n",
        "if id of currentTitle is not id of newTitle then set name of n to newTitle"
    ]
}
