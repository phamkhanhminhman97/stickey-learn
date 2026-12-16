import Testing
import Foundation
@testable import StickyLearn

@Suite("ReminderPreview")
struct ReminderPreviewTests {
    var settings: ReminderSettings {
        var s = ReminderSettings()
        s.intervalMinutes = 50
        s.maxPromptsPerDay = 9
        return s
    }

    func preview(_ items: [StudyItem], now: Date, last: Date?, prompts: Int = 2, newPrompts: Int = 0,
                 paused: Date? = nil, s: ReminderSettings? = nil) -> [ReminderPreview.Slot] {
        ReminderPreview.upcoming(items: items, now: now, lastPromptAt: last, promptsToday: prompts, newPromptsToday: newPrompts,
                                 pausedUntil: paused, cooldown: [:], settings: s ?? settings, calendar: vnCalendar)
    }

    /// Tình huống thật tối 29/11: nhắc lần cuối 20:37, cách nhau 50 phút, ba cụm "Quên" đến hạn 20:45.
    @Test func dueItemsWaitForTheNextReminderSlot() {
        let a = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 45))
        let b = makeItem("in a while", phase: .learning, due: date(2026, 11, 29, 20, 45))
        let c = makeItem("cut down on", phase: .learning, due: date(2026, 11, 29, 20, 46))
        let slots = preview([a, b, c], now: date(2026, 11, 29, 21, 4), last: date(2026, 11, 29, 20, 37))
        #expect(slots.map { $0.at } == [date(2026, 11, 29, 21, 27), date(2026, 11, 29, 22, 17), date(2026, 11, 30, 6, 0)])
        #expect(slots.map { $0.itemID } == [a.id, b.id, c.id])
    }

    @Test func itemDueTomorrowWaitsForReminderHours() {
        let a = makeItem("bustling", phase: .review, due: date(2026, 11, 30, 6, 0))
        let slots = preview([a], now: date(2026, 11, 29, 21, 4), last: nil)
        #expect(slots.map { $0.at } == [date(2026, 11, 30, 6, 0)])
    }

    @Test func dailyLimitPushesToTomorrow() {
        let a = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 0))
        let slots = preview([a], now: date(2026, 11, 29, 21, 4), last: nil, prompts: 9)
        #expect(slots.map { $0.at } == [date(2026, 11, 30, 6, 0)])
    }

    @Test func pauseAndDisabledAreRespected() {
        let a = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 0))
        #expect(preview([a], now: date(2026, 11, 29, 21, 4), last: nil, paused: date(2026, 11, 29, 22, 0)).map { $0.at }
                == [date(2026, 11, 29, 22, 0)])
        var off = settings
        off.enabled = false
        #expect(preview([a], now: date(2026, 11, 29, 21, 4), last: nil, s: off).isEmpty)
    }

    @Test func noNewPhraseWhileTheActiveListIsFull() {
        let fresh = makeItem("bustling", created: date(2026, 11, 29, 9))
        let due = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 0))
        let slots = ReminderPreview.upcoming(items: [fresh, due], now: date(2026, 11, 29, 21, 4), lastPromptAt: nil, promptsToday: 0,
                                             newPromptsToday: 0, pausedUntil: nil, cooldown: [:], settings: settings,
                                             calendar: vnCalendar, activeSlots: 0)
        #expect(slots.map { $0.itemID } == [due.id])
    }

    @Test func newPhrasesOverTheDailyBudgetWaitForTomorrow() {
        let fresh = makeItem("bustling", created: date(2026, 11, 29, 9))
        let slots = preview([fresh], now: date(2026, 11, 29, 21, 4), last: nil, newPrompts: 3)
        #expect(slots.map { $0.at } == [date(2026, 11, 30, 6, 0)])
    }
}
