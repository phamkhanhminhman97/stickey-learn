import Foundation

struct ReminderContext {
    var now: Date
    var lastPromptAt: Date?
    var promptsToday: Int
    var pausedUntil: Date?
    var idleSeconds: TimeInterval
    var activeForSeconds: TimeInterval
    var screenLocked: Bool
    var cardVisible: Bool
    var hasCandidate: Bool
    /// Có cụm tới giờ người học tự hẹn: bỏ qua giờ nhắc, số lần mỗi ngày và khoảng cách.
    var pinnedDue = false
}

enum ReminderDecision: Equatable {
    case show
    case wait(String)
}

/// Khi nào được hiện thẻ nhắc. Chỉ nhắc lúc người dùng đang ngồi máy, ngoài giờ yên tĩnh, thưa và có giới hạn mỗi ngày.
enum ReminderPolicy {
    static func decide(_ c: ReminderContext, _ s: ReminderSettings, calendar: Calendar) -> ReminderDecision {
        if !s.enabled { return .wait("đã tắt nhắc") }
        if let p = c.pausedUntil, p > c.now { return .wait("đang tạm dừng") }
        if !c.pinnedDue && !isWithinActiveHours(c.now, s, calendar) { return .wait("ngoài giờ nhắc") }
        if c.screenLocked { return .wait("màn hình đang khoá") }
        if c.cardVisible { return .wait("đang có thẻ trên màn hình") }
        if !c.pinnedDue {
            if c.promptsToday >= s.maxPromptsPerDay { return .wait("đủ số lần hôm nay") }
            if !c.hasCandidate { return .wait("chưa có thẻ đến hạn") }
            if let last = c.lastPromptAt, c.now.timeIntervalSince(last) < Double(s.intervalMinutes) * 60 {
                return .wait("chưa tới giờ nhắc kế")
            }
        }
        if c.idleSeconds > Double(s.maxIdleMinutes) * 60 { return .wait("bạn đang vắng máy") }
        if c.activeForSeconds < Double(s.warmupSeconds) { return .wait("bạn vừa quay lại máy") }
        if c.idleSeconds < 2 { return .wait("đang thao tác") }
        return .show
    }

    static func isWithinActiveHours(_ now: Date, _ s: ReminderSettings, _ calendar: Calendar) -> Bool {
        let comps = calendar.dateComponents([.hour, .minute], from: now)
        let m = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        if s.activeStartMinute <= s.activeEndMinute {
            return m >= s.activeStartMinute && m < s.activeEndMinute
        }
        return m >= s.activeStartMinute || m < s.activeEndMinute
    }

    /// Mốc sớm nhất có thể hiện thẻ kế tiếp theo khoảng cách nhắc (để hiện trong menu); không tính giờ yên tĩnh.
    static func earliestNext(lastPromptAt: Date?, now: Date, _ s: ReminderSettings) -> Date {
        guard let last = lastPromptAt else { return now }
        return max(now, last.addingTimeInterval(Double(s.intervalMinutes) * 60))
    }
}
