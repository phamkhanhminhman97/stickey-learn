import AppKit
import SwiftUI

final class StickyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

struct NoteActions {
    var newNote: () -> Void = {}
    var setColor: (NoteColor) -> Void = { _ in }
    var togglePin: () -> Void = {}
    var toggleStudy: () -> Void = {}
    var explain: () -> Void = {}
    var studyNow: () -> Void = {}
    var showSchedule: () -> Void = {}
}

/// Trạng thái hiện trên thanh tiêu đề và chân của một sticky.
@MainActor
final class NoteChrome: ObservableObject {
    @Published var color: NoteColor = .yellow
    @Published var pinned = false
    @Published var study = false
    @Published var itemCount = 0
    @Published var dueCount = 0
    var actions = NoteActions()
}

struct NoteToolbar: View {
    @ObservedObject var chrome: NoteChrome

    var body: some View {
        HStack(spacing: 2) {
            icon("plus", help: "Ghi chú mới (⌘N)") { chrome.actions.newNote() }
            Menu {
                ForEach(NoteColor.allCases, id: \.self) { c in
                    Button(c.displayName) { chrome.actions.setColor(c) }
                }
            } label: {
                Image(systemName: "paintpalette").frame(width: 24, height: 24)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Đổi màu")
            icon(chrome.pinned ? "pin.fill" : "pin", help: "Luôn nổi trên các cửa sổ khác (⌥⌘F)") { chrome.actions.togglePin() }
            icon(chrome.study ? "graduationcap.fill" : "graduationcap",
                 help: chrome.study ? "Đang học từ ghi chú này (bấm để tắt)" : "Bật học: nhắc từng dòng của ghi chú này") {
                chrome.actions.toggleStudy()
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(Color.black.opacity(0.55))
        .padding(.horizontal, 6)
        .environment(\.colorScheme, .light)
    }

    private func icon(_ name: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).frame(width: 24, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

struct NoteFooter: View {
    @ObservedObject var chrome: NoteChrome

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "graduationcap.fill")
            Button("\(chrome.itemCount) cụm · \(chrome.dueCount) đến hạn") { chrome.actions.showSchedule() }
                .help("Xem lịch nhắc: cụm nào được nhắc lúc nào")
            Spacer()
            Button("Giải thích dòng") { chrome.actions.explain() }
            Button("Học ngay") { chrome.actions.studyNow() }
        }
        .font(.system(size: 11))
        .buttonStyle(.link)
        .foregroundColor(Color.black.opacity(0.6))
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Color.black.opacity(0.05))
        .environment(\.colorScheme, .light)
    }
}

@MainActor
final class NoteWindowController: NSWindowController, NSWindowDelegate, NSTextViewDelegate {
    let noteID: UUID
    var onClose: ((UUID) -> Void)?

    private unowned let state: AppState
    private let scroll: NSScrollView
    private let textView: NSTextView
    private let chrome = NoteChrome()
    private var footer: NSHostingView<NoteFooter>!
    private var applyingExternal = false
    private var observers: [NSObjectProtocol] = []
    private static var cascadeCounter = 0

    init(note: Note, state: AppState, actions: NoteActions) {
        noteID = note.id
        self.state = state
        let editor = NSTextView.scrollableTextView()
        scroll = editor
        textView = editor.documentView as! NSTextView
        let win = StickyWindow(contentRect: Self.initialRect(for: note),
                               styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                               backing: .buffered, defer: false)
        super.init(window: win)
        chrome.actions = actions
        configure(win)
        apply(note)
        observers.append(NotificationCenter.default.addObserver(forName: .stickyNoteChanged, object: nil, queue: .main) { [weak self] n in
            MainActor.assumeIsolated {
                guard let self, (n.object as? UUID) == self.noteID, let note = self.state.note(self.noteID) else { return }
                self.apply(note)
            }
        })
        observers.append(NotificationCenter.default.addObserver(forName: .stickyItemsChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshCounts() }
        })
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit {
        for o in observers { NotificationCenter.default.removeObserver(o) }
    }

