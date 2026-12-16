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
    /// Số dòng đã tích bên lề (đang nhớ hoặc đã thuộc).
    @Published var knownCount = 0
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
                    .foregroundColor(Color(nsColor: Theme.ink).opacity(0.72))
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
        .foregroundColor(Color(nsColor: Theme.ink).opacity(0.72))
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

/// Nút chính của ghi chú: nền mực tím, chữ giấy.
struct InkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Color(nsColor: Theme.paper))
            .padding(.horizontal, 12)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(nsColor: Theme.ink).opacity(configuration.isPressed ? 0.8 : 1)))
            .contentShape(Rectangle())
    }
}

struct NoteFooter: View {
    @ObservedObject var chrome: NoteChrome

    var body: some View {
        HStack(spacing: 12) {
            Button("\(chrome.itemCount) cụm") { chrome.actions.showSchedule() }
                .buttonStyle(.plain)
                .help("Xem lịch nhắc: cụm nào được nhắc lúc nào")
            if chrome.dueCount > 0 {
                Text("\(chrome.dueCount) đến hạn").fontWeight(.semibold).foregroundColor(Color(nsColor: Theme.red))
            }
            if chrome.knownCount > 0 {
                Text("\(chrome.knownCount) đã tích").foregroundColor(Color(nsColor: Theme.inkSoft))
            }
            Spacer(minLength: 8)
            Button("Giải thích dòng") { chrome.actions.explain() }
                .buttonStyle(.plain)
                .foregroundColor(Color(nsColor: Theme.inkSoft))
                .help("Giải thích dòng đang đặt con trỏ (hoặc phần đang bôi đen)")
            Button("Ôn ngay") { chrome.actions.studyNow() }
                .buttonStyle(InkButtonStyle())
        }
        .font(.system(size: 12))
        .foregroundColor(Color(nsColor: Theme.ink))
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(height: NoteFooter.height)
        .background(Color.black.opacity(0.045))
        .background(Color(nsColor: chrome.color.background))
        .environment(\.colorScheme, .light)
    }

    static let height: CGFloat = 36
}

/// Dấu bút đỏ bên lề một dòng cụm.
enum LineMark: Equatable {
    /// Tích: đang nhớ.
    case known
    /// Hai tích: đã thuộc (tự gõ đúng ở 3 ngày khác nhau).
    case mastered
    /// Tích ngắn: còn chập chờn (lần gần nhất Khó hoặc Quên, hoặc đang học lại).
    case shaky
    /// Khoanh đỏ: đến hạn ôn.
    case due
    /// Chữ "mới": chưa ôn lần nào.
    case fresh
    /// Chữ "chờ": trùng lỗi đang chờ kiểm trong Sổ lỗi, tạm không nhắc.
    case waiting
    /// Gạch chéo: lần ôn này quên (chỉ dùng trong Lịch nhắc).
    case forgot
}

struct LineStyle: Equatable {
    var mark: LineMark?
    var hintStart: Int?
    var tip = false
    var entry = false
}

/// Thanh cuộn không vẽ rãnh trắng lên trang giấy; núm là một vạch mực mảnh, nhạt.
final class PaperScroller: NSScroller {
    override func drawKnobSlot(in slotRect: NSRect, highlight flag: Bool) {}

    override func drawKnob() {
        let r = rect(for: .knob).insetBy(dx: 0, dy: 3)
        guard r.height > 0 else { return }
        let w: CGFloat = 6
        let k = NSRect(x: r.midX - w / 2, y: r.minY, width: w, height: r.height)
        Theme.ink.withAlphaComponent(0.25).setFill()
        NSBezierPath(roundedRect: k, xRadius: w / 2, yRadius: w / 2).fill()
    }
}

/// Ô soạn của ghi chú: trang vở có dòng kẻ, lề đỏ, và dấu bút đỏ cho từng dòng cụm.
/// Chỉ vẽ thêm; chữ vẫn là chữ trơn người học gõ, không đổi chút nào khi lưu.
final class NoteTextView: NSTextView {
    static let gutter: CGFloat = 44
    var styles: [LineStyle] = [] { didSet { if styles != oldValue { needsDisplay = true } } }
    var rowHeight: CGFloat = 28 { didSet { if rowHeight != oldValue { needsDisplay = true } } }
    var showsMargin = false {
        didSet {
            guard showsMargin != oldValue else { return }
            updateExclusion()
            needsDisplay = true
        }
    }

