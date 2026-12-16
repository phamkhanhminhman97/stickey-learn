import Foundation

/// Thẻ Việt → Anh: so cụm người học gõ với cụm cần nhớ và tự chấm.
/// Đúng hết → Nhớ; chỉ sai chữ nhỏ (thiếu -s, mạo từ, giới từ, gõ nhầm một chữ cái) → Khó; còn lại → Quên.
enum AnswerCheck {
    enum Verdict: Equatable { case correct, close, wrong }

    struct Token: Equatable {
        var text: String
        /// Ở dòng người học gõ: chữ thừa hoặc sai. Ở dòng đáp án: chữ bị thiếu hoặc gõ sai.
        var wrong: Bool
        /// Lỗi chữ nhỏ: mạo từ, giới từ, -s, 's, n't... (chỗ tai hay rụng nhất).
        var small = false
    }

    struct Result: Equatable {
        var verdict: Verdict
        var typed: [Token]
        var target: [Token]

        var grade: Grade {
            switch verdict {
            case .correct: return .good
            case .close: return .hard
            case .wrong: return .again
            }
        }
    }

    /// Thiếu, thừa hay nhầm giữa các chữ này chỉ tính là gần đúng.
    static let smallWords: Set<String> = [
        "a", "an", "the", "to", "in", "on", "at", "for", "of", "with", "from", "by", "about", "into",
        "is", "are", "am", "was", "were", "be", "do", "does", "did", "has", "have", "my", "your", "his", "her",
    ]

    private static let contractions: [(String, String)] = [
        ("can't", "can not"), ("won't", "will not"), ("n't", " not"), ("'m", " am"), ("'re", " are"),
        ("'ll", " will"), ("'ve", " have"), ("'d", " would"), ("'s", " is"),
    ]

