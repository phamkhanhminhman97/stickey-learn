import Foundation

/// "Đã thuộc": tự gõ ra đúng cụm, hoặc tự đặt một câu mới đúng ngay lần đầu, ở 3 ngày khác nhau (chấm Nhớ hoặc Dễ),
/// và hiện không đang học lại. Tự chấm ở thẻ cụm mới không tính vì không có gì để kiểm.
enum Mastery {
    static let requiredDays = 3
    static let checkedKinds: Set<String> = ["recall", "sentence"]

    static func correctDays(_ it: StudyItem, calendar: Calendar) -> Int {
        Set(it.log.filter { checkedKinds.contains($0.kind) && $0.grade.rawValue >= Grade.good.rawValue }
            .map { calendar.startOfDay(for: $0.date) }).count
    }

    static func isMastered(_ it: StudyItem, calendar: Calendar) -> Bool {
        it.srs.phase == .review && correctDays(it, calendar: calendar) >= requiredDays
    }

    /// Cụm đang học: đã bắt đầu, chưa thuộc. Giữ số này nhỏ để không học dàn trải; cụm mới chỉ vào khi còn chỗ.
    static func activeCount(_ items: [StudyItem], calendar: Calendar) -> Int {
        items.filter { Scheduler.isLive($0) && $0.srs.phase != .new && !isMastered($0, calendar: calendar) }.count
    }

    static func masteredCount(_ items: [StudyItem], calendar: Calendar) -> Int {
        items.filter { Scheduler.isLive($0) && isMastered($0, calendar: calendar) }.count
    }
}

/// Mỗi lần hỏi một cụm thì hỏi kiểu nào.
enum StudyMode: Equatable {
    /// Cụm mới: hiện thẻ để hiểu.
    case learn
    /// Hiện nghĩa tiếng Việt, người học gõ cụm tiếng Anh.
    case recall
    /// Chưa có nghĩa nào để hỏi ngược: hỏi Anh → Việt và tự chấm.
    case ask

    static func choose(_ it: StudyItem) -> StudyMode {
        if it.srs.phase == .new { return .learn }
        let meaning = it.card?.meaningVI ?? ""
        return !meaning.isEmpty || !(it.hint ?? "").isEmpty ? .recall : .ask
    }
}
