import Testing
import Foundation
@testable import StickyLearn

@Suite("ReminderPolicy")
struct ReminderPolicyTests {
    let settings = ReminderSettings()

    func context(_ now: Date = date(2026, 11, 29, 21, 0)) -> ReminderContext {
        ReminderContext(now: now, lastPromptAt: now.addingTimeInterval(-3600), promptsToday: 1, pausedUntil: nil,
                        idleSeconds: 10, activeForSeconds: 900, screenLocked: false, cardVisible: false, hasCandidate: true)
    }

    func decide(_ c: ReminderContext, _ s: ReminderSettings? = nil) -> ReminderDecision {
        ReminderPolicy.decide(c, s ?? settings, calendar: vnCalendar)
    }

    @Test func showsWhenEverythingIsFine() {
        #expect(decide(context()) == .show)
    }

    @Test func quietAfterTheHealthCeiling() {
        #expect(decide(context(date(2026, 11, 29, 22, 44))) == .show)
        #expect(decide(context(date(2026, 11, 29, 22, 45))) == .wait("ngoài giờ nhắc"))
        #expect(decide(context(date(2026, 11, 29, 5, 59))) == .wait("ngoài giờ nhắc"))
    }

    @Test func windowThatCrossesMidnight() {
        var s = settings
        s.activeStartMinute = 20 * 60
        s.activeEndMinute = 2 * 60
        #expect(decide(context(date(2026, 11, 29, 23, 30)), s) == .show)
        #expect(decide(context(date(2026, 11, 30, 1, 30)), s) == .show)
        #expect(decide(context(date(2026, 11, 30, 12, 0)), s) == .wait("ngoài giờ nhắc"))
    }

    @Test func respectsPauseDisabledLockAndVisibleCard() {
        var c = context()
        c.pausedUntil = c.now.addingTimeInterval(60)
        #expect(decide(c) == .wait("đang tạm dừng"))
        c.pausedUntil = c.now.addingTimeInterval(-60)
        #expect(decide(c) == .show)
        var off = settings
        off.enabled = false
        #expect(decide(context(), off) == .wait("đã tắt nhắc"))
        var locked = context()
        locked.screenLocked = true
        #expect(decide(locked) == .wait("màn hình đang khoá"))
        var visible = context()
        visible.cardVisible = true
        #expect(decide(visible) == .wait("đang có thẻ trên màn hình"))
    }

    @Test func dailyCapAndIntervalAndNothingToShow() {
        var c = context()
        c.promptsToday = settings.maxPromptsPerDay
        #expect(decide(c) == .wait("đủ số lần hôm nay"))
        var soon = context()
        soon.lastPromptAt = soon.now.addingTimeInterval(-600)
        #expect(decide(soon) == .wait("chưa tới giờ nhắc kế"))
        var none = context()
        none.hasCandidate = false
        #expect(decide(none) == .wait("chưa có thẻ đến hạn"))
        var first = context()
        first.lastPromptAt = nil
        #expect(decide(first) == .show)
    }

    @Test func doesNotInterruptTypingAwayOrJustBack() {
        var typing = context()
        typing.idleSeconds = 0.5
        #expect(decide(typing) == .wait("đang thao tác"))
        var away = context()
        away.idleSeconds = 6 * 60
        #expect(decide(away) == .wait("bạn đang vắng máy"))
        var back = context()
        back.activeForSeconds = 30
        #expect(decide(back) == .wait("bạn vừa quay lại máy"))
    }

    @Test func earliestNextFollowsTheInterval() {
        let now = date(2026, 11, 29, 21, 0)
        #expect(ReminderPolicy.earliestNext(lastPromptAt: nil, now: now, settings) == now)
        let last = now.addingTimeInterval(-600)
        #expect(ReminderPolicy.earliestNext(lastPromptAt: last, now: now, settings) == last.addingTimeInterval(45 * 60))
    }
}
