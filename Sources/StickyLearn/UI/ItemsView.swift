import SwiftUI

struct ItemsView: View {
    @ObservedObject var state: AppState
    var onShowItem: ((UUID) -> Void)?
    @Local private var picking: PickTarget?
    @Local private var query = ""
    @Local private var filter = Filter.all
    @Local private var selection: UUID?
    @Local private var coach: CoachAdvice?
    @Local private var coachLoading = false
    @Local private var coachError: String?
    @Local private var showCoach = false

    enum Filter: String, CaseIterable, Identifiable {
        case all = "Tất cả"
        case due = "Đến hạn"
        case fresh = "Mới"
        case hard = "Hay quên"
        case off = "Tạm dừng"
        var id: String { rawValue }
    }

    private var filtered: [StudyItem] {
        let now = Date()
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return state.data.items.filter { it in
            if !q.isEmpty && !(it.front.lowercased().contains(q) || (it.displayMeaning ?? "").lowercased().contains(q)) { return false }
            switch filter {
            case .all: return it.active
            case .due: return Scheduler.isDue(it, now: now)
            case .fresh: return Scheduler.isLive(it) && it.srs.phase == .new
            case .hard: return Scheduler.isLive(it) && it.srs.lapses > 0
            case .off: return it.suspended || !it.active
            }
        }
        .sorted { a, b in
            if filter == .hard { return a.srs.lapses > b.srs.lapses }
            return a.createdAt > b.createdAt
        }
    }

    private func statusText(_ it: StudyItem) -> String {
        if !it.active { return "không còn trong ghi chú" }
        if it.suspended { return "tạm dừng" }
        let now = Date()
        if let at = it.remindAt { return "hẹn " + state.reminderTimeText(at, now: now) }
        switch it.srs.phase {
        case .new: return "mới"
        case .learning, .relearning: return it.srs.due <= now ? "học lại · đến hạn" : "học lại"
        case .review:
            if it.srs.due <= now { return "đến hạn" }
            let days = max(1, Int(it.srs.due.timeIntervalSince(now) / 86400.0 + 0.5))
            return (Mastery.isMastered(it, calendar: state.settings.calendar) ? "đã thuộc · " : "") + "ôn sau \(days) ngày"
        }
    }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                VStack(spacing: 8) {
                    Picker("", selection: $filter) {
                        ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    HStack {
                        TextField("Tìm cụm hoặc nghĩa", text: $query).textFieldStyle(.roundedBorder)
                        Button { runCoach() } label: { Label("Huấn luyện viên AI", systemImage: "sparkles") }
                            .help("AI nhìn số liệu học thật của bạn và gợi ý việc nên làm")
                    }
                    summary
                }
                .padding(10)
                Divider()
                List(selection: $selection) {
                    ForEach(filtered) { it in
                        row(it).tag(it.id)
                            .contextMenu {
                                RemindMenuItems(state: state, item: it, onShow: onShowItem) { picking = PickTarget(id: $0) }
                                Divider()
                                Button("Soạn lại thẻ AI") {
                                    Task { await state.generateCard(for: it.id, force: true) }
                                }
                            }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .background(StickyStyle.paper)
            }
            .background(StickyStyle.paper)
            .environment(\.colorScheme, .light)
            .frame(minWidth: 320, idealWidth: 360)
            detail
                .frame(minWidth: 360)
        }
        .frame(minWidth: 780, minHeight: 520)
        .sheet(isPresented: $showCoach) { coachSheet }
        .sheet(item: $picking) { t in
            RemindTimeSheet(state: state, itemID: t.id) { picking = nil }
        }
    }

    private var summary: some View {
        let c = state.counts()
        return HStack(spacing: 12) {
            Text("\(c.total) cụm").fontWeight(.semibold).foregroundColor(StickyStyle.ink)
            if c.due > 0 { Text("\(c.due) đến hạn").fontWeight(.semibold).foregroundColor(StickyStyle.red) }
            Text("\(c.fresh) mới")
            Text("\(c.learned) đang nhớ")
            Spacer()
        }
        .font(.system(size: 12))
        .foregroundColor(StickyStyle.meta)
    }

    private func mark(_ it: StudyItem) -> LineMark? {
        guard Scheduler.isLive(it) else { return nil }
        return NoteWindowController.mark(it, hidden: state.hiddenItemIDs.contains(it.id), now: Date(), calendar: state.settings.calendar)
    }

