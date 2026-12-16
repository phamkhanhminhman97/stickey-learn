import Testing
import Foundation
@testable import StickyLearn

/// Lề bút đỏ của ghi chú: dòng nào là cụm, nghĩa bắt đầu ở đâu, và cụm được chấm dấu gì.
@Suite("NoteMarks")
struct NoteMarksTests {
    static let note = "It depends.    Tuỳ\nin a while    lâu rồi (nối: in-nơ-quai)\nbut i still enjoy it\n"
        + "Cứ thấy \"ở [địa điểm] có...\" thì cấm dùng have, bật thẳng There is / There are ... lên đầu câu.)\n\n"
        + "- deal with a complaint: xử lý khiếu nại\n    I dealt with a complaint today."

    @Test func linesFollowTheTextExactly() {
        let lines = NoteParser.lines(Self.note)
        #expect(lines.count == Self.note.components(separatedBy: "\n").count)
        #expect(lines[0] == NoteLine(kind: .entry(key: "it depends"), hintStart: 15))
        #expect(lines[1].kind == .entry(key: "in a while"))
        #expect(lines[1].hintStart == 14)
        #expect(lines[2] == NoteLine(kind: .entry(key: "but i still enjoy it"), hintStart: nil))
        #expect(lines[3].kind == .tip)
        #expect(lines[4].kind == .blank)
        #expect(lines[5].kind == .entry(key: "deal with a complaint"))
        #expect(lines[5].hintStart == 25)
        #expect(lines[6].kind == .example)
    }

    @Test func meaningWrittenFirstIsNotTinted() {
        let lines = NoteParser.lines("hòa thuận với ai    get on well with")
        #expect(lines[0].kind == .entry(key: "get on well with"))
        #expect(lines[0].hintStart == nil)
    }

    @MainActor
    @Test func marksFollowMemoryState() {
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let cal = Calendar(identifier: .gregorian)
        var it = StudyItem(front: "deal with a complaint", hint: nil, examples: [], noteID: UUID(), now: now)
        #expect(NoteWindowController.mark(it, hidden: false, now: now, calendar: cal) == .fresh)
        #expect(NoteWindowController.mark(it, hidden: true, now: now, calendar: cal) == .waiting)

        it.srs.phase = .review
        it.srs.due = now.addingTimeInterval(-60)
        #expect(NoteWindowController.mark(it, hidden: false, now: now, calendar: cal) == .due)

        it.srs.due = now.addingTimeInterval(86_400)
        it.srs.lastGrade = .good
        #expect(NoteWindowController.mark(it, hidden: false, now: now, calendar: cal) == .known)
        it.srs.lastGrade = .hard
        #expect(NoteWindowController.mark(it, hidden: false, now: now, calendar: cal) == .shaky)

        it.srs.lastGrade = .good
        it.log = (0..<3).map { ReviewLog(date: now.addingTimeInterval(Double(-$0) * 86_400), grade: .good, kind: "recall") }
        #expect(NoteWindowController.mark(it, hidden: false, now: now, calendar: cal) == .mastered)
    }
}