    func updateExclusion() {
        let w = Self.gutter - textContainerInset.width
        textContainer?.exclusionPaths = showsMargin ? [NSBezierPath(rect: NSRect(x: 0, y: 0, width: w, height: 10_000_000))] : []
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let lm = layoutManager, let tc = textContainer else { return }
        let origin = textContainerOrigin
        Theme.rule.setFill()
        var bottom = origin.y
        lm.enumerateLineFragments(forGlyphRange: lm.glyphRange(for: tc)) { r, _, _, _, _ in
            let y = (r.maxY + origin.y).rounded()
            NSRect(x: self.bounds.minX, y: y - 1, width: self.bounds.width, height: 1).fill()
            bottom = y
        }
        let extra = lm.extraLineFragmentRect
        if !extra.isEmpty { bottom = (extra.maxY + origin.y).rounded() }
        var y = bottom + rowHeight
        let limit = max(bounds.maxY, enclosingScrollView?.contentView.bounds.maxY ?? 0)
        while y < limit {
            NSRect(x: bounds.minX, y: y - 1, width: bounds.width, height: 1).fill()
            y += rowHeight
        }
        guard showsMargin else { return }
        Theme.red.withAlphaComponent(0.45).setFill()
        NSRect(x: Self.gutter - 1, y: bounds.minY, width: 1, height: max(bounds.height, limit)).fill()
        drawMarks(lm, origin)
    }

    private func drawMarks(_ lm: NSLayoutManager, _ origin: NSPoint) {
        let ns = string as NSString
        let xHeight = (font ?? NSFont.systemFont(ofSize: 14)).xHeight
        var loc = 0
        for st in styles {
            guard loc < ns.length else { break }
            let line = ns.lineRange(for: NSRange(location: loc, length: 0))
            defer { loc = NSMaxRange(line) }
            guard let mark = st.mark else { continue }
            let gi = lm.glyphIndexForCharacter(at: line.location)
            let frag = lm.lineFragmentRect(forGlyphAt: gi, effectiveRange: nil)
            let base = lm.location(forGlyphAt: gi).y
            let cy = origin.y + frag.minY + base - xHeight * 0.55
            draw(mark, center: NSPoint(x: Self.gutter / 2, y: cy))
            if mark == .due {
                var end = NSMaxRange(line)
                while end > line.location, let u = UnicodeScalar(ns.character(at: end - 1)),
                      CharacterSet.whitespacesAndNewlines.contains(u) { end -= 1 }
                if end > line.location {
                    let used = lm.lineFragmentUsedRect(forGlyphAt: lm.glyphIndexForCharacter(at: end - 1), effectiveRange: nil)
                    let lastBase = lm.location(forGlyphAt: lm.glyphIndexForCharacter(at: end - 1)).y
                    label("đến hạn", at: NSPoint(x: origin.x + used.maxX + 10, y: origin.y + used.minY + lastBase - xHeight * 0.55),
                          color: Theme.red, centered: false)
                }
            }
        }
    }

    private func draw(_ mark: LineMark, center c: NSPoint) {
        let pen = NSBezierPath()
        pen.lineWidth = 1.9
        pen.lineCapStyle = .round
        pen.lineJoinStyle = .round
        func tick(_ dx: CGFloat, short: Bool) {
            pen.move(to: NSPoint(x: c.x - 7 + dx, y: c.y - 0.5))
            pen.line(to: NSPoint(x: c.x - 2.5 + dx, y: c.y + 4))
            pen.line(to: short ? NSPoint(x: c.x + 1.5 + dx, y: c.y + 0.5) : NSPoint(x: c.x + 7.5 + dx, y: c.y - 6.5))
        }
        switch mark {
        case .known: tick(0, short: false)
        case .mastered: tick(-3, short: false); tick(3, short: false)
        case .shaky: tick(1, short: true)
        case .due: pen.appendOval(in: NSRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14))
        case .forgot:
            pen.move(to: NSPoint(x: c.x - 5, y: c.y - 5)); pen.line(to: NSPoint(x: c.x + 5, y: c.y + 5))
            pen.move(to: NSPoint(x: c.x + 5, y: c.y - 5)); pen.line(to: NSPoint(x: c.x - 5, y: c.y + 5))
        case .fresh: label("mới", at: c, color: Theme.red, centered: true); return
        case .waiting: label("chờ", at: c, color: Theme.ink, centered: true); return
        }
        Theme.red.setStroke()
        pen.stroke()
    }

    private func label(_ text: String, at p: NSPoint, color: NSColor, centered: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 10.5, weight: .semibold), .foregroundColor: color]
        let size = (text as NSString).size(withAttributes: attrs)
        let x = centered ? p.x - size.width / 2 : p.x
        (text as NSString).draw(at: NSPoint(x: x, y: p.y - size.height / 2), withAttributes: attrs)
    }
}

