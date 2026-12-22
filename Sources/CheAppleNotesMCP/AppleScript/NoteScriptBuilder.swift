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

    static func deleteFolder(id: String) -> String {
        """
        tell application "Notes"
            set f to folder id \(AppleScriptEscape.quote(id))
            if (count of notes of f) > 0 then
                error "Folder is not empty"
            end if
            delete f
            return "deleted"
        end tell
        """
    }

    // MARK: - Notes (write)

    static func createNote(title: String, bodyHTML: String, folderName: String?, account: String?) -> String {
        var props = "{name:\(AppleScriptEscape.quote(title)), body:\(AppleScriptEscape.quote(bodyHTML))}"
        _ = props  // silence unused-var if target changes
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
        return """
        tell application "Notes"
            set n to make new note with properties {name:\(AppleScriptEscape.quote(title)), body:\(AppleScriptEscape.quote(bodyHTML))} at \(target)
            return id of n
        end tell
        """
    }

    static func updateNote(id: String, newTitle: String?, newBodyHTML: String?) -> String {
        var lines: [String] = []
        lines.append("tell application \"Notes\"")
        lines.append("    set n to note id \(AppleScriptEscape.quote(id))")
        if let title = newTitle {
            lines.append("    set name of n to \(AppleScriptEscape.quote(title))")
        }
        if let html = newBodyHTML {
            lines.append("    set body of n to \(AppleScriptEscape.quote(html))")
        }
        lines.append("    return id of n")
        lines.append("end tell")
        return lines.joined(separator: "\n")
    }

    static func deleteNote(id: String) -> String {
        """
        tell application "Notes"
            delete note id \(AppleScriptEscape.quote(id))
            return "deleted"
        end tell
        """
    }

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
            return id of note id \(AppleScriptEscape.quote(id))
        end tell
        """
    }

    // MARK: - Notes (read fallback — used when SQLite unavailable)

    static func listNotesInFolder(folderName: String, account: String?, limit: Int?) -> String {
        let target: String
        if let a = account {
            target = "folder \(AppleScriptEscape.quote(folderName)) of account \(AppleScriptEscape.quote(a))"
        } else {
            target = "folder \(AppleScriptEscape.quote(folderName))"
        }
        let limitClause = limit.map { "\nif (count of out) ≥ \($0) then exit repeat" } ?? ""
        return """
        tell application "Notes"
            set out to {}
            repeat with n in notes of \(target)\(limitClause)
                set end of out to (id of n) & "\t" & (name of n) & "\t" & ((creation date of n) as string) & "\t" & ((modification date of n) as string) & "\t" & ((shared of n) as string)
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
    /// folder_id, locked, attachment_count, folder_is_top_level (empty when not known).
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
                set p to {name:name of n, creation date:creation date of n, modification date:modification date of n, shared:shared of n, container:container of n}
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
            set attachmentCount to 0
            try
                set attachmentCount to count of attachments of note id \(AppleScriptEscape.quote(id))
            end try
            return {name of p, noteBody, (creation date of p) as string, (modification date of p) as string, folderName, accountName, (shared of p) as string, folderID, isLocked as string, attachmentCount as string, isTopLevel}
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

    static func moveNote(id: String, toFolderID: String) -> String {
        """
        tell application "Notes"
            move note id \(AppleScriptEscape.quote(id)) to folder id \(AppleScriptEscape.quote(toFolderID))
            return id of note id \(AppleScriptEscape.quote(id))
        end tell
        """
    }

    /// The body goes first: writing it makes Notes take the title from the
    /// first line.
    static func restoreNote(id: String, title: String, bodyHTML: String?) -> String {
        var lines = [
            "tell application \"Notes\"",
            "    set n to note id \(AppleScriptEscape.quote(id))"
        ]
        if let bodyHTML {
            lines.append("    set body of n to \(AppleScriptEscape.quote(bodyHTML))")
        }
        lines += restoreTitle(title)
        lines += ["    return id of n", "end tell"]
        return lines.joined(separator: "\n")
    }

    /// The body that Notes returns starts with the title line, so the note is
    /// made from the body alone; giving the title too would repeat that line.
    static func recreateNote(title: String, bodyHTML: String, folderID: String) -> String {
        let lines = [
            "tell application \"Notes\"",
            "    set n to make new note with properties {body:\(AppleScriptEscape.quote(bodyHTML))} at folder id \(AppleScriptEscape.quote(folderID))"
        ] + restoreTitle(title) + ["    return id of n", "end tell"]
        return lines.joined(separator: "\n")
    }

    private static func restoreTitle(_ title: String) -> [String] {
        [
            "    considering case",
            "        if name of n is not \(AppleScriptEscape.quote(title)) then set name of n to \(AppleScriptEscape.quote(title))",
            "    end considering"
        ]
    }

    // MARK: - Batch

    static func createNotesBatch(entries: [(title: String, bodyHTML: String, folder: String?, account: String?)]) -> String {
        var lines: [String] = []
        lines.append("tell application \"Notes\"")
        lines.append("    set ids to {}")
        for e in entries {
            let target: String
            switch (e.folder, e.account) {
            case (let f?, let a?):
                target = "folder \(AppleScriptEscape.quote(f)) of account \(AppleScriptEscape.quote(a))"
            case (let f?, nil):
                target = "folder \(AppleScriptEscape.quote(f))"
            case (nil, let a?):
                target = "default folder of account \(AppleScriptEscape.quote(a))"
            case (nil, nil):
                target = "default folder of default account"
            }
            lines.append("    set n to make new note with properties {name:\(AppleScriptEscape.quote(e.title)), body:\(AppleScriptEscape.quote(e.bodyHTML))} at \(target)")
            lines.append("    set end of ids to id of n")
        }
        lines.append("    return ids")
        lines.append("end tell")
        return lines.joined(separator: "\n")
    }

    static func deleteNotesBatch(ids: [String]) -> String {
        var lines: [String] = []
        lines.append("tell application \"Notes\"")
        for id in ids {
            lines.append("    delete note id \(AppleScriptEscape.quote(id))")
        }
        lines.append("    return \"deleted\"")
        lines.append("end tell")
        return lines.joined(separator: "\n")
    }

    static func moveNotesBatch(ids: [String], toFolderName: String, account: String?) -> String {
        let target: String
        if let a = account {
            target = "folder \(AppleScriptEscape.quote(toFolderName)) of account \(AppleScriptEscape.quote(a))"
        } else {
            target = "folder \(AppleScriptEscape.quote(toFolderName))"
        }
        var lines: [String] = []
        lines.append("tell application \"Notes\"")
        for id in ids {
            lines.append("    move note id \(AppleScriptEscape.quote(id)) to \(target)")
        }
        lines.append("    return \"moved\"")
        lines.append("end tell")
        return lines.joined(separator: "\n")
    }
}
