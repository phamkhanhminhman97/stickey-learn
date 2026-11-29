import Testing
import Foundation
@testable import StickyLearn

@Suite("NoteParser")
struct NoteParserTests {
    @Test func parsesTheUsersRealSticky() {
        let e = NoteParser.parse(userSticky)
        #expect(e.count == 14)
        #expect(e[0].front == "take my kids to school")
        #expect(e[0].hint == nil)
        #expect(e[2].front == "on the weekend / this weekend")
        #expect(e[2].hint == "vào cuối tuần")
        #expect(e[5].front == "have my coffee")
        #expect(e[5].hint == "uống cà phê (hành động)")
        // dòng thụt vào nhưng có nghĩa riêng là một cụm riêng, không phải ví dụ
        #expect(e[6].front == "How do you take your coffee?")
        #expect(e[6].hint == "bạn uống cà phê kiểu gì (đen hay có sữa)")
        #expect(e[7].key == "i get stressed when")
        #expect(e[8].key == "it depends")
        #expect(e[8].hint == "Tuỳ (bài 43)")
        // dòng thụt vào không có nghĩa là ví dụ của dòng trên
        #expect(e[9].front == "My wife prepares breakfast.")
        #expect(e[9].examples == ["She drinks coffee with milk.", "She brings coffee to the office."])
        #expect(e[10].front == "In a while")
        #expect(e[10].hint == "là lâu rồi - 1 thời gian rồi")
        #expect(e[11].front == "You're")
        #expect(e[11].hint == "jờ rờ")
        #expect(e[12].front == "In a")
        #expect(e[13].front == "Bustling")
        #expect(e[13].hint == nil)
    }

    @Test func swapsWhenVietnameseComesFirst() {
        let e = NoteParser.parse("uống cà phê - have my coffee")
        #expect(e.count == 1)
        #expect(e[0].front == "have my coffee")
        #expect(e[0].hint == "uống cà phê")
        let f = NoteParser.parse("bài 43: It depends")
        #expect(f[0].front == "It depends")
        #expect(f[0].hint == "bài 43")
    }

    @Test func skipsVietnameseOnlyLinesAndNoise() {
        let text = ["Hôm nay học gì", "# Unit 3", "-----", "mệt quá", "", "see you later"].joined(separator: "\n")
        let e = NoteParser.parse(text)
        #expect(e.map { $0.front } == ["see you later"])
    }

    @Test func tabsAndMarkersAreHandled() {
        let e = NoteParser.parse("- [ ] take care of\tchăm sóc\n* it depends  tuỳ")
        #expect(e.count == 2)
        #expect(e[0].front == "take care of")
        #expect(e[0].hint == "chăm sóc")
        #expect(e[1].front == "it depends")
    }

    @Test func accentedEnglishWordIsNotTreatedAsVietnamese() {
        #expect(NoteParser.parse("café").count == 1)
        #expect(NoteParser.parse("naïve   ngây thơ").first?.front == "naïve")
    }

    @Test func vietnameseSentencesWithAColonAreNotSplitIntoCards() {
        #expect(NoteParser.parse("Mỗi dòng là một cụm cần nhớ: cụm tiếng Anh, cách ra, rồi nghĩa tiếng Việt.").isEmpty)
        #expect(NoteParser.parse("• Nút ở góc trên bật chế độ học: app sẽ nhắc từng cụm.").isEmpty)
    }

    @Test func decomposedVietnameseIsStillRecognised() {
        let nfd = "la\u{0300} la\u{0302}u ro\u{0302}\u{0300}i".decomposedStringWithCanonicalMapping
        #expect(TextTools.isLikelyVietnamese(nfd))
        #expect(!TextTools.isLikelyVietnamese("take my kids to school"))
    }

    @Test func keyNormalizationIgnoresCaseSpacingAndEdgePunctuation() {
        #expect(TextTools.normalizeKey("  It   Depends. ") == "it depends")
        #expect(TextTools.normalizeKey("I get stressed when ...") == "i get stressed when")
        #expect(TextTools.normalizeKey("You\u{2019}re") == "you're")
    }

    @Test func parseLineMatchesParse() {
        let r = NoteParser.parseLine("9. It depends.        Tuỳ (bài 43)")
        #expect(r?.front == "It depends.")
        #expect(r?.hint == "Tuỳ (bài 43)")
        #expect(NoteParser.parseLine("   ") == nil)
    }

    @Test func emptyAndWhitespaceTextGivesNothing() {
        #expect(NoteParser.parse("").isEmpty)
        #expect(NoteParser.parse("\n\n   \n").isEmpty)
    }
}