    static func key(_ word: String) -> String {
        var w = word.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").replacingOccurrences(of: "\u{2018}", with: "'")
        w = w.trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:\"()[]{}\u{2026}-\u{2013}\u{2014}"))
        return w
    }

    /// Tách thành chữ, bỏ những mẩu chỉ có dấu câu (ví dụ "..." cuối "I get stressed when ...").
    static func words(_ s: String) -> [String] {
        s.split(whereSeparator: { $0.isWhitespace }).map(String.init).filter { !key($0).isEmpty }
    }

    private static func expanded(_ s: String) -> String {
        var t = words(s).map(key).joined(separator: " ")
        for (short, long) in contractions { t = t.replacingOccurrences(of: short, with: long) }
        return TextTools.collapseSpaces(t)
    }

    /// Cụm có nhiều cách ghi cách nhau bằng " / " ("on the weekend / this weekend"): gõ đúng một cách là đủ.
    static func alternatives(_ target: String) -> [String] {
        let parts = target.components(separatedBy: " / ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !words($0).isEmpty }
        return parts.isEmpty ? [target] : parts
    }

    /// Đáp án của thẻ gõ cụm: cụm người học ghi trong ghi chú. Thẻ AI ghi khác đi (đổi thì, sửa lỗi) thì gõ theo thẻ cũng đúng.
    /// Chưa gõ gì thì chỉ đưa cụm trong ghi chú, để kết quả hiện lại đúng chữ người học ghi.
    static func target(front: String, cardPhrase: String?, typed: String) -> String {
        guard let p = cardPhrase?.trimmingCharacters(in: .whitespaces), !p.isEmpty, !words(typed).isEmpty,
              TextTools.normalizeKey(p) != TextTools.normalizeKey(front) else { return front }
        return front + " / " + p
    }

    static func check(typed: String, target: String) -> Result {
        let results = alternatives(target).map { checkOne(typed: typed, target: $0) }
        return results.min { rank($0) < rank($1) } ?? checkOne(typed: typed, target: target)
    }

    private static func rank(_ r: Result) -> (Int, Int) {
        let v: Int
        switch r.verdict {
        case .correct: v = 0
        case .close: v = 1
        case .wrong: v = 2
        }
        return (v, r.typed.filter(\.wrong).count + r.target.filter(\.wrong).count)
    }

    private static func checkOne(typed: String, target: String) -> Result {
        let t = words(target), u = words(typed)
        if u.isEmpty { return Result(verdict: .wrong, typed: [], target: t.map { Token(text: $0, wrong: true) }) }
        if expanded(typed) == expanded(target) {
            return Result(verdict: .correct, typed: u.map { Token(text: $0, wrong: false) }, target: t.map { Token(text: $0, wrong: false) })
        }

        let tk = t.map(key), uk = u.map(key)
        // Bảng LCS trên từng chữ để biết chữ nào khớp, chữ nào thiếu, chữ nào thừa.
        var dp = Array(repeating: Array(repeating: 0, count: uk.count + 1), count: tk.count + 1)
        for i in stride(from: tk.count - 1, through: 0, by: -1) {
            for j in stride(from: uk.count - 1, through: 0, by: -1) {
                dp[i][j] = tk[i] == uk[j] ? dp[i + 1][j + 1] + 1 : max(dp[i + 1][j], dp[i][j + 1])
            }
        }
        var tWrong = Array(repeating: false, count: t.count), uWrong = Array(repeating: false, count: u.count)
        var tSmall = tWrong, uSmall = uWrong
        var small = 0, big = 0
        var missing: [Int] = [], extra: [Int] = []

        func flush() {
            // Một chữ thiếu đứng cạnh một chữ thừa là một chữ gõ sai (take → takes).
            let pairs = min(missing.count, extra.count)
            for k in 0..<pairs {
                if isSmallSwap(tk[missing[k]], uk[extra[k]]) {
                    small += 1
                    tSmall[missing[k]] = true
                    uSmall[extra[k]] = true
                } else { big += 1 }
            }
            for k in pairs..<missing.count {
                if smallWords.contains(tk[missing[k]]) { small += 1; tSmall[missing[k]] = true } else { big += 1 }
            }
            for k in pairs..<extra.count {
                if smallWords.contains(uk[extra[k]]) { small += 1; uSmall[extra[k]] = true } else { big += 1 }
            }
            missing.removeAll()
            extra.removeAll()
        }

        var i = 0, j = 0
        while i < tk.count || j < uk.count {
            if i < tk.count, j < uk.count, tk[i] == uk[j] {
                flush()
                i += 1; j += 1
            } else if j < uk.count, i == tk.count || dp[i][j + 1] >= dp[i + 1][j] {
                uWrong[j] = true; extra.append(j); j += 1
            } else {
                tWrong[i] = true; missing.append(i); i += 1
            }
        }
        flush()

        let verdict: Verdict = big == 0 && small > 0 && small <= 2 ? .close : (big == 0 && small == 0 ? .correct : .wrong)
        return Result(verdict: verdict,
                      typed: u.indices.map { Token(text: u[$0], wrong: uWrong[$0], small: uSmall[$0]) },
                      target: t.indices.map { Token(text: t[$0], wrong: tWrong[$0], small: tSmall[$0]) })
    }

    private static func isSmallSwap(_ a: String, _ b: String) -> Bool {
        if smallWords.contains(a) && smallWords.contains(b) { return true }
        if a.hasPrefix(b) || b.hasPrefix(a) { return abs(a.count - b.count) <= 2 }
        return levenshtein(a, b) <= (min(a.count, b.count) >= 5 ? 2 : 1)
    }

    static func levenshtein(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + Array(repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return prev[y.count]
    }

    /// Câu ví dụ có chỗ trống thay cho cụm, làm ngữ cảnh khi hỏi (nghĩa tiếng Việt có thể ứng với nhiều cách nói).
    static func cloze(sentence: String, phrase: String) -> String? {
        for alt in alternatives(phrase) {
            let core = words(alt).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ".,!?;:\u{2026}"))
            guard !core.isEmpty, let r = sentence.range(of: core, options: [.caseInsensitive]) else { continue }
            return sentence.replacingCharacters(in: r, with: "____")
        }
        return nil
    }
}
