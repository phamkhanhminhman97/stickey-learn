import Foundation

struct SchedulerConfig: Equatable {
    /// Các bậc ôn lại (ngày) sau khi đã nhớ: nhớ thì lên một bậc, "Dễ" lên hai bậc.
    var ladderDays: [Int] = [1, 3, 7, 14, 30, 60, 120]
    var againMinutes = 10
    var hardLearningMinutes = 60
    /// Thẻ đến hạn vào phút này của ngày (mặc định 06:00 = giờ bắt đầu nhắc), để không đến hạn lúc nửa đêm khi app im lặng.
    var dueMinuteOfDay = 6 * 60
}

/// Lịch ôn đơn giản kiểu thang bậc (Leitner). Ít cụm và nhắc thưa nên không cần hệ số dễ-khó từng thẻ như SM-2.
enum Scheduler {
    static func startOfDay(_ now: Date, plusDays days: Int, calendar: Calendar, minuteOfDay: Int = 0) -> Date {
        let target = calendar.date(byAdding: .day, value: days, to: now) ?? now
        let day = calendar.startOfDay(for: target)
        return calendar.date(byAdding: .minute, value: minuteOfDay, to: day) ?? day
    }

    /// early = đã ôn trước hạn (ôn thêm): nhớ thì không đổi lịch, chỉ quên mới bị tính.
    static func apply(_ grade: Grade, to state: SRSState, now: Date, early: Bool = false,
                      config: SchedulerConfig = SchedulerConfig(), calendar: Calendar = .current) -> SRSState {
        var s = state
        s.reps += 1
        s.lastReviewed = now
        s.lastGrade = grade
        let last = config.ladderDays.count - 1

        func dueAfterRung(_ rung: Int) -> Date {
            startOfDay(now, plusDays: config.ladderDays[min(max(rung, 0), last)], calendar: calendar, minuteOfDay: config.dueMinuteOfDay)
        }
        func inMinutes(_ m: Int) -> Date { now.addingTimeInterval(Double(m) * 60) }

        switch s.phase {
        case .new, .learning:
            switch grade {
            case .again:
                s.phase = .learning
                s.due = inMinutes(config.againMinutes)
            case .hard:
                s.phase = .learning
                s.due = inMinutes(config.hardLearningMinutes)
            case .good:
                s.phase = .review
                s.rung = 0
                s.due = dueAfterRung(0)
            case .easy:
                s.phase = .review
                s.rung = min(1, last)
                s.due = dueAfterRung(s.rung)
            }
        case .review:
            switch grade {
            case .again:
                s.phase = .relearning
                s.lapses += 1
                s.rung = max(0, s.rung - 2)
                s.due = inMinutes(config.againMinutes)
            case .hard:
                if !early {
                    let half = max(1, config.ladderDays[min(max(s.rung, 0), last)] / 2)
                    s.due = startOfDay(now, plusDays: half, calendar: calendar, minuteOfDay: config.dueMinuteOfDay)
                }
            case .good:
                if !early {
                    s.rung = min(s.rung + 1, last)
                    s.due = dueAfterRung(s.rung)
                }
            case .easy:
                if !early {
                    s.rung = min(s.rung + 2, last)
                    s.due = dueAfterRung(s.rung)
                }
            }
        case .relearning:
            switch grade {
            case .again:
                s.due = inMinutes(config.againMinutes)
            case .hard:
                s.due = inMinutes(config.hardLearningMinutes)
            case .good, .easy:
                s.phase = .review
                s.due = dueAfterRung(s.rung)
            }
        }
        return s
    }

    static func isLive(_ item: StudyItem) -> Bool { item.active && !item.suspended }

    static func isDue(_ item: StudyItem, now: Date) -> Bool {
        isLive(item) && item.srs.phase != .new && item.srs.due <= now
    }

    /// Thẻ kế tiếp cần hiện: đang học lại trước, rồi đến hạn (trễ nhất trước), rồi thẻ mới trong hạn mức.
    /// includeNotDue = chọn thêm thẻ sắp đến hạn khi người học chủ động "ôn thêm".
    static func pickNext(items: [StudyItem], now: Date, newBudget: Int, newMinAge: TimeInterval = 120,
                         cooldown: [String: Date] = [:], includeNotDue: Bool = false) -> StudyItem? {
        // Cụm có giờ hẹn riêng chỉ hiện theo giờ hẹn (xem pinnedDue).
        let live = items.filter { isLive($0) && $0.remindAt == nil && (cooldown[$0.id.uuidString] ?? .distantPast) <= now }

        let relearn = live.filter { ($0.srs.phase == .learning || $0.srs.phase == .relearning) && $0.srs.due <= now }
            .sorted { $0.srs.due < $1.srs.due }
        if let x = relearn.first { return x }

        let review = live.filter { $0.srs.phase == .review && $0.srs.due <= now }
            .sorted { $0.srs.due < $1.srs.due }
        if let x = review.first { return x }

        if newBudget > 0 {
            let fresh = live.filter { $0.srs.phase == .new && now.timeIntervalSince($0.createdAt) >= newMinAge }
                .sorted { $0.createdAt < $1.createdAt }
            if let x = fresh.first { return x }
        }

        if includeNotDue {
            let soon = live.filter { $0.srs.phase != .new && $0.srs.due > now }
                .sorted { $0.srs.due < $1.srs.due }
            return soon.first
        }
        return nil
    }

    /// Cụm đã tới giờ người học tự hẹn (sớm nhất trước).
    static func pinnedDue(items: [StudyItem], now: Date) -> StudyItem? {
        items.filter { isLive($0) && ($0.remindAt ?? .distantFuture) <= now }
            .min { ($0.remindAt ?? now) < ($1.remindAt ?? now) }
    }

    struct Counts: Equatable {
        var due = 0
        var fresh = 0
        var learned = 0
        var total = 0
    }

    static func counts(items: [StudyItem], now: Date) -> Counts {
        var c = Counts()
        for it in items where isLive(it) {
            c.total += 1
            if it.srs.phase == .new { c.fresh += 1 } else {
                c.learned += 1
                if it.srs.due <= now { c.due += 1 }
            }
        }
        return c
    }
}
