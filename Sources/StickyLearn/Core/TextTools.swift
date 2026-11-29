import Foundation

/// Hàm xử lý chữ dùng chung cho parser và giao diện.
enum TextTools {
    private static let vnLetters = "àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ"
    private static let vnSet: Set<Character> = {
        var s = Set<Character>()
        for ch in vnLetters {
            s.insert(ch)
            s.insert(Character(String(ch).uppercased()))
        }
        return s
    }()

    /// Chữ cái tiếng Việt "mạnh": ngoài bảng Latin-1 (ă, đ, ơ, ư, ạ, ả, ấ…), không gặp trong tiếng Anh.
    static func strongVietnameseCount(_ s: String) -> Int {
        s.precomposedStringWithCanonicalMapping.reduce(0) { n, ch in
            guard vnSet.contains(ch), let v = ch.unicodeScalars.first?.value else { return n }
            return v > 0xFF ? n + 1 : n
        }
    }

    /// Chữ có dấu nằm trong Latin-1 (à, é, ê, ô…): cũng gặp ở café, résumé nên chỉ tính là tín hiệu yếu.
    static func weakVietnameseCount(_ s: String) -> Int {
        s.precomposedStringWithCanonicalMapping.reduce(0) { n, ch in
            guard vnSet.contains(ch), let v = ch.unicodeScalars.first?.value else { return n }
            return v <= 0xFF ? n + 1 : n
        }
    }

    static func vnScore(_ s: String) -> Int {
        strongVietnameseCount(s) * 2 + weakVietnameseCount(s)
    }

    static func isLikelyVietnamese(_ s: String) -> Bool {
        strongVietnameseCount(s) >= 1 || weakVietnameseCount(s) >= 2
    }

    static func asciiLetterCount(_ s: String) -> Int {
        s.reduce(0) { $1.isASCII && $1.isLetter ? $0 + 1 : $0 }
    }

    static func collapseSpaces(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Khoá so khớp một cụm: chữ thường, gộp khoảng trắng, bỏ dấu câu ở hai đầu, đổi nháy cong thành nháy thẳng.
    static func normalizeKey(_ s: String) -> String {
        var t = s.precomposedStringWithCanonicalMapping.lowercased()
        t = t.replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "\u{2018}", with: "'")
            .replacingOccurrences(of: "\u{201C}", with: "\"")
            .replacingOccurrences(of: "\u{201D}", with: "\"")
        t = collapseSpaces(t)
        let trim = CharacterSet(charactersIn: ".,;:!?\"()[]{}\u{2026}-\u{2013}\u{2014} ")
        while let f = t.unicodeScalars.first, trim.contains(f) { t.removeFirst() }
        while let l = t.unicodeScalars.last, trim.contains(l) { t.removeLast() }
        return t
    }
}
