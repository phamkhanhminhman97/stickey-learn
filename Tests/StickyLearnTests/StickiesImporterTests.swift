import Testing
import AppKit
import Foundation
@testable import StickyLearn

@Suite("StickiesImporter")
struct StickiesImporterTests {
    func makeDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("stickies-test-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Ghi một ghi chú đúng kiểu Stickies lưu: thư mục .rtfd chứa TXT.rtf.
    func writeRTFD(_ text: String, named name: String, in dir: URL) throws {
        let attr = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 14)])
        let wrapper = try attr.fileWrapper(from: NSRange(location: 0, length: attr.length),
                                           documentAttributes: [.documentType: NSAttributedString.DocumentType.rtfd])
        try wrapper.write(to: dir.appendingPathComponent(name + ".rtfd"), options: .atomic, originalContentsURL: nil)
    }

    @Test func readsRTFDRTFAndTXTWithVietnamese() throws {
        let dir = try makeDir()
        let sticky = "1. take my kids to school\n9. It depends.        Tuỳ (bài 43)\nIn a while: là lâu rồi"
        try writeRTFD(sticky, named: "AAAA", in: dir)

        let rtf = NSAttributedString(string: "go to work        đi làm")
        let rtfData = try rtf.data(from: NSRange(location: 0, length: rtf.length),
                                   documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        try rtfData.write(to: dir.appendingPathComponent("BBBB.rtf"))
        try Data("plain text note\n".utf8).write(to: dir.appendingPathComponent("CCCC.txt"))
        try Data("ignored".utf8).write(to: dir.appendingPathComponent(".SavedStickiesState"))

        let notes = try StickiesImporter.load(from: dir)
        #expect(notes.count == 3)
        let texts = Set(notes.map { $0.text })
        #expect(texts.contains(sticky))
        #expect(texts.contains("go to work        đi làm"))
        #expect(texts.contains("plain text note"))
        #expect(notes.allSatisfy { $0.date != nil })
    }

    @Test func importedStickyBecomesAStudyNoteWhenItLooksLikeVocabulary() throws {
        let dir = try makeDir()
        try writeRTFD(userSticky, named: "VOCAB", in: dir)
        try writeRTFD("mua sữa\ngọi điện cho mẹ\nđón con lúc 5 giờ", named: "TODO", in: dir)
        let notes = try StickiesImporter.load(from: dir)
        let byText = Dictionary(uniqueKeysWithValues: notes.map { ($0.text, ImportedNote.looksLikeVocabulary($0.text)) })
        #expect(byText[userSticky] == true)
        #expect(byText["mua sữa\ngọi điện cho mẹ\nđón con lúc 5 giờ"] == false)
    }

    @Test func emptyNotesAreSkippedAndObjectReplacementCharsRemoved() throws {
        let dir = try makeDir()
        try writeRTFD("", named: "EMPTY", in: dir)
        try writeRTFD("\u{FFFC}\n   ", named: "IMAGEONLY", in: dir)
        try writeRTFD("real note", named: "REAL", in: dir)
        let notes = try StickiesImporter.load(from: dir)
        #expect(notes.map { $0.text } == ["real note"])
    }

    @Test func missingFolderIsNotFoundAndPermissionErrorsAreRecognised() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("no-such-" + UUID().uuidString)
        #expect(throws: StickiesImporter.ImportError.notFound) { try StickiesImporter.load(from: missing) }
        let eperm = NSError(domain: NSCocoaErrorDomain, code: NSFileReadUnknownError,
                            userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))])
        #expect(StickiesImporter.classify(eperm) == .noPermission)
        #expect(StickiesImporter.classify(CocoaError(.fileReadNoPermission)) == .noPermission)
        #expect(StickiesImporter.classify(CocoaError(.fileReadNoSuchFile)) == .notFound)
    }

    @MainActor
    @Test func importingTwiceDoesNotDuplicateNotes() throws {
        let dir = try makeDir()
        try writeRTFD(userSticky, named: "VOCAB", in: dir)
        let store = JSONStore(directory: dir.appendingPathComponent("data"))
        let state = AppState(store: store)
        let list = try StickiesImporter.load(from: dir)
        let first = state.importNotes(list)
        let second = state.importNotes(list)
        #expect(first == 1)
        #expect(second == 0)
        #expect(state.data.notes.count == 1)
        #expect(state.data.notes[0].studyEnabled)
        #expect(state.data.items.count == 14)
    }
}