    private func row(_ it: StudyItem) -> some View {
        HStack(alignment: .center, spacing: 8) {
            PenMark(mark: mark(it))
            VStack(alignment: .leading, spacing: 2) {
                Text(it.front).font(StickyStyle.serif(14, weight: .semibold)).foregroundColor(StickyStyle.ink).lineLimit(1)
                Text(it.displayMeaning ?? "chưa có nghĩa").font(.system(size: 12)).foregroundColor(StickyStyle.mute).lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(statusText(it)).font(.system(size: 11))
                    .foregroundColor(Scheduler.isDue(it, now: Date()) ? StickyStyle.red : StickyStyle.meta)
                if it.srs.lapses > 0 { Text("quên \(it.srs.lapses) lần").font(.system(size: 11)).foregroundColor(StickyStyle.meta) }
            }
        }
        .padding(.vertical, 2)
        .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        .opacity(it.active && !it.suspended ? 1 : 0.55)
    }

    @ViewBuilder
    private var detail: some View {
        if let id = selection, let it = state.item(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 6) {
                        PenMark(mark: mark(it))
                        Text(it.front).font(StickyStyle.serif(24, weight: .semibold)).foregroundColor(StickyStyle.ink).textSelection(.enabled)
                    }
                    if let m = it.card?.meaningVI.nilIfEmpty {
                        Text(m).font(.system(size: 15, weight: .medium)).foregroundColor(StickyStyle.ink)
                    }
                    if let h = it.hint { Text("Bạn ghi: " + h).font(.system(size: 12)).foregroundColor(StickyStyle.mute) }
                    Text(statusText(it) + " · đã ôn \(it.srs.reps) lần · quên \(it.srs.lapses) lần")
                        .font(.system(size: 12)).foregroundColor(StickyStyle.meta)
                    if let card = it.card {
                        CardDetail(card: card)
                        if let m = card.model { Text("Soạn bởi \(m)").font(.caption2).foregroundColor(StickyStyle.meta) }
                    } else if state.generating.contains(it.id) {
                        HStack { ProgressView().controlSize(.small); Text("AI đang soạn…") }
                    } else {
                        if let e = it.cardError { Text(e).font(.caption).foregroundColor(StickyStyle.red) }
                        Button("Soạn thẻ AI") { Task { await state.generateCard(for: it.id, force: true) } }
                    }
                    HStack {
                        Button("Soạn lại thẻ AI") { Task { await state.generateCard(for: it.id, force: true) } }
                            .disabled(state.generating.contains(it.id))
                        RemindButton(state: state, item: it, onShow: onShowItem) { picking = PickTarget(id: $0) }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Thẻ dùng màu mực tối thiết kế cho giấy vàng; ép nền giấy để đọc được cả khi hệ thống đang ở chế độ tối.
            .background(StickyStyle.paper)
            .environment(\.colorScheme, .light)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "text.book.closed").font(.system(size: 30)).foregroundColor(StickyStyle.meta)
                Text("Chọn một cụm để xem cách dùng").foregroundColor(StickyStyle.mute)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(StickyStyle.paper)
        }
    }

    // MARK: Huấn luyện viên AI

    private func runCoach() {
        showCoach = true
        coach = nil
        coachError = nil
        coachLoading = true
        Task { @MainActor in
            do { coach = try await state.coachAdvice() } catch {
                coachError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            coachLoading = false
        }
    }

    private var coachSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Huấn luyện viên AI", systemImage: "sparkles").font(.headline)
                Spacer()
                Button("Đóng") { showCoach = false }.keyboardShortcut(.cancelAction)
            }
            if coachLoading {
                HStack { ProgressView().controlSize(.small); Text("AI đang đọc số liệu học của bạn…") }
            } else if let e = coachError {
                Text(e).foregroundStyle(.red)
                Button("Thử lại") { runCoach() }
            } else if let c = coach {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(c.summaryVI)
                        ForEach(Array(c.focus.enumerated()), id: \.offset) { i, f in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(i + 1). \(f.titleVI)").fontWeight(.semibold)
                                if let w = f.whyVI { Text(w).foregroundStyle(.secondary) }
                                if let a = f.actionVI { Text("Làm: " + a) }
                            }
                        }
                        if !c.dialogue.isEmpty {
                            Divider()
                            Text("Đọc to đoạn hội thoại này").fontWeight(.semibold)
                            ForEach(Array(c.dialogue.enumerated()), id: \.offset) { _, l in
                                HStack(alignment: .top) {
                                    Text(l.speaker + ":").fontWeight(.medium)
                                    Text(l.text)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                }
            }
            Text("Dựa trên số liệu 7 ngày gần nhất, cụm hay quên và lỗi hay gặp khi đặt câu. Ít dữ liệu thì lời khuyên chỉ mang tính gợi ý.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(width: 520, height: 520)
    }
}
