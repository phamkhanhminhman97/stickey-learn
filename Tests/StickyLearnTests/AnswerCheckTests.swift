import Testing
import Foundation
@testable import StickyLearn

@Suite("AnswerCheck")
struct AnswerCheckTests {
    private func verdict(_ typed: String, _ target: String) -> AnswerCheck.Verdict {
        AnswerCheck.check(typed: typed, target: target).verdict
    }

    @Test func caseAndPunctuationDoNotMatter() {
        #expect(verdict("it depends", "It depends.") == .correct)
        #expect(verdict("I get stressed when", "I get stressed when ...") == .correct)
        #expect(verdict("I am fine", "I'm fine") == .correct)
        #expect(verdict("I don\u{2019}t know", "I don't know") == .correct)
    }

    @Test func smallSlipsAreCloseAndMarked() {
        let r = AnswerCheck.check(typed: "take my kid to school", target: "take my kids to school")
        #expect(r.verdict == .close)
        #expect(r.grade == .hard)
        #expect(r.target.filter { $0.wrong }.map { $0.text } == ["kids"])
        #expect(r.typed.filter { $0.wrong }.map { $0.text } == ["kid"])
        #expect(verdict("go to supermarket", "go to the supermarket") == .close)
        #expect(verdict("My wife take them to school", "My wife takes them to school") == .close)
        #expect(verdict("in a whlie", "in a while") == .close)
    }

    @Test func otherAnswersAreWrong() {
        #expect(verdict("pick my kids up", "take my kids to school") == .wrong)
        #expect(verdict("for a long time", "in a while") == .wrong)
        // ba lỗi nhỏ trở lên không còn là "gần đúng"
        #expect(verdict("take kid to the school", "take my kids to school") == .wrong)
        #expect(AnswerCheck.check(typed: "pick up", target: "take my kids to school").grade == .again)
    }

    @Test func emptyAnswerMeansNotRemembered() {
        let r = AnswerCheck.check(typed: "   ", target: "in a while")
        #expect(r.verdict == .wrong)
        #expect(r.typed.isEmpty)
        #expect(r.target.allSatisfy { $0.wrong })
    }

    @Test func anyAlternativeSeparatedBySlashIsAccepted() {
        #expect(verdict("this weekend", "on the weekend / this weekend") == .correct)
        #expect(verdict("on weekend", "on the weekend / this weekend") == .close)
    }

    @Test func clozeBlanksThePhraseInTheExample() {
        #expect(AnswerCheck.cloze(sentence: "Do you go to work by motorbike? It depends on the weather.", phrase: "It depends.")
                == "Do you go to work by motorbike? ____ on the weather.")
        #expect(AnswerCheck.cloze(sentence: "I take my kids to school every morning.", phrase: "take my kids to school")
                == "I ____ every morning.")
        #expect(AnswerCheck.cloze(sentence: "My wife takes them to school.", phrase: "take my kids to school") == nil)
    }
}