@MainActor
final class NoteWindowController: NSWindowController, NSWindowDelegate, NSTextViewDelegate {
    let noteID: UUID
    var onClose: ((UUID) -> Void)?

    private unowned let state: AppState
    private let scroll: NSScrollView
    private let textView: NoteTextView
    private let chrome = NoteChrome()
    private var clock: Timer?
    private var styledSize: CGFloat?
    private var footer: NSHostingView<NoteFooter>!
    private var applyingExternal = false
    private var observers: [NSObjectProtocol] = []
    private static var cascadeCounter = 0

    init(note: Note, state: AppState, actions: NoteActions) {
        noteID = note.id
        self.state = state
        // Khung cuộn và ô soạn bắt đầu cùng cỡ: autoresizing giữ nguyên chênh lệch ban đầu,
        // lệch nhau thì ô soạn rộng hơn cửa sổ và chữ không xuống dòng.
        let editor = NSScrollView(frame: NSRect(x: 0, y: 0, width: 340, height: 300))
        let tv = NoteTextView(frame: NSRect(origin: .zero, size: editor.contentSize))
        tv.minSize = NSSize(width: 0, height: 0)
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainer?.containerSize = NSSize(width: 340, height: CGFloat.greatestFiniteMagnitude)
        editor.documentView = tv
        scroll = editor
        textView = tv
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
        // Cụm tới hạn theo giờ, không cần ai sửa dữ liệu: mỗi phút chấm lại lề một lần.
        clock = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshCounts() }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit {
        clock?.invalidate()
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
        textView.updateExclusion()

        textView.selectedTextAttributes = [.backgroundColor: Theme.ink.withAlphaComponent(0.18)]

        scroll.drawsBackground = false
        scroll.verticalScroller = PaperScroller()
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
            footer.heightAnchor.constraint(equalToConstant: NoteFooter.height),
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
        scroll.contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: note.studyEnabled ? NoteFooter.height : 0, right: 0)

        let size = CGFloat(note.fontSize)
        if styledSize != size {
            styledSize = size
            textView.font = Theme.serif(size)
            textView.rowHeight = Self.rowHeight(size)
            let para = Self.paragraph(size)
            textView.defaultParagraphStyle = para
            textView.typingAttributes[.paragraphStyle] = para
            textView.typingAttributes[.font] = Theme.serif(size)
            if !textView.hasMarkedText(), let storage = textView.textStorage {
                let all = NSRange(location: 0, length: storage.length)
                storage.addAttribute(.paragraphStyle, value: para, range: all)
                storage.addAttribute(.font, value: Theme.serif(size), range: all)
            }
        }
        textView.textColor = Theme.ink
        textView.insertionPointColor = Theme.ink

