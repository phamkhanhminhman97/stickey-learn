import SwiftUI
import ServiceManagement

/// Cài đặt một trang: mấy lựa chọn hay dùng ở trên, phần kỹ thuật gấp lại trong "Nâng cao".
struct SettingsView: View {
    @ObservedObject var state: AppState
    var onImportStickies: () -> Void
    var onRemindNow: () -> Void
    var onShowSchedule: () -> Void
    var onChanged: () -> Void

    @Local private var testMessage = ""
    @Local private var testOK: Bool?
    @Local private var testing = false
    @Local private var models: [String] = []
    @Local private var keyDraft = ""
    @Local private var loginMessage = ""
    @Local private var loginTick = 0
    @Local private var confirmRegenerate = false

    /// Mức nhắc có sẵn: số lần mỗi ngày và khoảng cách tối thiểu giữa hai lần.
    private struct Preset: Hashable {
        var name: String
        var perDay: Int
        var minutes: Int
    }

    private static let presets = [
        Preset(name: "Ít", perDay: 4, minutes: 90),
        Preset(name: "Vừa", perDay: 8, minutes: 45),
        Preset(name: "Nhiều", perDay: 12, minutes: 30),
    ]
    private static let custom = Preset(name: "Tuỳ chỉnh", perDay: 0, minutes: 0)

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

    private var level: Binding<Preset> {
        Binding(
            get: {
                let r = state.settings.reminders
                return Self.presets.first { $0.perDay == r.maxPromptsPerDay && $0.minutes == r.intervalMinutes } ?? Self.custom
            },
            set: { p in
                guard p != Self.custom else { return }
                state.updateSettings {
                    $0.reminders.maxPromptsPerDay = p.perDay
                    $0.reminders.intervalMinutes = p.minutes
                }
            })
    }

