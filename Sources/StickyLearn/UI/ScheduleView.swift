import SwiftUI

/// Lịch nhắc: lần nhắc tới là cụm nào, khoảng mấy giờ, và vì sao chưa nhắc ngay.
struct ScheduleView: View {
    @ObservedObject var state: AppState
    var onStudyNow: () -> Void
    var onRemindNow: () -> Void
    var onOpenSettings: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { ctx in
            content(now: ctx.date)
        }
        .frame(width: 460, height: 540)
    }

    private func hm(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }

    private func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.timeZone = state.settings.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    private func content(now: Date) -> some View {
        let s = state.settings.reminders
        let slots = state.upcomingReminders(now: now)
        let byID = Dictionary(uniqueKeysWithValues: state.data.items.map { ($0.id, $0) })
        let scheduled = Set(slots.map { $0.itemID })
        let later = state.data.items.filter { Scheduler.isLive($0) && !scheduled.contains($0.id) }
            .sorted { $0.srs.due < $1.srs.due }
        return VStack(alignment: .leading, spacing: 12) {
            status(now: now, s: s, first: slots.first)
            Divider()
            if slots.isEmpty && later.isEmpty {
                Text("Chưa có cụm nào để nhắc. Bật 🎓 trên ghi chú để app nhắc các dòng trong đó.")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                List {
                    if !slots.isEmpty {
                        Section("Sắp nhắc") {
                            ForEach(slots, id: \.itemID) { slot in
                                if let it = byID[slot.itemID] { row(state.reminderTimeText(slot.at, now: now), it) }
                            }
                        }
                    }
                    if !later.isEmpty {
                        Section("Sau đó") {
                            ForEach(later) { it in row(laterText(it, now: now), it) }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private func status(now: Date, s: ReminderSettings, first: ReminderPreview.Slot?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !s.enabled {
                Label("Nhắc học đang tắt", systemImage: "bell.slash").font(.headline)
            } else if let first, let it = state.item(first.itemID) {
                Label("Lần nhắc tới: \(first.at <= now ? "ngay khi bạn ngừng gõ vài giây" : "khoảng " + state.reminderTimeText(first.at, now: now))",
                      systemImage: "bell")
                    .font(.headline)
                Text(it.front).font(.system(size: 15, weight: .semibold))
            } else {
                Label("Chưa có cụm nào đến lượt nhắc", systemImage: "bell").font(.headline)
            }
            if let r = reasonText(s) {
                Text("Chưa nhắc ngay vì " + r).foregroundStyle(.secondary)
            }
            Text("Hôm nay đã nhắc \(state.promptsToday)/\(s.maxPromptsPerDay) lần · giờ nhắc \(hm(s.activeStartMinute))–\(hm(s.activeEndMinute)) · cách nhau \(s.intervalMinutes) phút")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button("Học ngay") { onStudyNow() }.keyboardShortcut(.defaultAction)
                Button("Nhắc thử ngay") { onRemindNow() }
                    .help("Hiện một thẻ ngay; lần nhắc tự động kế tiếp sẽ tính lại từ lúc này")
                Spacer()
                Button("Đổi cách nhắc…") { onOpenSettings() }
            }
        }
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
        if it.srs.phase == .new { return "cụm mới" }
        if it.srs.due <= now { return "đã đến hạn" }
        return state.reminderTimeText(it.srs.due, now: now)
    }

    private func row(_ time: String, _ it: StudyItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(time)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 96, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(it.front).fontWeight(.medium).lineLimit(1)
                if let m = it.displayMeaning {
                    Text(m).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
        }
    }
}