        if !textView.hasMarkedText(), textView.string != note.text {
            applyingExternal = true
            let sel = textView.selectedRange()
            textView.string = note.text
            textView.textColor = Theme.ink
            let all = NSRange(location: 0, length: (note.text as NSString).length)
            if let f = textView.font { textView.textStorage?.addAttribute(.font, value: f, range: all) }
            textView.textStorage?.addAttribute(.paragraphStyle, value: Self.paragraph(size), range: all)
            textView.setSelectedRange(NSRange(location: min(sel.location, (note.text as NSString).length), length: 0))
            applyingExternal = false
        }
        refreshCounts()
    }

    /// Dòng kẻ của vở: mỗi hàng cao gấp đôi cỡ chữ, chữ ngồi trên dòng kẻ.
    static func rowHeight(_ size: CGFloat) -> CGFloat { (size * 2.05).rounded() }

    static func paragraph(_ size: CGFloat) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.defaultTabInterval = 36
        p.minimumLineHeight = rowHeight(size)
        p.maximumLineHeight = rowHeight(size)
        return p
    }

    func refreshCounts() {
        let now = Date()
        let mine = state.data.items.filter { Scheduler.isLive($0) && $0.sourceNoteIDs.contains(noteID) }
        chrome.itemCount = mine.count
        chrome.dueCount = mine.filter { Scheduler.isDue($0, now: now) }.count
        refreshMarks(now: now)
        chrome.knownCount = textView.styles.filter { $0.mark == .known || $0.mark == .mastered }.count
    }

    /// Chấm lề từng dòng theo trạng thái nhớ của cụm, và tô mực nhạt cho nghĩa và dòng mẹo.
    private func refreshMarks(now: Date = Date()) {
        guard let note = state.note(noteID) else { return }
        let study = note.studyEnabled
        textView.showsMargin = study
        let hidden = study ? state.hiddenItemIDs : []
        let cal = state.settings.calendar
        let byKey = Dictionary(state.data.items.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        textView.styles = NoteParser.lines(textView.string).map { l in
            switch l.kind {
            case .blank, .example: return LineStyle()
            case .tip: return LineStyle(tip: true)
            case .entry(let key):
                var st = LineStyle(hintStart: l.hintStart, entry: true)
                if study, let it = byKey[key], Scheduler.isLive(it) {
                    st.mark = Self.mark(it, hidden: hidden.contains(it.id), now: now, calendar: cal)
                }
                return st
            }
        }
        applyInk()
    }

    static func mark(_ it: StudyItem, hidden: Bool, now: Date, calendar: Calendar) -> LineMark {
        if hidden { return .waiting }
        if it.srs.phase == .new { return .fresh }
        if Scheduler.isDue(it, now: now) { return .due }
        if Mastery.isMastered(it, calendar: calendar) { return .mastered }
        if it.srs.phase == .learning || it.srs.phase == .relearning { return .shaky }
        if let g = it.srs.lastGrade, g.rawValue < Grade.good.rawValue { return .shaky }
        return .known
    }

    /// Màu là thuộc tính tạm của bộ dàn chữ; độ đậm của cụm và chữ nghiêng của dòng mẹo là thuộc tính hiển thị
    /// trong bộ chứa chữ. Chữ lưu xuống vẫn là chuỗi trơn. Không làm gì khi bộ gõ tiếng Việt đang ghép dấu.
    private func applyInk() {
        guard let lm = textView.layoutManager, let storage = textView.textStorage, !textView.hasMarkedText() else { return }
        let ns = textView.string as NSString
        let all = NSRange(location: 0, length: ns.length)
        let size = styledSize ?? CGFloat(state.note(noteID)?.fontSize ?? 14)
        let regular = Theme.serif(size), strong = Theme.serif(size, weight: .semibold), tipFont = Theme.serifItalic((size * 0.9).rounded())
        storage.beginEditing()
        storage.addAttribute(.font, value: regular, range: all)
        var at = 0
        for st in textView.styles {
            guard at < ns.length else { break }
            let line = ns.lineRange(for: NSRange(location: at, length: 0))
            at = NSMaxRange(line)
            var end = NSMaxRange(line)
            while end > line.location, let u = UnicodeScalar(ns.character(at: end - 1)), u == "\n" || u == "\r" { end -= 1 }
            if st.tip {
                storage.addAttribute(.font, value: tipFont, range: NSRange(location: line.location, length: end - line.location))
            } else if st.entry {
                let stop = line.location + min(st.hintStart ?? (end - line.location), end - line.location)
                storage.addAttribute(.font, value: strong, range: NSRange(location: line.location, length: stop - line.location))
            }
        }
        storage.endEditing()
        textView.typingAttributes[.font] = regular
        for k in [NSAttributedString.Key.foregroundColor, .underlineStyle, .underlineColor] {
            lm.removeTemporaryAttribute(k, forCharacterRange: all)
        }
        var loc = 0
        for st in textView.styles {
            guard loc < ns.length else { break }
            let line = ns.lineRange(for: NSRange(location: loc, length: 0))
            loc = NSMaxRange(line)
            var end = NSMaxRange(line)
            while end > line.location, let u = UnicodeScalar(ns.character(at: end - 1)), u == "\n" || u == "\r" { end -= 1 }
            let body = NSRange(location: line.location, length: end - line.location)
            if st.tip {
                lm.addTemporaryAttribute(.foregroundColor, value: Theme.inkSoft, forCharacterRange: body)
                continue
            }
            if let h = st.hintStart, h < body.length {
                lm.addTemporaryAttribute(.foregroundColor, value: Theme.inkSoft,
                                         forCharacterRange: NSRange(location: body.location + h, length: body.length - h))
            }
            if st.mark == .due {
                var phraseEnd = body.location + min(st.hintStart ?? body.length, body.length)
                while phraseEnd > body.location, let u = UnicodeScalar(ns.character(at: phraseEnd - 1)),
                      CharacterSet.whitespaces.contains(u) { phraseEnd -= 1 }
                let phrase = NSRange(location: body.location, length: phraseEnd - body.location)
                lm.addTemporaryAttribute(.underlineStyle, value: NSUnderlineStyle.thick.rawValue, forCharacterRange: phrase)
                lm.addTemporaryAttribute(.underlineColor, value: Theme.red, forCharacterRange: phrase)
            }
        }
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
        refreshMarks()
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
