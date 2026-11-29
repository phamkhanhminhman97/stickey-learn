import Testing
import Foundation
@testable import StickyLearn

@Suite("ItemSync")
struct ItemSyncTests {
    let now = date(2026, 11, 29, 21, 0)

    func note(_ text: String, study: Bool = true) -> Note {
        Note(text: text, studyEnabled: study, now: now)
    }

    func good(_ item: StudyItem) -> SRSState {
        Scheduler.apply(.good, to: item.srs, now: now, calendar: vnCalendar)
    }

    @Test func createsCardsOnlyFromNotesInStudyMode() {
        let items = ItemSync.reconcile(items: [], notes: [note(userSticky), note("buy milk\ncall mom", study: false)], now: now)
        #expect(items.count == 14)
        #expect(items.allSatisfy { $0.active })
        #expect(!items.contains { $0.key == "buy milk" })
    }

    @Test func editingAHintKeepsProgressBecauseTheKeyIsUnchanged() {
        var n = note("It depends.   Tuỳ")
        var items = ItemSync.reconcile(items: [], notes: [n], now: now)
        items[0].srs = good(items[0])
        let id = items[0].id
        n.text = "Bustling\nIt depends   tuỳ ngữ cảnh"
        items = ItemSync.reconcile(items: items, notes: [n], now: now)
        let it = items.first { $0.key == "it depends" }!
        #expect(it.id == id)
        #expect(it.srs.reps == 1)
        #expect(it.hint == "tuỳ ngữ cảnh")
        #expect(items.count == 2)
    }

    @Test func removedLinesDeactivateStudiedCardsAndDropNeverStudiedOnes() {
        var n = note("take care of\nIt depends")
        var items = ItemSync.reconcile(items: [], notes: [n], now: now)
        items[1].srs = good(items[1])
        n.text = "other phrase"
        items = ItemSync.reconcile(items: items, notes: [n], now: now)
        #expect(items.contains { $0.key == "it depends" && !$0.active })
        #expect(!items.contains { $0.key == "take care of" })
        #expect(items.contains { $0.key == "other phrase" && $0.active })
    }

    @Test func switchingStudyModeOffAndOnRestoresTheSameCard() {
        var n = note("It depends")
        var items = ItemSync.reconcile(items: [], notes: [n], now: now)
        items[0].srs = good(items[0])
        let id = items[0].id
        n.studyEnabled = false
        items = ItemSync.reconcile(items: items, notes: [n], now: now)
        #expect(items.count == 1)
        #expect(!items[0].active)
        n.studyEnabled = true
        items = ItemSync.reconcile(items: items, notes: [n], now: now)
        #expect(items[0].id == id)
        #expect(items[0].active)
        #expect(items[0].srs.reps == 1)
    }

    @Test func samePhraseInTwoNotesIsOneCardWithBothSources() {
        let a = note("It depends   tuỳ")
        let b = note("it depends.\nBustling")
        let items = ItemSync.reconcile(items: [], notes: [a, b], now: now)
        #expect(items.count == 2)
        let it = items.first { $0.key == "it depends" }!
        #expect(Set(it.sourceNoteIDs) == Set([a.id, b.id]))
        #expect(it.hint == "tuỳ")
    }

    @Test func deletingANoteDeactivatesItsStudiedCards() {
        let n = note("It depends")
        var items = ItemSync.reconcile(items: [], notes: [n], now: now)
        items[0].srs = good(items[0])
        items = ItemSync.reconcile(items: items, notes: [], now: now)
        #expect(items.count == 1)
        #expect(!items[0].active)
        #expect(items[0].sourceNoteIDs.isEmpty)
    }

    @Test func aiCardSurvivesWhenTheLineIsRemovedSoItIsNotPaidForTwice() {
        var n = note("Bustling")
        var items = ItemSync.reconcile(items: [], notes: [n], now: now)
        items[0].card = Card(phrase: "Bustling", meaningVI: "nhộn nhịp")
        n.text = ""
        items = ItemSync.reconcile(items: items, notes: [n], now: now)
        #expect(items.count == 1)
        #expect(!items[0].active)
        #expect(items[0].card != nil)
    }
}
