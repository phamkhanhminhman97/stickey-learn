import Foundation

/// Một dòng của bảng Sổ lỗi trong NHAT-KY.md.
struct ErrorEntry: Equatable {
    var title: String
    /// Dạng đúng, ví dụ "talked about", "there is/are", "decided to + V".
    var correct: [String]
    var check7: Date?
    var check14: Date?
    /// Còn ít nhất một lần kiểm chưa làm.
    var pending: Bool
}

/// Đọc bảng Sổ lỗi của NHAT-KY.md trong thư mục học english. App chỉ đọc, không bao giờ sửa file này.
/// Lỗi đang chờ kiểm thì không được ôn trước (HOC.md mục 4.4), nên thẻ trùng dạng đúng tạm không được nhắc.
enum ErrorLog {
    static let envKey = "STICKYLEARN_STUDY_DIR"
    static let fileName = "NHAT-KY.md"

    static var defaultFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents/minhman-workspace/study/self/english", isDirectory: true)
    }

    /// Thư mục english: biến môi trường (chạy thử trên bản chép) → cài đặt ("" = không dùng) → thư mục mặc định nếu có.
    static func folder(setting: String?, environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        if let e = environment[envKey], !e.isEmpty { return URL(fileURLWithPath: e, isDirectory: true) }
        if let s = setting { return s.isEmpty ? nil : URL(fileURLWithPath: s, isDirectory: true) }
        return FileManager.default.fileExists(atPath: defaultFolder.path) ? defaultFolder : nil
    }

    /// Các dòng của bảng dưới tiêu đề "### Sổ lỗi". Ô kiểm có "~dd/MM" hoặc trống là chưa kiểm.
    static func parse(_ log: String, now: Date, calendar: Calendar) -> [ErrorEntry] {
        let lines = log.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { $0.hasPrefix("### Sổ lỗi") }) else { return [] }
        var section: [String] = []
        for l in lines[(start + 1)...] {
            if l.hasPrefix("#") { break }
            section.append(l)
        }
        return tableRows(section).compactMap { entry($0, now: now, calendar: calendar) }
    }

    /// Các dòng của bảng markdown, bỏ dòng tiêu đề và dòng gạch.
    private static func tableRows(_ lines: [String]) -> [[String]] {
        var rows: [[String]] = []
        for l in lines {
            let t = l.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("|") else { continue }
            var cells = t.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            cells.removeFirst()
            if cells.last == "" { cells.removeLast() }
            if cells.allSatisfy({ $0.allSatisfy { "-: ".contains($0) } }) {
                if rows.count == 1 { rows.removeAll() }
                continue
            }
            rows.append(cells)
        }
        return rows
    }

    private static func entry(_ cells: [String], now: Date, calendar: Calendar) -> ErrorEntry? {
        guard cells.count >= 4, !cells[0].isEmpty else { return nil }
        let head = cells[0].components(separatedBy: "←").first?.components(separatedBy: "<-").first ?? cells[0]
        var correct = allMatches("`([^`]+)`", head).map { $0[1] }
        if correct.isEmpty { correct = [head.trimmingCharacters(in: .whitespaces)] }
        func check(_ cell: String) -> (date: Date?, open: Bool) {
            if let m = allMatches(#"~\s*(\d{1,2})/(\d{1,2})"#, cell).first {
                return (resolve(Int(m[1]) ?? 0, Int(m[2]) ?? 0, near: now, calendar: calendar), true)
            }
            return (nil, cell.isEmpty || cell == "–" || cell == "-" || cell.contains("~"))
        }
        let a = check(cells[2]), b = check(cells[3])
        return ErrorEntry(title: cells[0], correct: correct.filter { !$0.isEmpty }, check7: a.date, check14: b.date,
                          pending: a.open || b.open)
    }

    /// "dd/MM" không có năm: lấy năm gần thời điểm đang đọc nhất.
    static func resolve(_ day: Int, _ month: Int, near: Date, calendar: Calendar) -> Date? {
        guard (1...31).contains(day), (1...12).contains(month) else { return nil }
        let y = calendar.component(.year, from: near)
        return [y - 1, y, y + 1].compactMap { calendar.date(from: DateComponents(year: $0, month: month, day: day)) }
            .min { abs($0.timeIntervalSince(near)) < abs($1.timeIntervalSince(near)) }
    }

    private static func allMatches(_ pattern: String, _ s: String) -> [[String]] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) }
        }
    }
}