    static func initialRect(for note: Note) -> NSRect {
        if let f = note.frame {
            let r = NSRect(x: f.x, y: f.y, width: max(f.w, 230), height: max(f.h, 130))
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r.insetBy(dx: 24, dy: 24)) }) { return r }
        }
        let size = NSSize(width: 340, height: 320)
        let vis = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let step = CGFloat(cascadeCounter % 8) * 28
        cascadeCounter += 1
        return NSRect(x: vis.minX + 70 + step, y: vis.maxY - size.height - 70 - step, width: size.width, height: size.height)
    }

    private func configure(_ win: StickyWindow) {
        win.delegate = self
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.hasShadow = true
        win.appearance = NSAppearance(named: .aqua)
        win.minSize = NSSize(width: 230, height: 130)
        win.tabbingMode = .disallowed
        win.collectionBehavior.insert(.fullScreenAuxiliary)
        win.standardWindowButton(.miniaturizeButton)?.isHidden = true
        win.standardWindowButton(.zoomButton)?.isHidden = true

        textView.delegate = self
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 8, height: 6)
        let para = NSMutableParagraphStyle()
        para.defaultTabInterval = 36
        textView.defaultParagraphStyle = para

        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.automaticallyAdjustsContentInsets = false

        footer = NSHostingView(rootView: NoteFooter(chrome: chrome))
        footer.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(scroll)
        container.addSubview(footer)
        // contentView phải gắn trước khi ràng buộc vào contentLayoutGuide của cửa sổ, nếu không Auto Layout ném NSGenericException.
        win.contentView = container
        let guide = win.contentLayoutGuide as? NSLayoutGuide
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: guide?.topAnchor ?? container.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            footer.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            footer.heightAnchor.constraint(equalToConstant: 26),
        ])

        let host = NSHostingView(rootView: NoteToolbar(chrome: chrome))
        host.frame = NSRect(x: 0, y: 0, width: 112, height: 28)
        let accessory = NSTitlebarAccessoryViewController()
        accessory.view = host
        accessory.layoutAttribute = .trailing
        win.addTitlebarAccessoryViewController(accessory)
    }

    /// Đưa trạng thái trong dữ liệu ra cửa sổ. Không đụng vào chữ đang gõ dở (kể cả bộ gõ tiếng Việt đang ghép dấu).
    func apply(_ note: Note) {
        chrome.color = note.color
        chrome.pinned = note.isPinned
        chrome.study = note.studyEnabled
        window?.backgroundColor = note.color.background
        window?.level = note.isPinned ? .floating : .normal
        if note.isPinned {
            window?.collectionBehavior.insert(.canJoinAllSpaces)
        } else {
            window?.collectionBehavior.remove(.canJoinAllSpaces)
        }
        footer.isHidden = !note.studyEnabled
        scroll.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: note.studyEnabled ? 26 : 0, right: 0)

        if textView.font?.pointSize != CGFloat(note.fontSize) {
            textView.font = NSFont.systemFont(ofSize: note.fontSize)
        }
        textView.textColor = Theme.ink
        textView.insertionPointColor = Theme.ink

        if !textView.hasMarkedText(), textView.string != note.text {
            applyingExternal = true
            let sel = textView.selectedRange()
            textView.string = note.text
            textView.textColor = Theme.ink
            if let f = textView.font { textView.textStorage?.addAttribute(.font, value: f, range: NSRange(location: 0, length: (note.text as NSString).length)) }
            textView.setSelectedRange(NSRange(location: min(sel.location, (note.text as NSString).length), length: 0))
            applyingExternal = false
        }
        refreshCounts()
    }

    func refreshCounts() {
        let now = Date()
        let mine = state.data.items.filter { Scheduler.isLive($0) && $0.sourceNoteIDs.contains(noteID) }
        chrome.itemCount = mine.count
        chrome.dueCount = mine.filter { Scheduler.isDue($0, now: now) }.count
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(textView)
    }

    /// Dòng đang đặt con trỏ, hoặc phần đang bôi đen.
    func textForExplain() -> String {
        let ns = textView.string as NSString
        let sel = textView.selectedRange()
        if sel.length > 0 { return ns.substring(with: sel).trimmingCharacters(in: .whitespacesAndNewlines) }
        let r = ns.lineRange(for: NSRange(location: min(sel.location, ns.length), length: 0))
        return ns.substring(with: r).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func changeFont(by delta: Double) {
        guard let n = state.note(noteID) else { return }
        state.setFontSize(noteID, n.fontSize + delta)
    }

    // MARK: NSTextViewDelegate / NSWindowDelegate

    func textDidChange(_ notification: Notification) {
        if applyingExternal { return }
        state.updateText(noteID, textView.string)
    }

    func windowDidMove(_ notification: Notification) { saveFrame() }
    func windowDidResize(_ notification: Notification) { saveFrame() }

    func windowWillClose(_ notification: Notification) {
        if state.isTerminating { return }
        onClose?(noteID)
    }

    private func saveFrame() {
        guard let f = window?.frame else { return }
        state.setFrame(noteID, Rect(x: f.origin.x, y: f.origin.y, w: f.width, h: f.height))
    }
}
