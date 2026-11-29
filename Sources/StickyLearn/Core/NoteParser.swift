import Foundation

/// Một dòng học tách ra từ ghi chú.
struct ParsedEntry: Equatable {
    var front: String
    var hint: String?
    var examples: [String]
    var lineIndex: Int
    var key: String { TextTools.normalizeKey(front) }
}

/// Biến chữ trong sticky thành danh sách cụm cần học.
/// Quy ước theo cách người dùng đang ghi: "cụm tiếng Anh <khoảng trắng dài / tab / - / :> nghĩa hoặc ghi chú".
/// Dòng thụt vào không có nghĩa riêng là ví dụ của dòng trên; dòng chỉ có tiếng Việt bị bỏ qua.
enum NoteParser {
    private static let markerPattern = #"^(?:\d{1,3}\s*[.)]\s+|[-•*·▪→]\s+|\[[ xX]\]\s+|[☐☑✓✔]\s*)+"#
    private static let separatorPatterns = [#"\t+| {2,}"#, #" [-–—=→] "#, #" -> "#, #":\s"#]

    static func parse(_ text: String) -> [ParsedEntry] {
        var out: [ParsedEntry] = []
        var topIndent = 0
        var hasTop = false
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for (i, raw) in normalized.components(separatedBy: "\n").enumerated() {
            let (indent, rest) = splitIndent(raw)
            let body = stripMarker(rest)
            if body.isEmpty || isNoise(body) { continue }
            var (front, hint) = splitFrontHint(body)
            if let h = hint, TextTools.vnScore(front) > TextTools.vnScore(h), TextTools.asciiLetterCount(h) > 0 {
                (front, hint) = (h, front)
            }
            if TextTools.isLikelyVietnamese(front) { continue }
            if TextTools.asciiLetterCount(front) < 2 || front.count > 200 { continue }

            let isChild = hasTop && indent >= topIndent + 2
            if isChild && hint == nil, var last = out.popLast() {
                last.examples.append(front)
                out.append(last)
                continue
            }
            if !isChild { topIndent = indent; hasTop = true }
            out.append(ParsedEntry(front: front, hint: hint, examples: [], lineIndex: i))
        }
        return out
    }

    /// Phân tích đúng một dòng (dùng khi người dùng đặt con trỏ ở một dòng và bấm giải thích).
    static func parseLine(_ line: String) -> (front: String, hint: String?)? {
        let (_, rest) = splitIndent(line)
        let body = stripMarker(rest)
        if body.isEmpty || isNoise(body) { return nil }
        var (front, hint) = splitFrontHint(body)
        if let h = hint, TextTools.vnScore(front) > TextTools.vnScore(h), TextTools.asciiLetterCount(h) > 0 {
            (front, hint) = (h, front)
        }
        return (front, hint)
    }

    static func splitIndent(_ raw: String) -> (Int, String) {
        var indent = 0
        var idx = raw.startIndex
        while idx < raw.endIndex, raw[idx] == " " || raw[idx] == "\t" {
            indent += raw[idx] == "\t" ? 4 : 1
            idx = raw.index(after: idx)
        }
        let rest = String(raw[idx...]).trimmingCharacters(in: .whitespaces)
        return (indent, rest)
    }

    static func stripMarker(_ s: String) -> String {
        guard let r = s.range(of: markerPattern, options: .regularExpression) else { return s }
        return String(s[r.upperBound...]).trimmingCharacters(in: .whitespaces)
    }

    static func isNoise(_ s: String) -> Bool {
        if s.hasPrefix("# ") || s.hasPrefix("## ") || s.hasPrefix("//") { return true }
        return !s.contains { $0.isLetter || $0.isNumber }
    }

    static func splitFrontHint(_ body: String) -> (String, String?) {
        var best: Range<String.Index>?
        for p in separatorPatterns {
            guard let r = body.range(of: p, options: .regularExpression), r.lowerBound > body.startIndex else { continue }
            if best == nil || r.lowerBound < best!.lowerBound { best = r }
        }
        guard let r = best else { return (TextTools.collapseSpaces(body), nil) }
        let left = body[..<r.lowerBound].trimmingCharacters(in: .whitespaces)
        let right = body[r.upperBound...].trimmingCharacters(in: .whitespaces)
        if left.isEmpty { return (TextTools.collapseSpaces(right), nil) }
        return (TextTools.collapseSpaces(left), right.isEmpty ? nil : TextTools.collapseSpaces(right))
    }
}
