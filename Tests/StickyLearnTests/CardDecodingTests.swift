import Testing
import Foundation
@testable import StickyLearn

@Suite("Card decoding")
struct CardDecodingTests {
    func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    @Test func toleratesLooseShapesFromTheModel() throws {
        let json = #"{"phrase":"in a while","meaning_vi":"lâu rồi","usage":"Dùng với haven't","examples":["I haven't seen him in a while.",{"en":"Long time no see.","vi":"Lâu quá không gặp."}],"mistakes":[{"wrong":"x"},{"wrong":"a","right":"b","why_vi":"c"}],"sound":{},"quick":{"prompt_vi":"Đặt câu"},"junk":123}"#
        let c = try decode(Card.self, json)
        #expect(c.usage == ["Dùng với haven't"])
        #expect(c.examples == [Card.Example(en: "I haven't seen him in a while."), Card.Example(en: "Long time no see.", vi: "Lâu quá không gặp.")])
        #expect(c.mistakes == [Card.Mistake(wrong: "a", right: "b", whyVI: "c")])
        #expect(c.sound == nil)
        #expect(c.quick == Card.Quick(promptVI: "Đặt câu"))
        #expect(c.isUsable)
    }

    @Test func numericSoundCodeAndNullsAreAccepted() throws {
        let c = try decode(Card.self, #"{"phrase":"you're","meaning_vi":"bạn là","sound":{"ipa":"/jɔː/","heard_as":"jờ","code":1},"caveat":null,"pattern":null}"#)
        #expect(c.sound?.code == "1")
        #expect(c.sound?.heardAs == "jờ")
        #expect(c.caveat == nil)
        #expect(c.pattern == nil)
    }

    @Test func emptyObjectIsNotUsable() throws {
        #expect(try decode(Card.self, "{}").isUsable == false)
    }

    @Test func gradeSuggestionFollowsPhraseUseBeforeGrammar() {
        #expect(SentenceFeedback(verdict: "good", usedPhraseOK: true).suggestedGrade == .good)
        #expect(SentenceFeedback(verdict: "ok", usedPhraseOK: true).suggestedGrade == .good)
        #expect(SentenceFeedback(verdict: "fix", usedPhraseOK: true).suggestedGrade == .hard)
        #expect(SentenceFeedback(verdict: "good", usedPhraseOK: false).suggestedGrade == .again)
    }

    @Test func feedbackToleratesMissingFields() throws {
        let fb = try decode(SentenceFeedback.self, #"{"verdict":"FIX","issues":[{"type":"article"},{"wrong":"a"}]}"#)
        #expect(fb.verdict == "fix")
        #expect(fb.issues.map { $0.type } == ["article", "other"])
        #expect(fb.corrected == nil)
    }

    @Test func extractsTheJSONObjectFromChattyReplies() {
        let fence = "```"
        let wrapped = "Sure!\n" + fence + "json\n{\"a\": 1}\n" + fence + "\nHope this helps."
        #expect(String(data: JSONExtract.object(from: wrapped)!, encoding: .utf8) == "{\"a\": 1}")
        #expect(String(data: JSONExtract.object(from: "Intro {\"a\": {\"b\": 2}} outro")!, encoding: .utf8) == "{\"a\": {\"b\": 2}}")
        #expect(JSONExtract.object(from: "no json here") == nil)
    }

    @Test func coachAdviceDecodes() throws {
        let a = try decode(CoachAdvice.self, #"{"summary_vi":"Mới có ít dữ liệu.","focus":[{"title_vi":"Mạo từ","why_vi":"article x3","action_vi":"Đặt 1 câu"}],"dialogue":[{"speaker":"A","text":"Hi!"},{"text":"Hello"}]}"#)
        #expect(a.focus.count == 1)
        #expect(a.dialogue.map { $0.speaker } == ["A", "A"])
    }

    @Test func promptsMentionTheLearnerAndTheRequiredKeys() {
        let sys = Prompts.system(profile: "PROFILE-X", slips: [("article", 3), ("plural_s", 1)])
        #expect(sys.contains("PROFILE-X"))
        #expect(sys.contains("article x3, plural_s x1"))
        let card = Prompts.card(front: "In a", hint: "in nờ", examples: ["in a while"])
        for key in ["meaning_vi", "usage", "examples", "mistakes", "sound", "quick", "caveat"] {
            #expect(card.contains("\"\(key)\""))
        }
        #expect(card.contains("in nờ"))
        #expect(Prompts.slipsLine([]) == nil)
    }
}
