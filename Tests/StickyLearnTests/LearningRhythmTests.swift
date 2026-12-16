import Testing
import Foundation
@testable import StickyLearn

/// Nhịp tuần, câu tự đặt tính vào "đã thuộc", chấm ĐÚNG/CHƯA ĐÚNG và hồ sơ học theo hồ sơ thật.
@Suite("LearningRhythm")
struct LearningRhythmTests {
    private func log(_ d: Date, _ g: Grade, _ kind: String) -> ReviewLog { ReviewLog(date: d, grade: g, kind: kind) }

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    // MARK: Nhịp tuần

    @Test func weekRunsMondayToSundayInVietnamTime() {
        var a = makeItem("It depends.", phase: .review)
        // 30/11/2026 là thứ Hai. Chủ nhật 29/11 thuộc tuần trước.
        a.log = [log(date(2026, 11, 29, 23, 30), .good, "recall"),
                 log(date(2026, 11, 30, 0, 5), .good, "recall"),
                 log(date(2026, 11, 30, 21, 0), .hard, "recall"),
                 log(date(2026, 12, 2, 9, 0), .good, "prompt"),
                 log(date(2026, 12, 2, 9, 5), .good, "sentence")]
        let now = date(2026, 12, 2, 12)
        let w = WeekStats.week(items: [a], now: now, calendar: vnCalendar)
        #expect(w.studyDays == 2)
        #expect(w.reviews == 3)
        #expect(w.typed == 2)
        #expect(w.typedRight == 1)
        #expect(w.sentences == 1)
        #expect(w.typedPercent == 50)
        let last = WeekStats.week(items: [a], now: now, weeksAgo: 1, calendar: vnCalendar)
        #expect(last.studyDays == 1)
        #expect(last.reviews == 1)
    }

    @Test func weekTextIsShortAndHonestWhenEmpty() {
        #expect(WeekStats.text(WeekStats.Week()) == "chưa ôn ngày nào")
        let w = WeekStats.Week(studyDays: 3, reviews: 21, typed: 8, typedRight: 5, sentences: 2)
        #expect(WeekStats.text(w) == "3 ngày · 21 lượt ôn · gõ đúng 63% · 2 câu tự đặt đúng")
    }

    // MARK: Câu tự đặt tính vào đã thuộc

    @Test func ownCorrectSentenceCountsTowardMastery() {
        var it = makeItem("spend time on", phase: .review, rung: 2)
        it.log = [log(date(2026, 11, 30, 21), .good, "recall"), log(date(2026, 12, 1, 21), .good, "sentence")]
        #expect(Mastery.correctDays(it, calendar: vnCalendar) == 2)
        it.log.append(log(date(2026, 12, 2, 21), .good, "recall"))
        #expect(Mastery.isMastered(it, calendar: vnCalendar))
        // Tự chấm ở thẻ cụm mới vẫn không tính.
        var selfGraded = makeItem("focus on", phase: .review)
        selfGraded.log = [log(date(2026, 11, 30, 21), .easy, "prompt"), log(date(2026, 12, 1, 21), .easy, "prompt"),
                          log(date(2026, 12, 2, 21), .easy, "prompt")]
        #expect(!Mastery.isMastered(selfGraded, calendar: vnCalendar))
    }

    // MARK: Chấm câu: ĐÚNG hay CHƯA ĐÚNG

    @Test func verdictIsBinaryAndKeepPhraseDecodes() throws {
        let fb = try decode(SentenceFeedback.self, #"{"verdict":"fix","corrected":"I spend time on my phone.","issues":[{"type":"preposition","wrong":"spend time my phone","right":"spend time on my phone","why_vi":"spend time on + danh từ"}],"keep_phrase":"spend time on","keep_vi":"dành thời gian cho","used_phrase_ok":true}"#)
        #expect(fb.keepPhrase == "spend time on")
        #expect(fb.keepVI == "dành thời gian cho")
        #expect(!fb.isRight(sentence: "I spend time my phone."))

        let good = try decode(SentenceFeedback.self, #"{"verdict":"good","keep_phrase":null}"#)
        #expect(good.isRight(sentence: "anything"))
        #expect(good.keepPhrase == nil)

        // "ok" mà bản sửa giống hệt câu và không còn lỗi: chỉ còn chuyện tự nhiên hơn, vẫn là ĐÚNG.
        let same = try decode(SentenceFeedback.self, #"{"verdict":"ok","corrected":"I like it.","issues":[]}"#)
        #expect(same.isRight(sentence: "i like it"))
        let minor = try decode(SentenceFeedback.self, #"{"verdict":"ok","corrected":"She gets up early.","issues":[{"type":"third_person_s","wrong":"get","right":"gets"}]}"#)
        #expect(!minor.isRight(sentence: "She get up early."))
    }

    @Test func selfCorrectionIsGradedAgainstTheTutorsVersion() {
        let fb = SentenceFeedback(verdict: "fix", corrected: "I spend time on my phone.")
        let original = "I spend time my phone."
        #expect(fb.retry(typed: "I spend time on my phone", original: original) == .correct)
        #expect(fb.retry(typed: "i spend time my phone", original: original) == .unchanged)
        #expect(fb.retry(typed: "I spend time on phone.", original: original) == .close)
        #expect(fb.retry(typed: "I like my phone a lot.", original: original) == .wrong)
        #expect(SentenceFeedback(verdict: "fix").retry(typed: "anything new", original: original) == .wrong)
    }

    // MARK: Hồ sơ học

    @Test func untouchedOldProfileMovesToTheNewOneButEditedProfileStays() throws {
        let old = Settings.legacyProfiles[0]
        let json = try JSONEncoder().encode(["profile": old])
        let migrated = try JSONDecoder().decode(Settings.self, from: json)
        #expect(migrated.profile == Settings.defaultProfile)
        #expect(migrated.profile.contains("CỤM ĐÓNG GÓI"))

        let edited = try JSONEncoder().encode(["profile": "Tôi tự viết hồ sơ riêng."])
        #expect(try JSONDecoder().decode(Settings.self, from: edited).profile == "Tôi tự viết hồ sơ riêng.")
        #expect(Settings.defaultProfile != old)
    }

    @Test func profileCarriesTheRealErrorPatterns() {
        let p = Settings.defaultProfile
        for needle in ["-s ngôi ba", "giới từ", "There is/are", "ĐÚNG hay CHƯA ĐÚNG", "hai công tắc"] {
            #expect(p.contains(needle), "thiếu: \(needle)")
        }
    }
}
