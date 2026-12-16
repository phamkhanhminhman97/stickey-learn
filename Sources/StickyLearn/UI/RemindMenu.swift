import SwiftUI

/// Hẹn giờ nhắc cho một cụm: dùng trong Lịch nhắc và Danh sách cụm (nút ⏰ và menu chuột phải).
struct RemindMenuItems: View {
    @ObservedObject var state: AppState
    let item: StudyItem
    var onShow: ((UUID) -> Void)?
    var onPickTime: (UUID) -> Void

    private var morning: String {
        let f = DateFormatter()
        f.timeZone = state.settings.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: state.tomorrowMorning())
    }

    private func after(_ minutes: Int) {
        state.setRemindAt(item.id, Date().addingTimeInterval(Double(minutes) * 60))
    }

    var body: some View {
        if let onShow {
            Button("Học cụm này ngay") { onShow(item.id) }
            Divider()
        }
        Button("Nhắc sau 30 phút") { after(30) }
        Button("Nhắc sau 1 giờ") { after(60) }
        Button("Nhắc sau 3 giờ") { after(180) }
        Button("Nhắc sáng mai \(morning)") { state.setRemindAt(item.id, state.tomorrowMorning()) }
        Button("Chọn giờ nhắc…") { onPickTime(item.id) }
        if item.remindAt != nil {
            Button("Bỏ giờ hẹn") { state.setRemindAt(item.id, nil) }
        }
        Divider()
        Button(item.suspended ? "Tiếp tục nhắc cụm này" : "Tạm dừng nhắc cụm này") { state.toggleSuspended(item.id) }
    }
}

/// Nút ⏰ cuối mỗi dòng, mở cùng menu hẹn giờ.
struct RemindButton: View {
    @ObservedObject var state: AppState
    let item: StudyItem
    var onShow: ((UUID) -> Void)?
    var onPickTime: (UUID) -> Void

    var body: some View {
        Menu {
            RemindMenuItems(state: state, item: item, onShow: onShow, onPickTime: onPickTime)
        } label: {
            Image(systemName: item.remindAt != nil ? "alarm.fill" : "alarm")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(item.remindAt != nil ? StickyStyle.red : StickyStyle.meta)
        .help("Hẹn giờ nhắc cụm này")
    }
}

/// Chọn ngày giờ nhắc cụ thể cho một cụm.
struct RemindTimeSheet: View {
    @ObservedObject var state: AppState
    let itemID: UUID
    var onClose: () -> Void
    @Local private var date = Date().addingTimeInterval(3600)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hẹn giờ nhắc").font(.headline)
            if let it = state.item(itemID) {
                Text(it.front).font(.system(size: 15, weight: .semibold))
            }
            DatePicker("Lúc", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                .environment(\.timeZone, state.settings.timeZone)
            Text("Tới giờ này app nhắc cụm này ngay khi bạn đang ngồi máy, không chờ khoảng cách giữa hai lần nhắc, kể cả ngoài giờ nhắc.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Huỷ") { onClose() }.keyboardShortcut(.cancelAction)
                Button("Hẹn") {
                    state.setRemindAt(itemID, date)
                    onClose()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 360)
        .onAppear {
            if let at = state.item(itemID)?.remindAt, at > Date() { date = at }
        }
    }
}

/// Mã cụm đang chọn giờ, để mở sheet.
struct PickTarget: Identifiable, Equatable {
    var id: UUID
}
