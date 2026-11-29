import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var state: AppState
    var onImportStickies: () -> Void
    var onRemindNow: () -> Void
    var onChanged: () -> Void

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
        TabView {
            remindersTab.tabItem { Label("Nhắc học", systemImage: "bell") }
            aiTab.tabItem { Label("AI", systemImage: "sparkles") }
            profileTab.tabItem { Label("Hồ sơ học", systemImage: "person.text.rectangle") }
            generalTab.tabItem { Label("Chung", systemImage: "gearshape") }
        }
        .frame(width: 580, height: 520)
        .onAppear { keyDraft = state.apiKey }
    }

    // MARK: Nhắc học

    private var remindersTab: some View {
        Form {
            Section {
                Toggle("Nhắc học khi tôi đang ngồi máy", isOn: bindR(\.enabled))
                Stepper(value: bindR(\.intervalMinutes), in: 10...240, step: 5) {
                    Text("Cách nhau ít nhất \(state.settings.reminders.intervalMinutes) phút")
                }
                Stepper(value: bindR(\.maxPromptsPerDay), in: 1...30) {
                    Text("Tối đa \(state.settings.reminders.maxPromptsPerDay) lần nhắc mỗi ngày")
                }
                Stepper(value: bindR(\.maxNewPerDay), in: 0...20) {
                    Text("Tối đa \(state.settings.reminders.maxNewPerDay) cụm mới mỗi ngày")
                }
            }
            Section("Giờ được nhắc") {
                DatePicker("Từ", selection: minutes(\.activeStartMinute), displayedComponents: .hourAndMinute)
                DatePicker("Đến", selection: minutes(\.activeEndMinute), displayedComponents: .hourAndMinute)
                Text("Ngoài khoảng này app im lặng. Mặc định tắt trước 22:45 theo quy tắc nghỉ của bạn.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Không làm phiền") {
                Stepper(value: bindR(\.maxIdleMinutes), in: 1...30) {
                    Text("Không nhắc nếu tôi vắng máy quá \(state.settings.reminders.maxIdleMinutes) phút")
                }
                Stepper(value: bindR(\.warmupSeconds), in: 0...600, step: 30) {
                    Text("Chờ \(state.settings.reminders.warmupSeconds) giây sau khi tôi quay lại máy")
                }
                Stepper(value: bindR(\.autoDismissSeconds), in: 30...900, step: 30) {
                    Text("Thẻ tự ẩn sau \(state.settings.reminders.autoDismissSeconds) giây nếu tôi không đáp")
                }
            }
            Section {
                Button("Nhắc thử ngay") { onRemindNow() }
                Text(state.reminderStatusText()).font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: AI

    private var statusText: String {
        switch state.aiStatus {
        case .unknown: return "Chưa gọi AI lần nào trong phiên này."
        case .ok: return "Lần gọi gần nhất thành công."
        case .down(let m): return "Lần gọi gần nhất lỗi: " + m
        }
    }

    private var aiTab: some View {
        Form {
            Section {
                Toggle("Dùng AI để soạn cách dùng, chấm câu và dịch ý", isOn: bind(\.aiEnabled))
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
            }
            Section {
                HStack {
                    Button("Kiểm tra kết nối") { runTest() }.disabled(testing)
                    if testing { ProgressView().controlSize(.small) }
                }
                if !testMessage.isEmpty {
                    Text(testMessage).font(.caption).foregroundStyle(testOK == true ? Color.green : Color.red)
                }
                Text(statusText).font(.caption).foregroundStyle(.secondary)
                Button("Soạn lại thẻ AI cho tất cả cụm…") { confirmRegenerate = true }
                Text("Mỗi yêu cầu gửi kèm hồ sơ học bên cạnh qua proxy trên máy này, không gửi nội dung ghi chú nào ngoài cụm đang xử lý.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Soạn lại thẻ AI cho tất cả cụm?", isPresented: $confirmRegenerate) {
            Button("Soạn lại") { state.regenerateAllCards() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Các thẻ AI hiện có sẽ được tạo lại dần ở nền. Lịch ôn không đổi.")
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

    // MARK: Hồ sơ

    private var profileTab: some View {
        Form {
            Section("Hồ sơ người học (gửi kèm mỗi yêu cầu AI)") {
                TextEditor(text: bind(\.profile))
                    .font(.system(size: 12))
                    .frame(minHeight: 260)
                HStack {
                    Button("Khôi phục mặc định") { state.updateSettings { $0.profile = Settings.defaultProfile } }
                    Spacer()
                }
                Text("AI dùng hồ sơ này để đặt ví dụ sát đời bạn và nhắm đúng lỗi hay gặp. Càng ngắn, rõ càng tốt. Lỗi bạn mắc khi đặt câu được app tự ghi nhận và thêm vào.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Chung

    private var generalTab: some View {
        Form {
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
                Picker("Múi giờ tính lịch nhắc", selection: bind(\.timeZoneID)) {
                    Text("Việt Nam (GMT+7)").tag("Asia/Ho_Chi_Minh")
                    Text("Theo múi giờ của máy").tag("system")
                }
                Stepper(value: bind(\.defaultFontSize), in: 10...28, step: 1) {
                    Text("Cỡ chữ ghi chú mới: \(Int(state.settings.defaultFontSize))")
                }
            }
            Section("Dữ liệu") {
                Button("Nhập ghi chú từ Stickies…") { onImportStickies() }
                Button("Mở thư mục dữ liệu") { NSWorkspace.shared.open(state.store.directory) }
                Text(state.store.directory.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                Text("Dữ liệu chỉ nằm trên máy này, tự sao lưu mỗi ngày (14 bản gần nhất).")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
