import Foundation

/// Đoán trước các lần nhắc tự động sắp tới: cụm nào, khoảng mấy giờ. Theo đúng luật của ReminderPolicy
/// (giờ nhắc, khoảng cách giữa hai lần, số lần mỗi ngày, tạm dừng) và thứ tự chọn thẻ của Scheduler.
/// Giả sử bạn đang ngồi máy và không gõ đúng lúc đó, nên thực tế có thể muộn hơn, không sớm hơn.
enum ReminderPreview {
    struct Slot: Equatable {
        var itemID: UUID
        var at: Date
        /// Giờ người học tự hẹn cho cụm này.
        var pinned = false
    }

    static func upcoming(items: [StudyItem], now: Date, lastPromptAt: Date?, promptsToday: Int, newPromptsToday: Int,
                         pausedUntil: Date?, cooldown: [String: Date], settings s: ReminderSettings,
                         calendar: Calendar, activeSlots: Int = .max, limit: Int = 12, horizonDays: Int = 7) -> [Slot] {
        guard s.enabled else { return [] }
        // Cụm có giờ hẹn hiện đúng giờ hẹn (bỏ qua giờ nhắc, khoảng cách, số lần), không vào lượt nhắc thường.
        var pins = items.filter { Scheduler.isLive($0) && $0.remindAt != nil }.sorted { $0.remindAt! < $1.remindAt! }
        var pool = items.filter { Scheduler.isLive($0) && $0.remindAt == nil }
        var out: [Slot] = []
        var t = ReminderPolicy.earliestNext(lastPromptAt: lastPromptAt, now: now, s)
        if let p = pausedUntil, p > t { t = p }
        let end = now.addingTimeInterval(Double(horizonDays) * 86400)
        var day = calendar.startOfDay(for: now)
        var shown = promptsToday, newShown = newPromptsToday
        var slots = activeSlots

        func emitPin(_ at: Date) {
            let it = pins.removeFirst()
            out.append(Slot(itemID: it.id, at: at, pinned: true))
            if calendar.startOfDay(for: at) == day { shown += 1 }
            if it.srs.phase == .new { slots -= 1 }
            t = max(t, at.addingTimeInterval(Double(s.intervalMinutes) * 60))
        }

        for _ in 0..<500 {
            guard out.count < limit else { break }
            let pinAt = pins.first.map { max($0.remindAt!, pausedUntil ?? now, now) }
            if pool.isEmpty || t >= end {
                guard let p = pinAt, p < end else { break }
                emitPin(p)
                continue
            }
            t = nextActive(t, s, calendar)
            if let p = pinAt, p <= t {
                emitPin(p)
                continue
            }
            let d = calendar.startOfDay(for: t)
            if d != day { day = d; shown = 0; newShown = 0 }
            if shown >= s.maxPromptsPerDay {
                t = nextDayStart(t, calendar)
                continue
            }
            let budget = min(max(0, s.maxNewPerDay - newShown), slots)
            if let it = Scheduler.pickNext(items: pool, now: t, newBudget: budget, cooldown: cooldown) {
                out.append(Slot(itemID: it.id, at: t))
                pool.removeAll { $0.id == it.id }
                shown += 1
                if it.srs.phase == .new { newShown += 1; slots -= 1 }
                t = t.addingTimeInterval(Double(s.intervalMinutes) * 60)
            } else {
                // Lúc t chưa có cụm nào đến lượt: nhảy tới lúc cụm sớm nhất đến lượt.
                let next = pool.map { eligibleAt($0, budget: budget, slots: slots, after: t, cooldown: cooldown, calendar: calendar) }.min() ?? end
                t = max(next, t.addingTimeInterval(60))
            }
        }
        return out
    }

    /// Lúc sớm nhất cụm được chọn: đến hạn và hết thời gian chờ; cụm mới còn cần hạn mức cụm mới trong ngày.
    private static func eligibleAt(_ it: StudyItem, budget: Int, slots: Int, after t: Date, cooldown: [String: Date], calendar: Calendar) -> Date {
        let cd = cooldown[it.id.uuidString] ?? .distantPast
        if it.srs.phase == .new {
            // Hết chỗ cho cụm đang học thì cụm mới chỉ vào khi có cụm thuộc; lịch không đoán được lúc đó.
            if slots <= 0 { return .distantFuture }
            let ready = max(it.createdAt.addingTimeInterval(120), cd)
            return budget > 0 ? ready : max(ready, nextDayStart(t, calendar))
        }
        return max(it.srs.due, cd)
    }

    private static func nextDayStart(_ t: Date, _ calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: t)) ?? t.addingTimeInterval(86400)
    }

    /// Mốc trong giờ nhắc gần nhất kể từ t (t đã trong giờ nhắc thì giữ nguyên).
    static func nextActive(_ t: Date, _ s: ReminderSettings, _ calendar: Calendar) -> Date {
        if ReminderPolicy.isWithinActiveHours(t, s, calendar) { return t }
        let start = calendar.date(byAdding: .minute, value: s.activeStartMinute, to: calendar.startOfDay(for: t)) ?? t
        return start > t ? start : calendar.date(byAdding: .day, value: 1, to: start) ?? start
    }
}