    var body: some View {
        Form {
            remindersSection
            Section("Chung") {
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
                Button("Nhập ghi chú từ Stickies…") { onImportStickies() }
            }
            Section("Nâng cao") {
                DisclosureGroup("Nhắc học chi tiết") { reminderDetails }
                DisclosureGroup("AI") { aiDetails }
                DisclosureGroup("Hồ sơ học (gửi kèm cho AI)") { profileDetails }
                DisclosureGroup("Khác") { otherDetails }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 600)
        .onAppear { keyDraft = state.apiKey }
        .confirmationDialog("Soạn lại thẻ AI cho tất cả cụm?", isPresented: $confirmRegenerate) {
            Button("Soạn lại") { state.regenerateAllCards() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Các thẻ AI hiện có sẽ được tạo lại dần ở nền. Lịch ôn không đổi.")
        }
    }

    // MARK: Nhắc học

    private var remindersSection: some View {
        let r = state.settings.reminders
        return Section("Nhắc học") {
            Toggle("Nhắc học khi tôi đang ngồi máy", isOn: bindR(\.enabled))
            Picker("Mức nhắc", selection: level) {
                ForEach(Self.presets, id: \.self) { p in
                    Text("\(p.name): \(p.perDay) lần/ngày, cách nhau \(p.minutes) phút").tag(p)
                }
                if level.wrappedValue == Self.custom {
                    Text("Tuỳ chỉnh: \(r.maxPromptsPerDay) lần/ngày, cách nhau \(r.intervalMinutes) phút").tag(Self.custom)
                }
            }
            .disabled(!r.enabled)
            HStack {
                Text("Giờ nhắc")
                Spacer()
                DatePicker("Từ", selection: minutes(\.activeStartMinute), displayedComponents: .hourAndMinute).labelsHidden()
                Text("đến")
                DatePicker("Đến", selection: minutes(\.activeEndMinute), displayedComponents: .hourAndMinute).labelsHidden()
            }
            .disabled(!r.enabled)
            Stepper(value: bindR(\.maxNewPerDay), in: 0...20) {
                Text("Cụm mới mỗi ngày: \(r.maxNewPerDay)")
            }
            HStack {
                Text(statusLine).foregroundStyle(.secondary)
                Spacer()
                Button("Xem lịch nhắc") { onShowSchedule() }
            }
        }
    }

    private var statusLine: String {
        guard state.settings.reminders.enabled, state.pausedUntil == nil,
              let next = state.upcomingReminders(limit: 1).first else { return state.reminderStatusText() }
        return "Lần nhắc tới: " + state.reminderTimeText(next.at)
    }

    private var reminderDetails: some View {
        Group {
            Stepper(value: bindR(\.intervalMinutes), in: 10...240, step: 5) {
                Text("Cách nhau ít nhất \(state.settings.reminders.intervalMinutes) phút")
            }
            Stepper(value: bindR(\.maxPromptsPerDay), in: 1...30) {
                Text("Tối đa \(state.settings.reminders.maxPromptsPerDay) lần mỗi ngày")
            }
            Stepper(value: bindR(\.maxIdleMinutes), in: 1...30) {
                Text("Không nhắc nếu vắng máy quá \(state.settings.reminders.maxIdleMinutes) phút")
            }
            Stepper(value: bindR(\.warmupSeconds), in: 0...600, step: 30) {
                Text("Chờ \(state.settings.reminders.warmupSeconds) giây sau khi quay lại máy")
            }
            Stepper(value: bindR(\.autoDismissSeconds), in: 30...900, step: 30) {
                Text("Thẻ tự ẩn sau \(state.settings.reminders.autoDismissSeconds) giây nếu không đáp")
            }
            Button("Nhắc thử ngay") { onRemindNow() }
        }
    }

    // MARK: AI

    private var aiStatusText: String {
        switch state.aiStatus {
        case .unknown: return "Chưa gọi AI lần nào trong phiên này."
        case .ok: return "Lần gọi gần nhất thành công."
        case .down(let m): return "Lần gọi gần nhất lỗi: " + m
        }
    }

    private var aiDetails: some View {
        Group {
            Toggle("Dùng AI để soạn thẻ, chấm câu và dịch ý", isOn: bind(\.aiEnabled))
            TextField("Địa chỉ proxy OpenCodex", text: bind(\.baseURL))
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
            Picker("Mức suy luận", selection: bind(\.reasoningEffort)) {
                Text("Mặc định của model").tag("")
                Text("Thấp (nhanh)").tag("low")
                Text("Vừa").tag("medium")
                Text("Cao").tag("high")
            }
            SecureField("Khoá API (để trống nếu proxy không đòi)", text: $keyDraft)
                .onSubmit { state.setAPIKey(keyDraft) }
            HStack {
                Button("Kiểm tra kết nối") { runTest() }.disabled(testing)
                if testing { ProgressView().controlSize(.small) }
            }
            if !testMessage.isEmpty {
                Text(testMessage).font(.caption).foregroundStyle(testOK == true ? Color.green : Color.red)
            }
            Text(aiStatusText).font(.caption).foregroundStyle(.secondary)
            Button("Soạn lại thẻ AI cho tất cả cụm…") { confirmRegenerate = true }
        }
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

    // MARK: Hồ sơ và khác

    private var profileDetails: some View {
        Group {
            TextEditor(text: bind(\.profile))
                .font(.system(size: 12))
                .frame(minHeight: 200)
            Button("Khôi phục mặc định") { state.updateSettings { $0.profile = Settings.defaultProfile } }
        }
    }

    private var otherDetails: some View {
        Group {
            Picker("Múi giờ tính lịch nhắc", selection: bind(\.timeZoneID)) {
                Text("Việt Nam (GMT+7)").tag("Asia/Ho_Chi_Minh")
                Text("Theo múi giờ của máy").tag("system")
            }
            Stepper(value: bind(\.defaultFontSize), in: 10...28, step: 1) {
                Text("Cỡ chữ ghi chú mới: \(Int(state.settings.defaultFontSize))")
            }
            Button("Mở thư mục dữ liệu") { NSWorkspace.shared.open(state.store.directory) }
            Text(state.store.directory.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
        }
    }
}
