import Testing
import Foundation
@testable import StickyLearn

@Suite("StudyPlan")
struct StudyPlanTests {
    private func log(_ d: Date, _ g: Grade, _ kind: String) -> ReviewLog { ReviewLog(date: d, grade: g, kind: kind) }

    private func cardWith(_ examples: [String]) -> Card {
        Card(phrase: "take my kids to school", meaningVI: "đưa con đi học", examples: examples.map { Card.Example(en: $0) })
    }

    @Test func masteredNeedsThreeCheckedCorrectDays() {
        var it = makeItem("take my kids to school", phase: .review, rung: 2)
        it.log = [log(date(2026, 11, 29, 21), .good, "recall"), log(date(2026, 11, 30, 7), .easy, "recall")]
        #expect(Mastery.correctDays(it, calendar: vnCalendar) == 2)
        #expect(!Mastery.isMastered(it, calendar: vnCalendar))
        it.log.append(log(date(2026, 12, 3, 7), .easy, "recall"))
        #expect(Mastery.isMastered(it, calendar: vnCalendar))
    }

    @Test func sameDaySelfGradedOrHardAnswersDoNotCount() {
        var it = makeItem("in a while", phase: .review)
        it.log = [
            log(date(2026, 11, 29, 9), .good, "recall"), log(date(2026, 11, 29, 21), .good, "recall"),
            log(date(2026, 11, 30, 9), .easy, "prompt"), log(date(2026, 12, 1, 9), .hard, "recall"),
        ]
        #expect(Mastery.correctDays(it, calendar: vnCalendar) == 1)
    }

    @Test func forgottenAgainMeansActiveAgain() {
        var it = makeItem("It depends.", phase: .relearning)
        it.log = [log(date(2026, 11, 29, 9), .good, "recall"), log(date(2026, 11, 30, 9), .good, "recall"),
                  log(date(2026, 12, 1, 9), .good, "recall")]
        #expect(!Mastery.isMastered(it, calendar: vnCalendar))
        let fresh = makeItem("bustling")
        #expect(Mastery.activeCount([it, fresh], calendar: vnCalendar) == 1)
    }

    @Test func modeFollowsTheStateOfThePhrase() {
        let fresh = makeItem("bustling")
        #expect(StudyMode.choose(fresh) == .learn)

        var it = makeItem("take my kids to school", hint: "đưa con đi học", phase: .review, rung: 1)
        it.card = cardWith(["I take my kids to school.", "My wife takes them to school."])
        it.log = [log(date(2026, 11, 29, 21), .good, "recall")]
        #expect(StudyMode.choose(it) == .recall)

        var learning = it
        learning.srs.phase = .learning
        #expect(StudyMode.choose(learning) == .recall)

        let noMeaning = makeItem("cut down on", phase: .learning)
        #expect(StudyMode.choose(noMeaning) == .ask)
    }
}
