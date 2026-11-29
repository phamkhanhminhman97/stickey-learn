import SwiftUI

struct ItemsView: View {
    @ObservedObject var state: AppState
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
        switch it.srs.phase {
        case .new: return "mới"
        case .learning, .relearning: return it.srs.due <= now ? "học lại · đến hạn" : "học lại"
        case .review:
            if it.srs.due <= now { return "đến hạn" }
            let days = max(1, Int(it.srs.due.timeIntervalSince(now) / 86400.0 + 0.5))
            return "ôn sau \(days) ngày"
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
                                Button(it.suspended ? "Tiếp tục nhắc" : "Tạm dừng nhắc") { state.toggleSuspended(it.id) }
                                Button("Soạn lại thẻ AI") {
                                    Task { await state.generateCard(for: it.id, force: true) }
                                }
                            }
                    }
                }
                .listStyle(.inset)
            }
            .frame(minWidth: 320, idealWidth: 360)
            detail
                .frame(minWidth: 360)
        }
        .frame(minWidth: 780, minHeight: 520)
        .sheet(isPresented: $showCoach) { coachSheet }
    }

    private var summary: some View {
        let c = state.counts()
        return HStack(spacing: 12) {
            Text("\(c.total) cụm").fontWeight(.medium)
            Text("\(c.due) đến hạn")
            Text("\(c.fresh) mới")
            Text("\(c.learned) đang nhớ")
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func row(_ it: StudyItem) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(it.front).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(it.displayMeaning ?? "chưa có nghĩa").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(statusText(it)).font(.caption2).foregroundStyle(.secondary)
                if it.srs.lapses > 0 { Text("quên ×\(it.srs.lapses)").font(.caption2).foregroundStyle(.orange) }
            }
        }
        .opacity(it.active && !it.suspended ? 1 : 0.55)
    }

    @ViewBuilder
    private var detail: some View {
        if let id = selection, let it = state.item(id) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(it.front).font(.system(size: 22, weight: .semibold)).textSelection(.enabled)
                        SpeakButton(text: it.front)
                    }
                    if let m = it.card?.meaningVI.nilIfEmpty { Text(m).font(.system(size: 15, weight: .medium)) }
                    if let h = it.hint { Text("Bạn ghi: " + h).font(.caption).foregroundStyle(.secondary) }
                    Text(statusText(it) + " · đã ôn \(it.srs.reps) lần · quên \(it.srs.lapses) lần")
                        .font(.caption).foregroundStyle(.secondary)
                    if let card = it.card {
                        CardDetail(card: card)
                        if let m = card.model { Text("Soạn bởi \(m)").font(.caption2).foregroundStyle(.tertiary) }
                    } else if state.generating.contains(it.id) {
                        HStack { ProgressView().controlSize(.small); Text("AI đang soạn…") }
                    } else {
                        if let e = it.cardError { Text(e).font(.caption).foregroundStyle(.red) }
                        Button("Soạn thẻ AI") { Task { await state.generateCard(for: it.id, force: true) } }
                    }
                    HStack {
                        Button("Soạn lại thẻ AI") { Task { await state.generateCard(for: it.id, force: true) } }
                            .disabled(state.generating.contains(it.id))
                        Button(it.suspended ? "Tiếp tục nhắc" : "Tạm dừng nhắc") { state.toggleSuspended(it.id) }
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
                Image(systemName: "text.book.closed").font(.system(size: 30)).foregroundStyle(.secondary)
                Text("Chọn một cụm để xem cách dùng").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                                    Spacer()
                                    SpeakButton(text: l.text)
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
