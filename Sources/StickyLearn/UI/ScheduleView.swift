import SwiftUI

/// Dấu bút đỏ dùng trong các cửa sổ danh sách, cùng bộ dấu với lề ghi chú.
struct PenMark: View {
    let mark: LineMark?

    var body: some View {
        ZStack {
            switch mark {
            case .known: TickShape().stroke(StickyStyle.red, style: pen).frame(width: 13, height: 10)
            case .mastered:
                HStack(spacing: -4) {
                    TickShape().stroke(StickyStyle.red, style: pen).frame(width: 13, height: 10)
                    TickShape().stroke(StickyStyle.red, style: pen).frame(width: 13, height: 10)
                }
            case .shaky: ShortTick().stroke(StickyStyle.red, style: pen).frame(width: 9, height: 6)
            case .due: Circle().stroke(StickyStyle.red, lineWidth: 1.8).frame(width: 13, height: 13)
            case .forgot: Cross().stroke(StickyStyle.red, style: pen).frame(width: 9, height: 9)
            case .fresh: Text("mới").font(.system(size: 10.5, weight: .semibold)).foregroundColor(StickyStyle.red)
            case .waiting: Text("chờ").font(.system(size: 10.5, weight: .semibold)).foregroundColor(StickyStyle.ink)
            case nil: EmptyView()
            }
        }
        .frame(width: 26, height: 18)
    }

    private var pen: StrokeStyle { StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round) }

    private struct ShortTick: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.3))
            p.addLine(to: CGPoint(x: r.minX + r.width * 0.5, y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.4))
            return p
        }
    }

    private struct Cross: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            return p
        }
    }
}

/// Lịch nhắc đọc như sổ đầu bài: mỗi ngày một mục, đã ôn có dấu bút đỏ, sắp nhắc có giờ.
struct ScheduleView: View {
    @ObservedObject var state: AppState
    var onStudyNow: () -> Void
    var onRemindNow: () -> Void
    var onOpenSettings: () -> Void
    var onShowItem: (UUID) -> Void
    @Local private var picking: PickTarget?

    private struct Row: Identifiable {
        var id: String
        var time: String
        var item: StudyItem
        var mark: LineMark?
        var status: String
        var urgent = false
    }

    private struct Day: Identifiable {
        var id: String { title }
        var title: String
        var note: String
        var rows: [Row]
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { ctx in
            content(now: ctx.date)
        }
        .frame(width: 540, height: 620)
        .background(StickyStyle.paper)
        .environment(\.colorScheme, .light)
        .sheet(item: $picking) { t in
            RemindTimeSheet(state: state, itemID: t.id) { picking = nil }
        }
    }

    private func hm(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }

    private func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.timeZone = state.settings.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    private func dayTitle(_ d: Date, now: Date) -> String {
        let cal = state.settings.calendar
        let names = ["Chủ nhật", "Thứ Hai", "Thứ Ba", "Thứ Tư", "Thứ Năm", "Thứ Sáu", "Thứ Bảy"]
        let c = cal.dateComponents([.weekday, .day, .month], from: d)
        let base = "\(names[(c.weekday ?? 1) - 1]) \(c.day ?? 0)/\(c.month ?? 0)"
        if cal.isDate(d, inSameDayAs: now) { return "Hôm nay, " + base }
        if let t = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(d, inSameDayAs: t) { return "Mai, " + base }
        return base
    }

    private static func gradeMark(_ g: Grade) -> LineMark {
        switch g {
        case .again: return .forgot
        case .hard: return .shaky
        case .good, .easy: return .known
        }
    }

    private func days(now: Date, slots: [ReminderPreview.Slot], byID: [UUID: StudyItem]) -> [Day] {
        let cal = state.settings.calendar
        // Đã ôn hôm nay, theo nhật ký của từng cụm.
        var done: [(Date, StudyItem, Grade)] = []
        for it in state.data.items where it.active {
            for l in it.log where cal.isDate(l.date, inSameDayAs: now) { done.append((l.date, it, l.grade)) }
        }
        done.sort { $0.0 < $1.0 }
        var out: [Day] = []
        var todayRows = done.map { d, it, g in
            Row(id: "d\(it.id)\(d.timeIntervalSince1970)", time: clock(d), item: it, mark: Self.gradeMark(g), status: g.label.lowercased())
        }
        var future: [(Date, [Row])] = []
        for slot in slots {
            guard let it = byID[slot.itemID] else { continue }
            let due = slot.at <= now
            let row = Row(id: "s\(it.id)", time: due ? "bây giờ" : clock(slot.at), item: it,
                          // Dấu bút theo trạng thái nhớ như trong ghi chú: cụm đã đến hạn vẫn khoanh đỏ dù giờ nhắc còn ở phía sau.
                          mark: due || Scheduler.isDue(it, now: now) ? .due : (it.srs.phase == .new ? .fresh : nil),
                          status: slot.pinned ? "giờ bạn hẹn" : (due ? "đến hạn" : (it.srs.phase == .new ? "cụm mới" : "lần \(it.srs.reps + 1)")),
                          urgent: due)
            if cal.isDate(slot.at, inSameDayAs: now) || due {
                todayRows.append(row)
            } else if let i = future.firstIndex(where: { cal.isDate($0.0, inSameDayAs: slot.at) }) {
                future[i].1.append(row)
            } else {
                future.append((slot.at, [row]))
            }
        }
        if !todayRows.isEmpty {
            out.append(Day(title: dayTitle(now, now: now), note: done.isEmpty ? "" : "đã ôn \(done.count) lần", rows: todayRows))
        }
        for (d, rows) in future {
            out.append(Day(title: dayTitle(d, now: now), note: "\(rows.count) cụm", rows: rows))
        }
        return out
    }

