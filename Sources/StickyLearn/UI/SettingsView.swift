import SwiftUI
import ServiceManagement

/// Cài đặt chia bốn tab: Nhắc học (hay đổi nhất), Thẻ AI, Hồ sơ học, Chung. Phần ít khi đụng tới gấp trong "Tinh chỉnh thêm".
struct SettingsView: View {
    @ObservedObject var state: AppState
    var onImportStickies: () -> Void
    var onRemindNow: () -> Void
    var onShowSchedule: () -> Void
    var onChanged: () -> Void

    enum Tab: Hashable { case reminders, ai, profile, general }

    @Local private var tab = Tab.reminders
    @Local private var testMessage = ""
    @Local private var testOK: Bool?
    @Local private var testing = false
    @Local private var models: [String] = []
    @Local private var keyDraft = ""
    @Local private var loginMessage = ""
    @Local private var loginTick = 0
    @Local private var confirmRegenerate = false

    private func bind<T>(_ kp: WritableKeyPath<Settings, T>) -> Binding<T> {
        Binding(get: { state.settings[keyPath: kp] },
                set: { v in
                    state.updateSettings { $0[keyPath: kp] = v }
                    onChanged()
                })
    }

    private func bindR<T>(_ kp: WritableKeyPath<ReminderSettings, T>) -> Binding<T> {
        Binding(get: { state.settings.reminders[keyPath: kp] },
                set: { v in state.updateSettings { $0.reminders[keyPath: kp] = v } })
    }

    private func minutes(_ kp: WritableKeyPath<ReminderSettings, Int>) -> Binding<Date> {
        Binding(
            get: {
                let m = state.settings.reminders[keyPath: kp]
                var c = DateComponents()
                c.hour = m / 60
                c.minute = m % 60
                return Calendar.current.date(from: c) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
                state.updateSettings { $0.reminders[keyPath: kp] = m }
            })
    }

