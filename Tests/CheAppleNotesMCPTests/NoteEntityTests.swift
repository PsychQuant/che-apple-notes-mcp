import Foundation
import Testing
@testable import CheAppleNotesMCP

@Suite struct NoteEntityTests {

    private func makeNote(
        pk: Int64 = 42,
        identifier: String = "note-uuid",
        storeUUID: String? = "store-uuid",
        shared: Bool = false
    ) -> Note {
        var note = Note(
            pk: pk,
            identifier: identifier,
            title: "t",
            folderPK: nil,
            folderName: nil,
            accountName: nil,
            accountIdentifier: "acct-uuid",
            creationDate: nil,
            modificationDate: nil,
            isPinned: false,
            isPasswordProtected: false,
            snippet: nil,
            shared: shared,
            bodyText: nil,
            bodyHTML: nil,
            bodyDecodeError: false
        )
        note.storeUUID = storeUUID
        return note
    }

    @Test func appleScriptIDUsesStoreAndPrimaryKey() {
        let n = makeNote(pk: 7, storeUUID: "abc")
        #expect(n.appleScriptID == "x-coredata://abc/ICNote/p7")
    }

    @Test(arguments: [nil, ""] as [String?])
    func appleScriptIDFallsBackWithoutStoreUUID(storeUUID: String?) {
        let n = makeNote(identifier: "fallback-uuid", storeUUID: storeUUID)
        #expect(n.appleScriptID == "fallback-uuid")
    }

    @Test func bodyDecodeErrorDefaultsFalse() {
        let n = makeNote()
        #expect(!n.bodyDecodeError)
    }

    @Test func sharedDefaultsFalse() {
        let n = makeNote()
        #expect(!n.shared)
    }

    @Test func sharedCanBeSetTrue() {
        let n = makeNote(shared: true)
        #expect(n.shared)
    }

    @Test func attachmentDefaultsLocalPathNil() {
        let a = Attachment(pk: 1, identifier: "att", filename: "x.png", typeUTI: "public.png", parentNotePK: 7)
        #expect(a.localPath == nil)
    }
}