    private func content(now: Date) -> some View {
        let s = state.settings.reminders
        let slots = state.upcomingReminders(now: now)
        let byID = Dictionary(uniqueKeysWithValues: state.data.items.map { ($0.id, $0) })
        let scheduled = Set(slots.map { $0.itemID })
        let hidden = state.hiddenItemIDs
        let later = state.data.items.filter { Scheduler.isLive($0) && !scheduled.contains($0.id) && !hidden.contains($0.id) }
            .sorted { ($0.remindAt ?? $0.srs.due) < ($1.remindAt ?? $1.srs.due) }
        let paused = state.data.items.filter { $0.active && $0.suspended }
        let book = days(now: now, slots: slots, byID: byID)
        return VStack(alignment: .leading, spacing: 0) {
            status(now: now, s: s, first: slots.first)
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
            Rectangle().fill(Color(nsColor: Theme.rule)).frame(height: 1)
            if book.isEmpty && later.isEmpty && paused.isEmpty {
                Text("Chưa có cụm nào để nhắc. Bật học (nút hình mũ ở góc ghi chú) để app nhắc các dòng trong đó.")
                    .font(.system(size: 13))
                    .foregroundColor(StickyStyle.mute)
                    .padding(22)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(book) { day in
                            heading(day.title, note: day.note)
                            ForEach(day.rows) { row($0) }
                        }
                        if !later.isEmpty {
                            heading("Sau đó", note: "\(later.count) cụm")
                            ForEach(later) { it in
                                let due = Scheduler.isDue(it, now: now)
                                row(Row(id: "l\(it.id)", time: laterText(it, now: now), item: it,
                                        mark: due ? .due : (it.srs.phase == .new ? .fresh : nil), status: "", urgent: due))
                            }
                        }
                        if !paused.isEmpty {
                            heading("Đang tạm dừng nhắc", note: "\(paused.count) cụm")
                            ForEach(paused) { it in row(Row(id: "p\(it.id)", time: "tạm dừng", item: it, mark: nil, status: "")) }
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
            footer(now: now, s: s)
        }
    }

    private func heading(_ title: String, note: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(StickyStyle.ink)
            if !note.isEmpty { Text(note).font(.system(size: 12)).foregroundColor(StickyStyle.meta) }
        }
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func status(now: Date, s: ReminderSettings, first: ReminderPreview.Slot?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !s.enabled {
                Text("Nhắc học đang tắt").font(.system(size: 14, weight: .semibold)).foregroundColor(StickyStyle.ink)
            } else if let first, let it = state.item(first.itemID) {
                let when = first.at <= now ? "ngay khi bạn ngừng gõ vài giây"
                    : (first.pinned ? "lúc " : "khoảng ") + state.reminderTimeText(first.at, now: now) + (first.pinned ? " (giờ bạn hẹn)" : "")
                Text(it.front).font(StickyStyle.serif(20, weight: .semibold)).foregroundColor(StickyStyle.ink)
                Text("được nhắc " + when).font(.system(size: 13)).foregroundColor(StickyStyle.mute)
            } else {
                Text("Chưa có cụm nào đến lượt nhắc").font(.system(size: 14, weight: .semibold)).foregroundColor(StickyStyle.ink)
            }
            if let r = reasonText(s) {
                Text("Chưa nhắc ngay vì " + r).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
            }
            HStack(spacing: 10) {
                Button("Ôn ngay") { onStudyNow() }
                    .buttonStyle(InkButtonStyle())
                    .keyboardShortcut(.defaultAction)
                Button("Nhắc thử ngay") { onRemindNow() }
                    .help("Hiện một thẻ ngay; lần nhắc tự động kế tiếp sẽ tính lại từ lúc này")
                Spacer()
                Button("Đổi cách nhắc…") { onOpenSettings() }
            }
            .padding(.top, 4)
        }
    }

    private func footer(now: Date, s: ReminderSettings) -> some View {
        let c = state.studyCounts()
        let covered = state.data.items.filter { Scheduler.isLive($0) && state.hiddenItemIDs.contains($0.id) }.count
        var line = "Hôm nay đã nhắc \(state.promptsToday)/\(s.maxPromptsPerDay) lần · \(hm(s.activeStartMinute))–\(hm(s.activeEndMinute)) · cách \(s.intervalMinutes) phút"
        if covered > 0 { line += " · đang che \(covered) cụm trùng Sổ lỗi" }
        let thisWeek = state.weekStats(now: now), lastWeek = state.weekStats(weeksAgo: 1, now: now)
        let second = "Đang học \(c.active)/\(c.limit) cụm · đã thuộc \(c.mastered) · cụm mới chờ \(c.waiting)"
        let week = "Tuần này: " + WeekStats.text(thisWeek) + (lastWeek.isEmpty ? "" : " · tuần trước: " + WeekStats.text(lastWeek))
        return VStack(alignment: .leading, spacing: 3) {
            Text(line)
                .help("Che = cụm trùng lỗi đang chờ kiểm trong Sổ lỗi: không ôn trước để bài kiểm tra còn thật.")
            Text(second)
                .help("Thuộc = tự gõ ra cụm hoặc tự đặt câu đúng ở 3 ngày khác nhau. " + week
                      + ". Rê chuột lên một dòng (hoặc chuột phải) để hẹn giờ, hoãn hay tạm dừng cụm đó.")
        }
        .font(.system(size: 11.5))
        .foregroundColor(StickyStyle.meta)
        .lineLimit(1)
        .truncationMode(.tail)
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: Theme.ink).opacity(0.04))
    }

    private func reasonText(_ s: ReminderSettings) -> String? {
        guard s.enabled, case .wait(let r)? = state.reminderDecision else { return nil }
        switch r {
        case "chưa tới giờ nhắc kế":
            let last = state.data.runtime.lastPromptAt.map { " (lần trước lúc \(clock($0)))" } ?? ""
            return "chưa đủ \(s.intervalMinutes) phút từ lần nhắc trước\(last)."
        case "đang thao tác": return "app đợi lúc bạn ngừng gõ hoặc di chuột vài giây."
        case "đang có thẻ trên màn hình": return "đang có một thẻ mở; đóng thẻ đó thì app nhắc tiếp."
        case "bạn vừa quay lại máy": return "bạn vừa quay lại máy (đợi \(max(1, s.warmupSeconds / 60)) phút)."
        case "chưa có thẻ đến hạn": return "chưa có cụm nào đến hạn."
        case "đủ số lần hôm nay": return "đã đủ \(s.maxPromptsPerDay) lần hôm nay."
        default: return r + "."
        }
    }

    private func laterText(_ it: StudyItem, now: Date) -> String {
        if let at = it.remindAt { return "hẹn " + state.reminderTimeText(at, now: now) }
        if it.srs.phase == .new { return state.studyCounts().freeSlots > 0 ? "cụm mới" : "chờ chỗ" }
        if it.srs.due <= now { return "đến hạn" }
        return state.reminderTimeText(it.srs.due, now: now)
    }

    private func row(_ r: Row) -> some View {
        ScheduleRow(state: state, item: r.item, time: r.time, mark: r.mark, status: r.status, urgent: r.urgent,
                    onShowItem: onShowItem) { picking = PickTarget(id: $0) }
    }
}

