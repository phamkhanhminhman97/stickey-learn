import Foundation

/// Nhịp học theo tuần (thứ Hai → Chủ nhật), tính từ nhật ký ôn của từng cụm. Người học học theo tuần chứ không theo chuỗi ngày
/// ("không phải ngày nào cũng học được"), nên chỉ đếm số ngày có ôn trong tuần. Đây chỉ là NHỊP: năng lực thật đo bằng bài lạ, mù, bấm giờ.
enum WeekStats {
    struct Week: Equatable {
        /// Số ngày trong tuần có ít nhất một lần ôn hoặc đặt câu.
        var studyDays = 0
        /// Số lượt ôn thẻ (tự gõ hoặc tự chấm), không tính câu tự đặt.
        var reviews = 0
        /// Số lần tự gõ cụm, và số lần gõ đúng (Nhớ hoặc Dễ).
        var typed = 0
        var typedRight = 0
        /// Số câu tự đặt đúng ngay lần đầu.
        var sentences = 0

        var typedPercent: Int? { typed > 0 ? Int((Double(typedRight) / Double(typed) * 100).rounded()) : nil }
        var isEmpty: Bool { studyDays == 0 }
    }

    /// weeksAgo = 0 là tuần hiện tại, 1 là tuần trước. Nhật ký mỗi cụm giữ 40 lần gần nhất nên tuần cũ có thể thiếu.
    static func week(items: [StudyItem], now: Date, weeksAgo: Int = 0, calendar: Calendar) -> Week {
        var cal = calendar
        cal.firstWeekday = 2
        guard let current = cal.dateInterval(of: .weekOfYear, for: now),
              let start = cal.date(byAdding: .weekOfYear, value: -weeksAgo, to: current.start),
              let end = cal.date(byAdding: .day, value: 7, to: start) else { return Week() }
        var w = Week()
        var days = Set<Date>()
        for it in items {
            for l in it.log where l.date >= start && l.date < end {
                days.insert(cal.startOfDay(for: l.date))
                switch l.kind {
                case "sentence": w.sentences += 1
                case "recall":
                    w.reviews += 1
                    w.typed += 1
                    if l.grade.rawValue >= Grade.good.rawValue { w.typedRight += 1 }
                default: w.reviews += 1
                }
            }
        }
        w.studyDays = days.count
        return w
    }

    /// "3 ngày · 21 lượt ôn · gõ đúng 62% · 2 câu tự đặt đúng"
    static func text(_ w: Week) -> String {
        if w.isEmpty { return "chưa ôn ngày nào" }
        var parts = ["\(w.studyDays) ngày", "\(w.reviews) lượt ôn"]
        if let p = w.typedPercent { parts.append("gõ đúng \(p)%") }
        if w.sentences > 0 { parts.append("\(w.sentences) câu tự đặt đúng") }
        return parts.joined(separator: " · ")
    }
}
