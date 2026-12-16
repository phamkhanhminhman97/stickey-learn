import Testing
import Foundation
@testable import StickyLearn

/// Hẹn giờ nhắc riêng cho từng cụm.
@Suite("PinnedReminder")
struct PinnedReminderTests {
    var settings: ReminderSettings {
        var s = ReminderSettings()
        s.intervalMinutes = 50
        s.maxPromptsPerDay = 9
        return s
    }

    func context(_ now: Date) -> ReminderContext {
        ReminderContext(now: now, lastPromptAt: now.addingTimeInterval(-60), promptsToday: 9, pausedUntil: nil,
                        idleSeconds: 10, activeForSeconds: 900, screenLocked: false, cardVisible: false, hasCandidate: false,
                        pinnedDue: true)
    }

    @Test func pinnedSkipsIntervalDailyLimitAndReminderHours() {
        let s = settings
        #expect(ReminderPolicy.decide(context(date(2026, 11, 29, 21, 0)), s, calendar: vnCalendar) == .show)
        #expect(ReminderPolicy.decide(context(date(2026, 11, 29, 23, 30)), s, calendar: vnCalendar) == .show)

        var c = context(date(2026, 11, 29, 21, 0))
        c.cardVisible = true
        #expect(ReminderPolicy.decide(c, s, calendar: vnCalendar) == .wait("đang có thẻ trên màn hình"))
        c.cardVisible = false
        c.idleSeconds = 0.5
        #expect(ReminderPolicy.decide(c, s, calendar: vnCalendar) == .wait("đang thao tác"))
        c.idleSeconds = 10
        c.pausedUntil = c.now.addingTimeInterval(600)
        #expect(ReminderPolicy.decide(c, s, calendar: vnCalendar) == .wait("đang tạm dừng"))
    }

    @Test func pinnedItemWaitsForItsTime() {
        var a = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 0))
        a.remindAt = date(2026, 11, 29, 21, 30)
        let b = makeItem("in a while", phase: .learning, due: date(2026, 11, 29, 20, 0))
        let now = date(2026, 11, 29, 21, 0)
        // Trước giờ hẹn: cụm hẹn không được nhắc thường, cụm kia vẫn nhắc.
        #expect(Scheduler.pickNext(items: [a, b], now: now, newBudget: 3)?.id == b.id)
        #expect(Scheduler.pickNext(items: [a], now: now, newBudget: 3) == nil)
        #expect(Scheduler.pinnedDue(items: [a, b], now: now) == nil)
        #expect(Scheduler.pinnedDue(items: [a, b], now: date(2026, 11, 29, 21, 30))?.id == a.id)
        a.suspended = true
        #expect(Scheduler.pinnedDue(items: [a, b], now: date(2026, 11, 29, 21, 30)) == nil)
    }

    @Test func previewShowsPinnedTimeEvenOutsideReminderHours() {
        var a = makeItem("It depends.", phase: .review, due: date(2026, 12, 5, 6, 0))
        a.remindAt = date(2026, 11, 29, 23, 15)
        let b = makeItem("in a while", phase: .learning, due: date(2026, 11, 29, 20, 0))
        let slots = ReminderPreview.upcoming(items: [a, b], now: date(2026, 11, 29, 21, 4), lastPromptAt: date(2026, 11, 29, 20, 37),
                                             promptsToday: 2, newPromptsToday: 0, pausedUntil: nil, cooldown: [:],
                                             settings: settings, calendar: vnCalendar)
        #expect(slots.map { $0.itemID } == [b.id, a.id])
        #expect(slots.map { $0.at } == [date(2026, 11, 29, 21, 27), date(2026, 11, 29, 23, 15)])
        #expect(slots.map { $0.pinned } == [false, true])
    }

    @Test func pinnedSlotPushesTheNextRegularReminder() {
        var a = makeItem("It depends.", phase: .learning, due: date(2026, 11, 29, 20, 0))
        a.remindAt = date(2026, 11, 29, 21, 10)
        let b = makeItem("in a while", phase: .learning, due: date(2026, 11, 29, 20, 0))
        let slots = ReminderPreview.upcoming(items: [a, b], now: date(2026, 11, 29, 21, 4), lastPromptAt: nil,
                                             promptsToday: 0, newPromptsToday: 0, pausedUntil: nil, cooldown: [:],
                                             settings: settings, calendar: vnCalendar)
        // Cụm b đáng lẽ nhắc ngay 21:04; giờ hẹn 21:10 không chặn nó, nhưng lần nhắc thường sau đó tính từ giờ hẹn.
        #expect(slots.map { $0.itemID } == [b.id, a.id])
        #expect(slots.map { $0.at } == [date(2026, 11, 29, 21, 4), date(2026, 11, 29, 21, 10)])
    }

    @Test func remindAtSurvivesSaveAndLoad() throws {
        var a = makeItem("It depends.")
        a.remindAt = date(2026, 11, 30, 15, 0)
        let data = try JSONEncoder().encode(a)
        let back = try JSONDecoder().decode(StudyItem.self, from: data)
        #expect(back.remindAt == a.remindAt)
        let plain = try JSONDecoder().decode(StudyItem.self, from: try JSONEncoder().encode(makeItem("x")))
        #expect(plain.remindAt == nil)
    }

    @Test func dailyCapacityFollowsHoursAndInterval() {
        var s = ReminderSettings()
        s.activeStartMinute = 8 * 60 + 10
        s.activeEndMinute = 23 * 60 + 45
        s.intervalMinutes = 30
        #expect(s.capacityPerDay == 32)
        s.intervalMinutes = 60
        #expect(s.capacityPerDay == 16)
        s.activeStartMinute = 20 * 60
        s.activeEndMinute = 2 * 60
        #expect(s.capacityPerDay == 6)
        s.activeEndMinute = s.activeStartMinute
        #expect(s.capacityPerDay == 0)
    }

    /// Đặt hơn 12 lần mỗi ngày thì lịch nhắc phải thật sự xếp hơn 12 lần trong một ngày.
    @Test func previewSchedulesMoreThanTwelveRemindersInADay() {
        var s = ReminderSettings()
        s.intervalMinutes = 30
        s.maxPromptsPerDay = 30
        s.activeStartMinute = 8 * 60
        s.activeEndMinute = 23 * 60
        let items = (0..<20).map { makeItem("phrase \($0)", phase: .learning, due: date(2026, 11, 29, 6)) }
        let slots = ReminderPreview.upcoming(items: items, now: date(2026, 11, 29, 8), lastPromptAt: nil, promptsToday: 0,
                                             newPromptsToday: 0, pausedUntil: nil, cooldown: [:], settings: s,
                                             calendar: vnCalendar, limit: 30)
        let today = slots.filter { vnCalendar.isDate($0.at, inSameDayAs: date(2026, 11, 29)) }
        #expect(today.count == 20)
        #expect(today.last?.at == date(2026, 11, 29, 17, 30))
    }

    @Test func oldDataWithVoiceSettingsStillLoads() throws {
        let json = #"{"voiceID":"say:Nora","speechEnabled":false,"model":"m"}"#
        let s = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
        #expect(s.model == "m")
    }
}