/// So cụm của thẻ với dạng đúng trong sổ lỗi, để che thẻ trùng trước ngày kiểm.
enum PhraseGuard {
    /// "decided to + V" → "decided to"; "there is/are" → "there is", "there are".
    static func alternatives(_ correct: String) -> [String] {
        let base = correct.replacingOccurrences(of: #"\s*\+.*$"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " .,;:…"))
        var out = [""]
        for word in base.split(whereSeparator: \.isWhitespace) {
            let options = word.split(separator: "/").map(String.init)
            out = out.flatMap { head in options.map { head.isEmpty ? $0 : head + " " + $0 } }
        }
        return out.filter { !$0.isEmpty }
    }

    private static func stem(_ w: String) -> String {
        var s = w
        for suffix in ["ing", "ed", "es", "s", "d"] where s.count > suffix.count + 2 && s.hasSuffix(suffix) {
            s.removeLast(suffix.count)
            break
        }
        if s.count > 3 && s.hasSuffix("e") { s.removeLast() }
        return s
    }

    private static func tokens(_ phrase: String) -> [(word: String, stem: String)] {
        var t = phrase.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        for (short, long) in [("n't", " not"), ("'m", " am"), ("'re", " are"), ("'ll", " will"), ("'ve", " have"), ("'s", " is"), ("'d", " would")] {
            t = t.replacingOccurrences(of: short, with: long)
        }
        return t.split { !$0.isLetter && !$0.isNumber }.map { (String($0), stem(String($0))) }
    }

    private static func contains(_ big: [String], _ small: [String]) -> Bool {
        guard !small.isEmpty, big.count >= small.count else { return false }
        return (0...(big.count - small.count)).contains { Array(big[$0..<($0 + small.count)]) == small }
    }

    /// Chữ giữ chỗ trong dạng đúng ("the X list", "ask sb to"): đứng thay một hay vài chữ bất kỳ.
    private static let placeholders: Set<String> = ["x", "y", "sb", "sth"]
    /// Dấu ô trống thay chữ giữ chỗ khi so; tokens() chỉ ra chữ cái và số nên không chữ nào của thẻ trùng nó.
    private static let blank = "_"

    /// Thẻ chứa dạng đúng; ô trống khớp ít nhất một chữ. Dạng chỉ còn ô trống và chữ nhỏ thì không che thẻ nào.
    private static func containsForm(_ card: [String], _ form: [String]) -> Bool {
        guard form.contains(blank) else { return contains(card, form) }
        guard form.contains(where: { $0 != blank && !AnswerCheck.smallWords.contains($0) }) else { return false }
        func match(_ i: Int, _ j: Int) -> Bool {
            if j == form.count { return true }
            guard i < card.count else { return false }
            if form[j] == blank { return (i + 1...card.count).contains { match($0, j + 1) } }
            return card[i] == form[j] && match(i + 1, j + 1)
        }
        return card.indices.contains { match($0, 0) }
    }

    /// Thẻ chứa dạng đúng, hoặc là một phần có nghĩa của nó (một chữ nhỏ như "to" không tính).
    static func overlaps(front: String, correct: [String]) -> Bool {
        for alt in AnswerCheck.alternatives(front) {
            let card = tokens(alt)
            guard !card.isEmpty else { continue }
            if card.count == 1 && AnswerCheck.smallWords.contains(card[0].word) { continue }
            let c = card.map(\.stem)
            for form in correct.flatMap(alternatives) {
                let f = tokens(form).map { placeholders.contains($0.word) ? blank : $0.stem }
                if containsForm(c, f) || contains(f, c) { return true }
            }
        }
        return false
    }

    static func hidden(_ items: [StudyItem], errors: [ErrorEntry]) -> Set<UUID> {
        let forms = errors.filter(\.pending).flatMap(\.correct)
        guard !forms.isEmpty else { return [] }
        return Set(items.filter { overlaps(front: $0.front, correct: forms) }.map(\.id))
    }
}
