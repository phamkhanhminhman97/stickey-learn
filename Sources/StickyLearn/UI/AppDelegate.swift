import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private(set) var state: AppState!
    private var controllers: [UUID: NoteWindowController] = [:]
    private var cards: CardController!
    private var reminders: ReminderCenter!
    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()
    private let allNotesMenu = NSMenu()
    private var settingsWindow: NSWindow?
    private var itemsWindow: NSWindow?
    private var scheduleWindow: NSWindow?
    private var observers: [NSObjectProtocol] = []

    // MARK: Khởi động và thoát

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let id = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter { $0 != NSRunningApplication.current }
            if let other = others.first {
                other.activate()
                NSApp.terminate(nil)
                return
            }
        }
        state = AppState(store: JSONStore(directory: JSONStore.defaultDirectory()))
        cards = CardController(state: state)
        reminders = ReminderCenter(state: state, cards: cards)
        NSApp.setActivationPolicy(state.settings.showInDock ? .regular : .accessory)
        buildMainMenu()
        buildStatusItem()

        observers.append(NotificationCenter.default.addObserver(forName: .stickyNotesStructureChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.syncWindows() }
        })

        if state.data.notes.isEmpty { createWelcomeNote() }
        state.reconcileNow()
        // Bộ nhắc và soạn thẻ nền chạy trước, để cửa sổ nào hỏng cũng không chặn chúng.
        reminders.start()
        syncWindows()
        NSApp.activate(ignoringOtherApps: true)
        if let msg = state.loadMessage { alert("Dữ liệu StickyLearn", msg) }
    }

    func applicationWillTerminate(_ notification: Notification) {
        reminders?.stop()
        state?.prepareToTerminate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let n = state.data.notes.max(by: { $0.updatedAt < $1.updatedAt }) {
                state.setOpen(n.id, true)
            } else {
                createNote(study: false)
            }
        }
        return true
    }

    // MARK: Cửa sổ ghi chú

    private func actions(for id: UUID) -> NoteActions {
        NoteActions(
            newNote: { [weak self] in self?.createNote(study: false) },
            setColor: { [weak self] c in self?.state.setColor(id, c) },
            togglePin: { [weak self] in
                guard let n = self?.state.note(id) else { return }
                self?.state.setPinned(id, !n.isPinned)
            },
            toggleStudy: { [weak self] in
                guard let n = self?.state.note(id) else { return }
                self?.state.setStudy(id, !n.studyEnabled)
            },
            explain: { [weak self] in self?.explain(noteID: id) },
            studyNow: { [weak self] in self?.cards.startSession(near: self?.controllers[id]?.window?.frame) },
            showSchedule: { [weak self] in self?.showSchedule(nil) })
    }

    func openNote(_ id: UUID) {
        guard let note = state.note(id) else { return }
        if let c = controllers[id] {
            c.present()
            return
        }
        let c = NoteWindowController(note: note, state: state, actions: actions(for: id))
        c.onClose = { [weak self] id in self?.noteClosed(id) }
        controllers[id] = c
        if !note.isOpen { state.setOpen(id, true) }
        c.present()
    }

    /// Làm cửa sổ khớp với dữ liệu: ghi chú đang mở thì có cửa sổ, đã đóng hoặc đã xoá thì bỏ cửa sổ.
    private func syncWindows() {
        let live = Set(state.data.notes.map { $0.id })
        for (id, c) in controllers where !live.contains(id) || state.note(id)?.isOpen == false {
            c.onClose = nil
            c.window?.close()
            controllers[id] = nil
        }
        for n in state.data.notes where n.isOpen && controllers[n.id] == nil {
            openNote(n.id)
        }
        refreshAllNotesMenu()
    }

    private func noteClosed(_ id: UUID) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.controllers[id] = nil
            if let n = self.state.note(id), n.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.state.deleteNote(id)
            } else {
                self.state.setOpen(id, false)
            }
        }
    }

    func createNote(study: Bool, text: String = "") {
        let n = state.addNote(text: text, study: study)
        openNote(n.id)
    }

    private func createWelcomeNote() {
        let text = [
            "Chào bạn! Đây là sticky học tiếng Anh.",
            "",
            "• Mỗi dòng là một cụm cần nhớ: viết cụm tiếng Anh, cách ra, rồi nghĩa tiếng Việt.",
            "• Nút 🎓 ở góc trên bật chế độ học: app nhắc từng cụm và cho cách dùng, ví dụ, lỗi hay sai.",
            "• Đặt con trỏ ở một dòng rồi bấm ⌘L để xem giải thích. Gõ một ý tiếng Việt rồi ⌘L để xem cách nói tiếng Anh.",
            "",
            "take my kids to school        đưa con đi học",
            "It depends.        Tuỳ",
            "in a while        lâu rồi",
        ].joined(separator: "\n")
        _ = state.addNote(text: text, study: true, isOpen: true)
    }

    private func keyController() -> NoteWindowController? {
        for w in [NSApp.keyWindow, NSApp.mainWindow] {
            if let w, let c = controllers.values.first(where: { $0.window === w }) { return c }
        }
        return nil
    }

    private func explain(noteID: UUID) {
        guard let c = controllers[noteID] else { return }
        cards.explainText(c.textForExplain(), noteID: noteID, near: c.window?.frame)
    }

    // MARK: Hành động từ menu

    @objc func newNoteAction(_ sender: Any?) { createNote(study: false) }
    @objc func newStudyNoteAction(_ sender: Any?) { createNote(study: true) }
    @objc func studyNowAction(_ sender: Any?) { cards.startSession() }
    @objc func remindNowAction(_ sender: Any?) { reminders.remindNow() }

    @objc func explainAction(_ sender: Any?) {
        guard let c = keyController() else { NSSound.beep(); return }
        cards.explainText(c.textForExplain(), noteID: c.noteID, near: c.window?.frame)
    }

    @objc func toggleStudyAction(_ sender: Any?) {
        guard let c = keyController(), let n = state.note(c.noteID) else { return }
        state.setStudy(n.id, !n.studyEnabled)
    }

    @objc func togglePinAction(_ sender: Any?) {
        guard let c = keyController(), let n = state.note(c.noteID) else { return }
        state.setPinned(n.id, !n.isPinned)
    }

    @objc func setColorAction(_ sender: NSMenuItem) {
        guard let c = keyController(), let raw = sender.representedObject as? String, let color = NoteColor(rawValue: raw) else { return }
        state.setColor(c.noteID, color)
    }

    @objc func biggerFontAction(_ sender: Any?) { keyController()?.changeFont(by: 1) }
    @objc func smallerFontAction(_ sender: Any?) { keyController()?.changeFont(by: -1) }

    @objc func deleteNoteAction(_ sender: Any?) {
        guard let c = keyController(), let n = state.note(c.noteID) else { return }
        let a = NSAlert()
        a.messageText = "Xoá ghi chú này?"
        a.informativeText = "\"\(n.title)\" sẽ bị xoá hẳn. Các cụm học từ ghi chú này sẽ ngừng được nhắc (lịch sử ôn vẫn giữ)."
        a.addButton(withTitle: "Xoá")
        a.addButton(withTitle: "Huỷ")
        a.alertStyle = .warning
        if a.runModal() == .alertFirstButtonReturn { state.deleteNote(n.id) }
    }

    @objc func toggleNoteOpenAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID, let n = state.note(id) else { return }
        if n.isOpen && controllers[id] != nil {
            state.setOpen(id, false)
        } else {
            state.setOpen(id, true)
            openNote(id)
        }
    }

    @objc func pauseAction(_ sender: NSMenuItem) {
        let hours = sender.tag
        if hours == 0 {
            state.pause(until: nil)
        } else if hours < 0 {
            let cal = state.settings.calendar
            state.pause(until: cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()))
        } else {
            state.pause(until: Date().addingTimeInterval(Double(hours) * 3600))
        }
    }

    @objc func pasteAsNoteAction(_ sender: Any?) {
        guard let s = NSPasteboard.general.string(forType: .string),
              !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { NSSound.beep(); return }
        let n = state.addNote(text: s, study: ImportedNote.looksLikeVocabulary(s))
        openNote(n.id)
    }

    @objc func showAbout(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc func showSettings(_ sender: Any?) {
        if settingsWindow == nil {
            let view = SettingsView(
                state: state,
                onImportStickies: { [weak self] in self?.importStickies(nil) },
                onRemindNow: { [weak self] in self?.reminders.remindNow() },
                onShowSchedule: { [weak self] in self?.showSchedule(nil) },
                onChanged: { [weak self] in self?.applySettings() })
            let w = NSWindow(contentViewController: NSHostingController(rootView: view))
            w.title = "Cài đặt StickyLearn"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        // Không để ô giờ nhắc nhận focus sẵn: gõ nhầm phím sẽ đổi giờ nhắc.
        DispatchQueue.main.async { [weak self] in self?.settingsWindow?.makeFirstResponder(nil) }
    }

    @objc func showItems(_ sender: Any?) {
        if itemsWindow == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: ItemsView(state: state, onShowItem: { [weak self] in self?.cards.showItem($0) })))
            w.title = "Danh sách cụm"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            w.titlebarAppearsTransparent = true
            w.backgroundColor = Theme.paper
            w.appearance = NSAppearance(named: .aqua)
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 860, height: 580))
            w.center()
            itemsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        itemsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc func showSchedule(_ sender: Any?) {
        if scheduleWindow == nil {
            let view = ScheduleView(
                state: state,
                onStudyNow: { [weak self] in self?.cards.startSession() },
                onRemindNow: { [weak self] in self?.reminders.remindNow() },
                onOpenSettings: { [weak self] in self?.showSettings(nil) },
                onShowItem: { [weak self] in self?.cards.showItem($0) })
            let w = NSWindow(contentViewController: NSHostingController(rootView: view))
            w.title = "Lịch nhắc"
            w.styleMask = [.titled, .closable, .miniaturizable]
            w.titlebarAppearsTransparent = true
            w.backgroundColor = Theme.paper
            w.appearance = NSAppearance(named: .aqua)
            w.isReleasedWhenClosed = false
            w.center()
            scheduleWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        scheduleWindow?.makeKeyAndOrderFront(nil)
    }

    private func applySettings() {
        let policy: NSApplication.ActivationPolicy = state.settings.showInDock ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
    }

    // MARK: Nhập từ Stickies

    @objc func importStickies(_ sender: Any?) {
        do {
            finishImport(try StickiesImporter.load())
        } catch StickiesImporter.ImportError.noPermission {
            showImportHelp()
        } catch {
            alert("Nhập từ Stickies", ((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
                  + "\n\nBạn có thể mở Stickies, chọn từng ghi chú, ⌘A rồi ⌘C, sau đó trong StickyLearn chọn Ghi chú > Dán clipboard thành ghi chú mới.")
        }
    }

    private func finishImport(_ list: [ImportedNote]) {
        let added = state.importNotes(list)
        let skipped = list.count - added
        alert("Nhập từ Stickies", added > 0
              ? "Đã nhập \(added) ghi chú" + (skipped > 0 ? " (bỏ qua \(skipped) ghi chú trùng hoặc rỗng)." : ".")
                + " Ghi chú nào có dạng cụm + nghĩa đã được bật 🎓 sẵn; các ghi chú khác bạn bật khi cần."
              : "Không có ghi chú mới để nhập (tìm thấy \(list.count), đều trùng hoặc rỗng).")
    }

    private func showImportHelp() {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "macOS chưa cho StickyLearn đọc dữ liệu Stickies"
        a.informativeText = """
        Cách 1: bấm "Chọn thư mục…" rồi chọn thư mục Stickies (~/Library/Containers/com.apple.Stickies/Data/Library/Stickies); nếu macOS hỏi quyền truy cập dữ liệu của app khác thì chọn Cho phép.
        Cách 2: System Settings > Privacy & Security > Full Disk Access, bật StickyLearn rồi nhập lại.
        Cách 3: trong Stickies bấm ⌘A, ⌘C ở từng ghi chú, rồi ở đây chọn Ghi chú > Dán clipboard thành ghi chú mới.
        """
        a.addButton(withTitle: "Chọn thư mục…")
        a.addButton(withTitle: "Mở cài đặt Full Disk Access")
        a.addButton(withTitle: "Để sau")
        switch a.runModal() {
        case .alertFirstButtonReturn:
            let p = NSOpenPanel()
            p.canChooseDirectories = true
            p.canChooseFiles = false
            p.showsHiddenFiles = true
            p.directoryURL = StickiesImporter.defaultDirectory
            p.message = "Chọn thư mục chứa các ghi chú Stickies"
            if p.runModal() == .OK, let url = p.url {
                do { finishImport(try StickiesImporter.load(from: url)) } catch {
                    alert("Nhập từ Stickies", (error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
                }
            }
        case .alertSecondButtonReturn:
            if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") { NSWorkspace.shared.open(u) }
        default:
            break
        }
    }

    private func alert(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.addButton(withTitle: "OK")
        a.runModal()
    }

    // MARK: Menu chính

    private func menuItem(_ title: String, _ action: Selector?, _ key: String = "",
                          _ mods: NSEvent.ModifierFlags = [.command]) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        if !key.isEmpty { i.keyEquivalentModifierMask = mods }
        return i
    }

    private func buildMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let app = NSMenu()
        app.addItem(menuItem("Giới thiệu StickyLearn", #selector(showAbout(_:))))
        app.addItem(.separator())
        app.addItem(menuItem("Cài đặt…", #selector(showSettings(_:)), ","))
        app.addItem(.separator())
        app.addItem(menuItem("Ẩn StickyLearn", #selector(NSApplication.hide(_:)), "h"))
        app.addItem(menuItem("Ẩn các ứng dụng khác", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        app.addItem(menuItem("Hiện tất cả", #selector(NSApplication.unhideAllApplications(_:))))
        app.addItem(.separator())
        app.addItem(menuItem("Thoát StickyLearn", #selector(NSApplication.terminate(_:)), "q"))
        appItem.submenu = app
        main.addItem(appItem)

        let noteItem = NSMenuItem()
        let note = NSMenu(title: "Ghi chú")
        note.addItem(menuItem("Ghi chú mới", #selector(newNoteAction(_:)), "n"))
        note.addItem(menuItem("Ghi chú học mới", #selector(newStudyNoteAction(_:)), "n", [.command, .shift]))
        note.addItem(menuItem("Đóng ghi chú", #selector(NSWindow.performClose(_:)), "w"))
        note.addItem(menuItem("Xoá ghi chú…", #selector(deleteNoteAction(_:))))
        note.addItem(.separator())
        let all = NSMenuItem(title: "Tất cả ghi chú", action: nil, keyEquivalent: "")
        allNotesMenu.delegate = self
        all.submenu = allNotesMenu
        note.addItem(all)
        note.addItem(.separator())
        note.addItem(menuItem("Nhập từ Stickies…", #selector(importStickies(_:))))
        note.addItem(menuItem("Dán clipboard thành ghi chú mới", #selector(pasteAsNoteAction(_:))))
        noteItem.submenu = note
        main.addItem(noteItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Sửa")
        edit.addItem(menuItem("Hoàn tác", Selector(("undo:")), "z"))
        edit.addItem(menuItem("Làm lại", Selector(("redo:")), "z", [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(menuItem("Cắt", #selector(NSText.cut(_:)), "x"))
        edit.addItem(menuItem("Sao chép", #selector(NSText.copy(_:)), "c"))
        edit.addItem(menuItem("Dán", #selector(NSText.paste(_:)), "v"))
        edit.addItem(menuItem("Chọn tất cả", #selector(NSText.selectAll(_:)), "a"))
        edit.addItem(.separator())
        let find = menuItem("Tìm…", #selector(NSResponder.performTextFinderAction(_:)), "f")
        find.tag = Int(NSTextFinder.Action.showFindInterface.rawValue)
        edit.addItem(find)
        editItem.submenu = edit
        main.addItem(editItem)

        let studyItem = NSMenuItem()
        let study = NSMenu(title: "Học")
        study.addItem(menuItem("Học ngay", #selector(studyNowAction(_:)), "s", [.command, .option]))
        study.addItem(menuItem("Lịch nhắc…", #selector(showSchedule(_:)), "r", [.command, .option]))
        study.addItem(menuItem("Giải thích dòng / nói tiếng Anh thế nào", #selector(explainAction(_:)), "l"))
        study.addItem(menuItem("Bật hoặc tắt học cho ghi chú này", #selector(toggleStudyAction(_:)), "l", [.command, .option]))
        study.addItem(.separator())
        study.addItem(menuItem("Danh sách cụm…", #selector(showItems(_:)), "i", [.command, .option]))
        study.addItem(menuItem("Nhắc thử ngay", #selector(remindNowAction(_:))))
        studyItem.submenu = study
        main.addItem(studyItem)

        let formatItem = NSMenuItem()
        let format = NSMenu(title: "Định dạng")
        let colors = NSMenu()
        for (i, c) in NoteColor.allCases.enumerated() {
            let mi = menuItem(c.displayName, #selector(setColorAction(_:)), String(i + 1))
            mi.representedObject = c.rawValue
            colors.addItem(mi)
        }
        let colorItem = NSMenuItem(title: "Màu", action: nil, keyEquivalent: "")
        colorItem.submenu = colors
        format.addItem(colorItem)
        format.addItem(menuItem("Luôn nổi trên cùng", #selector(togglePinAction(_:)), "f", [.command, .option]))
        format.addItem(.separator())
        format.addItem(menuItem("Chữ lớn hơn", #selector(biggerFontAction(_:)), "=", [.command]))
        format.addItem(menuItem("Chữ nhỏ hơn", #selector(smallerFontAction(_:)), "-", [.command]))
        formatItem.submenu = format
        main.addItem(formatItem)

        let windowItem = NSMenuItem()
        let window = NSMenu(title: "Cửa sổ")
        window.addItem(menuItem("Thu nhỏ", #selector(NSWindow.performMiniaturize(_:)), "m"))
        window.addItem(menuItem("Đưa tất cả lên trước", #selector(NSApplication.arrangeInFront(_:))))
        windowItem.submenu = window
        main.addItem(windowItem)
        NSApp.windowsMenu = window

        NSApp.mainMenu = main
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        let sel = item.action
        let c = keyController()
        let note = c.flatMap { state.note($0.noteID) }
        if sel == #selector(explainAction(_:)) || sel == #selector(deleteNoteAction(_:)) || sel == #selector(biggerFontAction(_:))
            || sel == #selector(smallerFontAction(_:)) { return c != nil }
        if sel == #selector(toggleStudyAction(_:)) {
            item.state = (note?.studyEnabled ?? false) ? .on : .off
            return c != nil
        }
        if sel == #selector(togglePinAction(_:)) {
            item.state = (note?.isPinned ?? false) ? .on : .off
            return c != nil
        }
        if sel == #selector(setColorAction(_:)) {
            item.state = (item.representedObject as? String) == note?.color.rawValue ? .on : .off
            return c != nil
        }
        return true
    }

    // MARK: Thanh trạng thái

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let b = item.button {
            let img = NSImage(systemSymbolName: "note.text", accessibilityDescription: "StickyLearn")
            img?.isTemplate = true
            b.image = img
        }
        statusMenu.delegate = self
        item.menu = statusMenu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === statusMenu { rebuildStatusMenu() }
        if menu === allNotesMenu { refreshAllNotesMenu() }
    }

    private func refreshAllNotesMenu() {
        allNotesMenu.removeAllItems()
        if state.data.notes.isEmpty {
            let none = NSMenuItem(title: "Chưa có ghi chú", action: nil, keyEquivalent: "")
            none.isEnabled = false
            allNotesMenu.addItem(none)
            return
        }
        for n in state.data.notes.sorted(by: { $0.updatedAt > $1.updatedAt }) {
            let mi = NSMenuItem(title: (n.studyEnabled ? "🎓 " : "") + n.title, action: #selector(toggleNoteOpenAction(_:)), keyEquivalent: "")
            mi.representedObject = n.id
            mi.state = n.isOpen ? .on : .off
            allNotesMenu.addItem(mi)
        }
    }

    private func rebuildStatusMenu() {
        let m = statusMenu
        m.removeAllItems()
        let c = state.counts()
        m.addItem(menuItem("Học ngay · \(c.due) đến hạn, \(c.fresh) mới", #selector(studyNowAction(_:))))
        m.addItem(menuItem("Lịch nhắc…", #selector(showSchedule(_:))))
        m.addItem(menuItem("Ghi chú mới", #selector(newNoteAction(_:))))
        m.addItem(menuItem("Ghi chú học mới", #selector(newStudyNoteAction(_:))))
        m.addItem(.separator())
        var infoText = state.reminderStatusText()
        if state.settings.reminders.enabled, state.pausedUntil == nil, let next = state.upcomingReminders(limit: 1).first {
            infoText = "Lần nhắc tới: " + state.reminderTimeText(next.at)
        }
        let info = NSMenuItem(title: infoText, action: nil, keyEquivalent: "")
        info.isEnabled = false
        m.addItem(info)
        let pause = NSMenu()
        for (title, tag) in [("1 giờ", 1), ("3 giờ", 3), ("Đến hết hôm nay", -1)] {
            let mi = menuItem(title, #selector(pauseAction(_:)))
            mi.tag = tag
            pause.addItem(mi)
        }
        if state.pausedUntil != nil {
            pause.addItem(.separator())
            let off = menuItem("Bỏ tạm dừng", #selector(pauseAction(_:)))
            off.tag = 0
            pause.addItem(off)
        }
        let pauseItem = NSMenuItem(title: "Tạm dừng nhắc", action: nil, keyEquivalent: "")
        pauseItem.submenu = pause
        m.addItem(pauseItem)
        let ai: String
        switch state.aiStatus {
        case .unknown: ai = state.settings.aiEnabled ? "AI: chưa gọi trong phiên này" : "AI: đang tắt"
        case .ok: ai = "AI: đã kết nối (\(state.settings.model))"
        case .down: ai = "AI: không kết nối được proxy"
        }
        let aiItem = NSMenuItem(title: ai, action: nil, keyEquivalent: "")
        aiItem.isEnabled = false
        m.addItem(aiItem)
        m.addItem(.separator())
        let all = NSMenuItem(title: "Tất cả ghi chú", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for n in state.data.notes.sorted(by: { $0.updatedAt > $1.updatedAt }) {
            let mi = NSMenuItem(title: (n.studyEnabled ? "🎓 " : "") + n.title, action: #selector(toggleNoteOpenAction(_:)), keyEquivalent: "")
            mi.representedObject = n.id
            mi.state = n.isOpen ? .on : .off
            sub.addItem(mi)
        }
        all.submenu = sub
        m.addItem(all)
        m.addItem(menuItem("Danh sách cụm…", #selector(showItems(_:))))
        m.addItem(menuItem("Cài đặt…", #selector(showSettings(_:))))
        m.addItem(.separator())
        m.addItem(menuItem("Thoát StickyLearn", #selector(NSApplication.terminate(_:))))
    }
}