    var body: some View {
        TabView(selection: $tab) {
            remindersTab
                .tabItem { Label("Nhắc học", systemImage: "bell") }
                .tag(Tab.reminders)
            aiTab
                .tabItem { Label("Thẻ AI", systemImage: "sparkles") }
                .tag(Tab.ai)
            profileTab
                .tabItem { Label("Hồ sơ học", systemImage: "person.text.rectangle") }
                .tag(Tab.profile)
            generalTab
                .tabItem { Label("Chung", systemImage: "gearshape") }
                .tag(Tab.general)
        }
        .frame(width: 540, height: 520)
        .onAppear { keyDraft = state.apiKey }
        .confirmationDialog("Soạn lại thẻ AI cho tất cả cụm?", isPresented: $confirmRegenerate) {
            Button("Soạn lại") { state.regenerateAllCards() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Các thẻ AI hiện có sẽ được tạo lại dần ở nền. Lịch ôn không đổi.")
        }
    }

    // MARK: Tab Nhắc học

    private var remindersTab: some View {
        let r = state.settings.reminders
        return Form {
            Section {
                Toggle("Nhắc học khi tôi đang ngồi máy", isOn: bindR(\.enabled))
                HStack {
                    Text(statusLine).foregroundStyle(.secondary)
                    Spacer()
                    Button("Xem lịch nhắc") { onShowSchedule() }
                    Button("Nhắc thử ngay") { onRemindNow() }
                }
            }
            Section("Khi nào nhắc") {
                HStack {
                    Text("Giờ nhắc")
                    Spacer()
                    DatePicker("Từ", selection: minutes(\.activeStartMinute), displayedComponents: .hourAndMinute).labelsHidden()
                    Text("đến")
                    DatePicker("Đến", selection: minutes(\.activeEndMinute), displayedComponents: .hourAndMinute).labelsHidden()
                }
                Stepper(value: bindR(\.intervalMinutes), in: 5...240, step: 5) {
                    Text("Cách nhau ít nhất \(r.intervalMinutes) phút")
                }
                Stepper(value: bindR(\.maxPromptsPerDay), in: 1...60) {
                    Text("Tối đa \(r.maxPromptsPerDay) lần mỗi ngày")
                }
                Text(capacityText(r)).font(.caption).foregroundStyle(.secondary)
            }
            .disabled(!r.enabled)
            Section("Cụm đang học") {
                Stepper(value: bindR(\.maxActive), in: 3...30) {
                    Text("Học cùng lúc tối đa \(r.maxActive) cụm")
                }
                Stepper(value: bindR(\.maxNewPerDay), in: 0...20) {
                    Text("Cụm mới mỗi ngày tối đa \(r.maxNewPerDay)")
                }
                Text("Đang học = đã bắt đầu, chưa thuộc (tự gõ đúng ở 3 ngày khác nhau). Cụm mới chỉ vào khi còn chỗ.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                DisclosureGroup("Tinh chỉnh thêm") {
                    Stepper(value: bindR(\.maxIdleMinutes), in: 1...30) {
                        Text("Không nhắc nếu vắng máy quá \(r.maxIdleMinutes) phút")
                    }
                    Stepper(value: bindR(\.warmupSeconds), in: 0...600, step: 30) {
                        Text("Chờ \(r.warmupSeconds) giây sau khi quay lại máy")
                    }
                    Stepper(value: bindR(\.autoDismissSeconds), in: 30...900, step: 30) {
                        Text("Thẻ tự ẩn sau \(r.autoDismissSeconds) giây nếu không đáp")
                    }
                }
            }
            .disabled(!r.enabled)
        }
        .formStyle(.grouped)
    }

    private var statusLine: String {
        guard state.settings.reminders.enabled, state.pausedUntil == nil,
              let next = state.upcomingReminders(limit: 1).first else { return state.reminderStatusText() }
        return "Lần nhắc tới: " + state.reminderTimeText(next.at)
    }

    /// Giờ nhắc và khoảng cách quyết định trần thật của số lần mỗi ngày; nói rõ để không đặt 40 lần mà chỉ nhận được 20.
    private func capacityText(_ r: ReminderSettings) -> String {
        let cap = r.capacityPerDay
        if cap == 0 { return "Giờ bắt đầu và giờ kết thúc đang trùng nhau nên không có giờ nào để nhắc." }
        if r.maxPromptsPerDay > cap {
            return "Giờ nhắc và khoảng cách này chỉ đủ chỗ cho khoảng \(cap) lần mỗi ngày. Muốn nhiều hơn thì giảm khoảng cách hoặc mở rộng giờ nhắc."
        }
        return "Giờ nhắc và khoảng cách này đủ chỗ cho khoảng \(cap) lần mỗi ngày."
    }

    // MARK: Tab Thẻ AI

    private var aiStatusText: String {
        switch state.aiStatus {
        case .unknown: return "Chưa gọi AI lần nào trong phiên này."
        case .ok: return "Lần gọi gần nhất thành công."
        case .down(let m): return "Lần gọi gần nhất lỗi: " + m
        }
    }

    private var aiTab: some View {
        Form {
            Section {
                Toggle("Dùng AI để soạn thẻ, chấm câu và dịch ý", isOn: bind(\.aiEnabled))
                HStack {
                    TextField("Model", text: bind(\.model))
                    Menu("Chọn") {
                        ForEach(models, id: \.self) { m in
                            Button(m) { state.updateSettings { $0.model = m } }
                        }
                    }
                    .disabled(models.isEmpty)
                    .fixedSize()
                }
                HStack {
                    Button("Kiểm tra kết nối") { runTest() }.disabled(testing)
                    if testing { ProgressView().controlSize(.small) }
                    Spacer()
                }
                if !testMessage.isEmpty {
                    Text(testMessage).font(.caption).foregroundStyle(testOK == true ? Color.green : Color.red)
                }
                Text(aiStatusText).font(.caption).foregroundStyle(.secondary)
            }
            Section {
                DisclosureGroup("Kết nối nâng cao") {
                    TextField("Địa chỉ proxy OpenCodex", text: bind(\.baseURL))
                    Picker("Mức suy luận", selection: bind(\.reasoningEffort)) {
                        Text("Mặc định của model").tag("")
                        Text("Thấp (nhanh)").tag("low")
                        Text("Vừa").tag("medium")
                        Text("Cao").tag("high")
                    }
                    SecureField("Khoá API (để trống nếu proxy không đòi)", text: $keyDraft)
                        .onSubmit { state.setAPIKey(keyDraft) }
                }
            }
            Section {
                Button("Soạn lại thẻ AI cho tất cả cụm…") { confirmRegenerate = true }
            }
        }
        .formStyle(.grouped)
    }

    private func runTest() {
        state.setAPIKey(keyDraft)
        testing = true
        testMessage = ""
        Task { @MainActor in
            let r = await state.testConnection()
            testOK = r.ok
            testMessage = r.message
            if r.ok { models = await state.availableModels() }
            testing = false
        }
    }

    // MARK: Tab Hồ sơ học

    private var profileTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gửi kèm cho AI để thẻ, ví dụ và lời chấm câu sát với bạn. Sửa thoải mái.")
                .font(.callout).foregroundStyle(.secondary)
            TextEditor(text: bind(\.profile))
                .font(.system(size: 12))
                .padding(4)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            HStack {
                Spacer()
                Button("Khôi phục mặc định") { state.updateSettings { $0.profile = Settings.defaultProfile } }
            }
        }
        .padding(20)
    }

    // MARK: Tab Chung

    private func chooseStudyFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.message = "Chọn thư mục english (có NHAT-KY.md)"
        p.directoryURL = ErrorLog.folder(setting: state.settings.studyFolder)
        guard p.runModal() == .OK, let url = p.url else { return }
        state.updateSettings { $0.studyFolder = url.path }
    }

    private var generalTab: some View {
        Form {
            Section("Sổ lỗi (NHAT-KY.md)") {
                Toggle("Không nhắc thẻ trùng lỗi đang chờ kiểm", isOn: bind(\.hideErrorCards))
                HStack {
                    Text("Thư mục english")
                    Spacer()
                    Button("Chọn…") { chooseStudyFolder() }
                    if state.settings.studyFolder != nil {
                        Button("Mặc định") { state.updateSettings { $0.studyFolder = nil } }
                    }
                }
                .disabled(!state.settings.hideErrorCards)
                Text(ErrorLog.folder(setting: state.settings.studyFolder)?.path ?? "Chưa có thư mục")
                    .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                Text(state.errorLogStatus + " App chỉ đọc file này, không sửa.")
                    .font(.caption).foregroundStyle(.secondary)
                    .onAppear { state.reloadErrorLog(force: true) }
            }
            Section {
                Toggle("Mở StickyLearn khi đăng nhập", isOn: Binding(
                    get: { _ = loginTick; return SMAppService.mainApp.status == .enabled },
                    set: { on in
                        do {
                            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                            state.updateSettings { $0.launchAtLogin = on }
                            loginMessage = ""
                        } catch {
                            loginMessage = "Không đổi được: " + error.localizedDescription
                        }
                        loginTick += 1
                    }))
                if !loginMessage.isEmpty { Text(loginMessage).font(.caption).foregroundStyle(.red) }
                Toggle("Hiện biểu tượng ở Dock", isOn: bind(\.showInDock))
            }
            Section("Ghi chú") {
                Stepper(value: bind(\.defaultFontSize), in: 10...28, step: 1) {
                    Text("Cỡ chữ ghi chú mới: \(Int(state.settings.defaultFontSize))")
                }
                Button("Nhập ghi chú từ Stickies…") { onImportStickies() }
            }
            Section("Thời gian và dữ liệu") {
                Picker("Múi giờ tính lịch nhắc", selection: bind(\.timeZoneID)) {
                    Text("Việt Nam (GMT+7)").tag("Asia/Ho_Chi_Minh")
                    Text("Theo múi giờ của máy").tag("system")
                }
                Button("Mở thư mục dữ liệu") { NSWorkspace.shared.open(state.store.directory) }
                Text(state.store.directory.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
    }
}