/// Một dòng của Lịch nhắc. Nút hẹn giờ chỉ hiện khi rê chuột tới (hoặc cụm đã có giờ hẹn): menu chuột phải có đủ việc.
private struct ScheduleRow: View {
    @ObservedObject var state: AppState
    let item: StudyItem
    let time: String
    let mark: LineMark?
    let status: String
    let urgent: Bool
    var onShowItem: (UUID) -> Void
    var onPickTime: (UUID) -> Void
    @Local private var hovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Text(time)
                .font(.system(size: 12.5, weight: urgent ? .semibold : .regular).monospacedDigit())
                .foregroundColor(urgent ? StickyStyle.red : StickyStyle.meta)
                .lineLimit(1)
                .frame(width: 80, alignment: .leading)
            PenMark(mark: mark).padding(.trailing, 8)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(item.front).font(StickyStyle.serif(14, weight: .semibold)).foregroundColor(StickyStyle.ink).lineLimit(1)
                    .layoutPriority(1)
                if let m = item.displayMeaning {
                    Text(m).font(.system(size: 12)).foregroundColor(StickyStyle.mute).lineLimit(1)
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 8)
            if !status.isEmpty {
                Text(status).font(.system(size: 12, weight: urgent ? .semibold : .regular))
                    .foregroundColor(urgent ? StickyStyle.red : StickyStyle.meta)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.trailing, 6)
            }
            RemindButton(state: state, item: item, onShow: onShowItem, onPickTime: onPickTime)
                .opacity(hovering || item.remindAt != nil ? 1 : 0)
        }
        .padding(.horizontal, 22)
        .frame(height: 30)
        .background(hovering ? Color(nsColor: Theme.ink).opacity(0.05) : Color.clear)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .contextMenu {
            RemindMenuItems(state: state, item: item, onShow: onShowItem, onPickTime: onPickTime)
        }
    }
}
