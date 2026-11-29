import Testing
import Foundation
@testable import StickyLearn

@Suite("Scheduler")
struct SchedulerTests {
    let now = date(2026, 11, 29, 21, 30)

    func apply(_ g: Grade, _ s: SRSState, early: Bool = false) -> SRSState {
        Scheduler.apply(g, to: s, now: now, early: early, calendar: vnCalendar)
    }

    @Test func newCardGoodGraduatesToTomorrowMorning() {
        let s = apply(.good, SRSState(now: now))
        #expect(s.phase == .review)
        #expect(s.rung == 0)
        #expect(s.due == date(2026, 11, 30, 6, 0))
        #expect(s.reps == 1)
    }

    @Test func dueTimeIsTheStartOfTheReminderWindowNotMidnight() {
        // Chấm "Nhớ" lúc 19:30 thì thẻ không được đến hạn lúc 00:00 (app đang im lặng), mà vào 06:00 sáng mai.
        let s = apply(.good, SRSState(now: date(2026, 11, 29, 19, 30)))
        #expect(s.due == date(2026, 11, 30, 6, 0))
        #expect(ReminderPolicy.isWithinActiveHours(s.due, ReminderSettings(), vnCalendar))
        var cfg = SchedulerConfig()
        cfg.dueMinuteOfDay = 7 * 60 + 30
        let custom = Scheduler.apply(.good, to: SRSState(now: now), now: now, config: cfg, calendar: vnCalendar)
        #expect(custom.due == date(2026, 11, 30, 7, 30))
    }

    @Test func newCardEasyJumpsToThreeDays() {
        let s = apply(.easy, SRSState(now: now))
        #expect(s.rung == 1)
        #expect(s.due == date(2026, 12, 2, 6, 0))
    }

    @Test func newCardAgainComesBackInTenMinutes() {
        let s = apply(.again, SRSState(now: now))
        #expect(s.phase == .learning)
        #expect(s.due == now.addingTimeInterval(600))
        #expect(s.lapses == 0)
    }

    @Test func reviewGoodClimbsTheLadderAndStopsAtTheTop() {
        var s = SRSState(now: now)
        s.phase = .review
        s.rung = 2
        let up = apply(.good, s)
        #expect(up.rung == 3)
        #expect(up.due == date(2026, 12, 13, 6, 0))
        s.rung = 6
        #expect(apply(.good, s).rung == 6)
        #expect(apply(.easy, s).rung == 6)
    }

    @Test func forgettingDropsTwoRungsThenRelearns() {
        var s = SRSState(now: now)
        s.phase = .review
        s.rung = 3
        let lapse = apply(.again, s)
        #expect(lapse.phase == .relearning)
        #expect(lapse.rung == 1)
        #expect(lapse.lapses == 1)
        #expect(lapse.due == now.addingTimeInterval(600))
        let back = apply(.good, lapse)
        #expect(back.phase == .review)
        #expect(back.due == date(2026, 12, 2, 6, 0))
    }

    @Test func hardKeepsTheRungButComesBackSooner() {
        var s = SRSState(now: now)
        s.phase = .review
        s.rung = 3
        let h = apply(.hard, s)
        #expect(h.rung == 3)
        #expect(h.due == date(2026, 12, 6, 6, 0))
    }

    @Test func earlyReviewDoesNotMoveTheScheduleExceptWhenForgotten() {
        var s = SRSState(now: now)
        s.phase = .review
        s.rung = 3
        s.due = date(2026, 12, 20)
        let ok = apply(.good, s, early: true)
        #expect(ok.rung == 3)
        #expect(ok.due == date(2026, 12, 20))
        #expect(ok.reps == s.reps + 1)
        #expect(apply(.again, s, early: true).phase == .relearning)
    }

    @Test func pickNextPrefersRelearningThenOverdueThenNew() {
        let relearn = makeItem("a", phase: .relearning, due: now.addingTimeInterval(-60))
        let overdue = makeItem("b", phase: .review, due: date(2026, 11, 27))
        let lessOverdue = makeItem("c", phase: .review, due: date(2026, 11, 29))
        let fresh = makeItem("d")
        let all = [fresh, lessOverdue, overdue, relearn]
        #expect(Scheduler.pickNext(items: all, now: now, newBudget: 3)?.front == "a")
        #expect(Scheduler.pickNext(items: [fresh, lessOverdue, overdue], now: now, newBudget: 3)?.front == "b")
        #expect(Scheduler.pickNext(items: [fresh], now: now, newBudget: 3)?.front == "d")
    }

    @Test func newCardsRespectBudgetAndSettleTime() {
        let fresh = makeItem("d", created: now.addingTimeInterval(-30))
        #expect(Scheduler.pickNext(items: [fresh], now: now, newBudget: 3) == nil)
        let settled = makeItem("e", created: now.addingTimeInterval(-600))
        #expect(Scheduler.pickNext(items: [settled], now: now, newBudget: 0) == nil)
        #expect(Scheduler.pickNext(items: [settled], now: now, newBudget: 1)?.front == "e")
    }

    @Test func cooldownSuspendedAndInactiveAreSkipped() {
        let a = makeItem("a", phase: .review, due: date(2026, 11, 27))
        var b = makeItem("b", phase: .review, due: date(2026, 11, 28))
        var c = makeItem("c", phase: .review, due: date(2026, 11, 28))
        b.suspended = true
        c.active = false
        let cool = [a.id.uuidString: now.addingTimeInterval(900)]
        #expect(Scheduler.pickNext(items: [a, b, c], now: now, newBudget: 0, cooldown: cool) == nil)
        #expect(Scheduler.pickNext(items: [a, b, c], now: now, newBudget: 0)?.front == "a")
    }

    @Test func studyAheadPicksTheSoonestNotDueCard() {
        let later = makeItem("later", phase: .review, due: date(2026, 12, 20))
        let sooner = makeItem("sooner", phase: .review, due: date(2026, 12, 2))
        #expect(Scheduler.pickNext(items: [later, sooner], now: now, newBudget: 0) == nil)
        #expect(Scheduler.pickNext(items: [later, sooner], now: now, newBudget: 0, includeNotDue: true)?.front == "sooner")
    }

    @Test func countsSplitDueFreshAndLearned() {
        let items = [
            makeItem("a"),
            makeItem("b", phase: .review, due: date(2026, 11, 28)),
            makeItem("c", phase: .review, due: date(2026, 12, 20)),
        ]
        let c = Scheduler.counts(items: items, now: now)
        #expect(c == Scheduler.Counts(due: 1, fresh: 1, learned: 2, total: 3))
    }
}
