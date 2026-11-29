import SwiftUI
import AppKit

struct HeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct ContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

enum StickyStyle {
    static let paper = Color(nsColor: NoteColor.yellow.background)
    static let ink = Color(nsColor: Theme.ink)
    static let mute = Color(nsColor: Theme.ink).opacity(0.62)
    static let accent = Color(red: 0.72, green: 0.36, blue: 0.04)
    static let good = Color(red: 0.10, green: 0.46, blue: 0.20)
    static let bad = Color(red: 0.74, green: 0.17, blue: 0.14)
}

/// Nền kéo được cửa sổ thẻ. Thẻ là NSHostingView nên `isMovableByWindowBackground` không có tác dụng:
/// SwiftUI nhận hết cú nhấn chuột. Lớp này nằm dưới nội dung, nút và ô nhập vẫn nhận cú nhấn của chúng.
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }

    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct SpeakButton: View {
    let text: String

    var body: some View {
        Button { Speaker.shared.speak(text) } label: {
            Image(systemName: "speaker.wave.2.fill").font(.system(size: 11))
        }
        .buttonStyle(.plain)
        .foregroundColor(StickyStyle.accent)
        .help("Nghe đọc")
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(StickyStyle.mute)
    }
}

struct Chip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(Color.black.opacity(0.08)))
            .foregroundColor(StickyStyle.ink)
    }
}

struct GradeButtonStyle: ButtonStyle {
    var highlight: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(configuration.isPressed ? 0.95 : 0.6)))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(highlight ? StickyStyle.accent : Color.black.opacity(0.15), lineWidth: highlight ? 2 : 0.5))
    }
}

struct ExampleRow: View {
    let example: Card.Example

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(example.en).fixedSize(horizontal: false, vertical: true)
                if let vi = example.vi {
                    Text(vi).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            SpeakButton(text: example.en)
        }
    }
}

/// Nội dung một thẻ AI: cách dùng, ví dụ, lỗi hay gặp, cách nghe.
/// `skipBasics`: bỏ loại cụm, mẫu câu và ví dụ đầu vì thẻ gọn đã hiện sẵn (phần này là "Xem thêm").
struct CardDetail: View {
    let card: Card
    var skipBasics = false

    private func soundCode(_ c: String?) -> String? {
        switch c {
        case "1": return "nói yếu"
        case "2": return "nối âm"
        case "3": return "đổi hoặc mất âm"
        default: return nil
        }
    }

    var body: some View {
        let examples = skipBasics ? Array(card.examples.dropFirst()) : card.examples
        VStack(alignment: .leading, spacing: 10) {
            if !skipBasics && (card.kind != nil || card.pattern != nil) {
                HStack(spacing: 6) {
                    if let k = card.kind { Chip(text: k) }
                    if let p = card.pattern {
                        Text(p).font(.system(size: 12, design: .monospaced)).foregroundColor(StickyStyle.accent)
                    }
                }
            }
            if !card.usage.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    SectionTitle(text: "Cách dùng")
                    ForEach(Array(card.usage.enumerated()), id: \.offset) { _, u in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                            Text(u).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if !examples.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    SectionTitle(text: skipBasics ? "Thêm ví dụ" : "Ví dụ")
                    ForEach(Array(examples.enumerated()), id: \.offset) { _, ex in ExampleRow(example: ex) }
                }
            }
            if !card.mistakes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(text: "Hay sai")
                    ForEach(Array(card.mistakes.enumerated()), id: \.offset) { _, m in
                        VStack(alignment: .leading, spacing: 1) {
                            Text("✗ " + m.wrong).foregroundColor(StickyStyle.bad).strikethrough()
                            Text("✓ " + m.right).foregroundColor(StickyStyle.good)
                            if let w = m.whyVI {
                                Text(w).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if let s = card.sound {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        SectionTitle(text: "Khi nghe")
                        if let c = soundCode(s.code) { Chip(text: c) }
                    }
                    if let ipa = s.ipa { Text(ipa).font(.system(size: 12, design: .monospaced)) }
                    if let h = s.heardAs { Text("Nghe như: " + h).fixedSize(horizontal: false, vertical: true) }
                    if let t = s.tipVI { Text(t).font(.system(size: 12)).foregroundColor(StickyStyle.mute).fixedSize(horizontal: false, vertical: true) }
                }
            }
            if let c = card.caveat {
                Text(c).font(.system(size: 11)).italic().foregroundColor(StickyStyle.mute)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: 13))
        .foregroundColor(StickyStyle.ink)
    }
}

struct FeedbackView: View {
    let fb: SentenceFeedback
    /// Câu người học đã viết: bản sửa giống hệt thì không hiện lại.
    var sentence = ""

    private var title: String {
        switch fb.verdict {
        case "good": return "✅ Tốt"
        case "ok": return "👍 Gần đúng"
        default: return "✏️ Cần sửa"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if let c = fb.corrected, TextTools.normalizeKey(c) != TextTools.normalizeKey(sentence) {
                HStack(alignment: .top, spacing: 6) {
                    Text("Sửa: " + c).foregroundColor(StickyStyle.good).fixedSize(horizontal: false, vertical: true)
                    SpeakButton(text: c)
                }
            }
            if let n = fb.natural {
                Text("Tự nhiên hơn: " + n).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(fb.issues.enumerated()), id: \.offset) { _, i in
                VStack(alignment: .leading, spacing: 1) {
                    if let w = i.wrong, let r = i.right {
                        Text("\(w) → \(r)").font(.system(size: 12, weight: .medium))
                    }
                    if let why = i.whyVI {
                        Text(why).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.system(size: 13))
        .foregroundColor(StickyStyle.ink)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.55)))
    }
}

// MARK: - Thẻ nhắc / giải thích

@MainActor
final class CardModel: ObservableObject {
    enum Mode { case reminder, explain }
    /// recall: thẻ đã học hỏi chiều Việt → Anh, người học gõ cụm rồi app tự chấm. ask: thẻ chưa có nghĩa để hỏi ngược.
    enum Stage { case ask, recall, revealed, done }

    let itemID: UUID
    let mode: Mode
    var transient: StudyItem?
    @Published var transientCard: Card?
    @Published var transientError: String?
    @Published var transientLoading = false
    @Published var stage: Stage
    @Published var sentence = ""
    @Published var checking = false
    @Published var feedback: SentenceFeedback?
    @Published var errorText: String?
    @Published var header: String
    @Published var doneText: String?
    /// Thẻ mặc định chỉ hiện nghĩa, mẫu câu và một ví dụ; phần còn lại mở bằng "Xem thêm".
    @Published var showMore = false
    /// Ô đặt câu chỉ hiện khi người học bấm "Đặt câu": ô hiện sẵn sẽ giành phím 1-4 dùng để chấm thẻ.
    @Published var practicing = false
    @Published var answer = ""
    /// Kết quả tự chấm câu trả lời ở bước recall; có thì Enter chấm theo kết quả này.
    @Published var result: AnswerCheck.Result?

    var onReveal: () -> Void = {}
    var onAnswer: () -> Void = {}
    var onGrade: (Grade) -> Void = { _ in }
    var onSkip: () -> Void = {}
    var onClose: () -> Void = {}
    var onCheck: () -> Void = {}
    var onRetry: () -> Void = {}

    init(itemID: UUID, mode: Mode, stage: Stage, header: String) {
        self.itemID = itemID
        self.mode = mode
        self.stage = stage
        self.header = header
    }
}

struct ReminderCardView: View {
    @ObservedObject var model: CardModel
    @ObservedObject var state: AppState
    @Local private var contentHeight: CGFloat = 120
    @FocusState private var typing: Bool
    @FocusState private var answering: Bool

    private var item: StudyItem? { model.transient ?? state.item(model.itemID) }
    private var card: Card? { model.transientCard ?? item?.card }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let item {
                if model.stage != .recall { phrase(item) }
                switch model.stage {
                case .ask: askArea
                case .recall: recallArea(item)
                case .revealed: revealedArea(item)
                case .done: Text(model.doneText ?? "Đã ghi ✓").font(.system(size: 14, weight: .medium)).foregroundColor(StickyStyle.good)
                }
            } else {
                Text("Thẻ này không còn nữa.").foregroundColor(StickyStyle.mute)
            }
        }
        .padding(14)
        .frame(width: 420, alignment: .leading)
        .background(WindowDragArea())
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StickyStyle.paper))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.black.opacity(0.12), lineWidth: 0.5))
        .environment(\.colorScheme, .light)
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
    }

    private var header: some View {
        HStack {
            Image(systemName: "graduationcap.fill").foregroundColor(StickyStyle.accent)
            Text(model.header).font(.system(size: 11, weight: .semibold)).foregroundColor(StickyStyle.mute)
            Spacer()
            Button { model.onClose() } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundColor(StickyStyle.mute)
            .keyboardShortcut(model.mode == .explain ? .cancelAction : nil)
            .help(model.mode == .explain ? "Đóng (Esc)" : "Đóng")
        }
    }

    private func phrase(_ item: StudyItem) -> some View {
        let text = model.stage == .ask ? item.front : (card?.phrase.nilIfEmpty ?? item.front)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(text)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(StickyStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            SpeakButton(text: text)
        }
    }

    private var askArea: some View {
        HStack {
            Button("Hiện đáp án") { model.onReveal() }.keyboardShortcut(.defaultAction)
            Button("Để sau") { model.onSkip() }.keyboardShortcut(.cancelAction)
        }
    }

    private func recallArea(_ item: StudyItem) -> some View {
        let cue = card?.meaningVI.nilIfEmpty ?? item.hint ?? ""
        let cloze = card?.examples.first.flatMap { AnswerCheck.cloze(sentence: $0.en, phrase: card?.phrase.nilIfEmpty ?? item.front) }
        return VStack(alignment: .leading, spacing: 10) {
            Text(cue)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(StickyStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let cloze {
                Text(cloze).font(.system(size: 13)).foregroundColor(StickyStyle.mute).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                TextField("Gõ cụm tiếng Anh rồi Enter…", text: $model.answer)
                    .textFieldStyle(.roundedBorder)
                    .focused($answering)
                    .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { answering = true } }
                    .onSubmit { model.onAnswer() }
                Button("Không nhớ") {
                    model.answer = ""
                    model.onAnswer()
                }
                .fixedSize()
                Button("Để sau") { model.onSkip() }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.link)
                    .foregroundColor(StickyStyle.mute)
                    .fixedSize()
            }
            .font(.system(size: 13))
        }
    }

    private func marked(_ tokens: [AnswerCheck.Token], _ mark: (Text) -> Text) -> Text {
        tokens.enumerated().reduce(Text("")) { acc, e in
            acc + Text(e.offset > 0 ? " " : "") + (e.element.wrong ? mark(Text(e.element.text)) : Text(e.element.text))
        }
    }

    private func resultView(_ r: AnswerCheck.Result) -> some View {
        let title: String
        switch r.verdict {
        case .correct: title = "✅ Đúng"
        case .close: title = "🟡 Gần đúng"
        case .wrong: title = r.typed.isEmpty ? "❌ Chưa nhớ" : "❌ Chưa đúng"
        }
        return VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if r.verdict != .correct && !r.typed.isEmpty {
                Text("Bạn gõ: ").foregroundColor(StickyStyle.mute)
                    + marked(r.typed) { $0.foregroundColor(StickyStyle.bad).strikethrough() }
                Text("Đúng là: ").foregroundColor(StickyStyle.mute)
                    + marked(r.target) { $0.foregroundColor(StickyStyle.good).bold() }
            }
        }
        .font(.system(size: 13))
        .foregroundColor(StickyStyle.ink)
        .fixedSize(horizontal: false, vertical: true)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.55)))
    }

    private func revealedArea(_ item: StudyItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if let r = model.result { resultView(r) }
                        meaning(item)
                        detail(item)
                        links
                        if model.practicing { practice }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(GeometryReader { g in Color.clear.preference(key: ContentHeightKey.self, value: g.size.height) })
                }
                .onChange(of: model.feedback) { _, fb in
                    if fb != nil { withAnimation { proxy.scrollTo("feedback", anchor: .bottom) } }
                }
            }
            .frame(height: min(contentHeight, 420))
            .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }
            if model.mode == .reminder { gradeRow(item) }
        }
    }

    /// Nghĩa AI đã chứa đúng chữ người học ghi thì không lặp lại dòng "Bạn ghi".
    private func meaningCovers(_ hint: String) -> Bool {
        let m = TextTools.normalizeKey(card?.meaningVI ?? "")
        return !m.isEmpty && m.contains(TextTools.normalizeKey(hint))
    }

    private func meaning(_ item: StudyItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let m = card?.meaningVI.nilIfEmpty {
                Text(m).font(.system(size: 16, weight: .semibold)).foregroundColor(StickyStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let h = item.hint?.nilIfEmpty, !meaningCovers(h) {
                Text("Bạn ghi: " + h).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func hasMore(_ c: Card) -> Bool {
        !c.usage.isEmpty || c.examples.count > 1 || !c.mistakes.isEmpty || c.sound != nil || c.caveat != nil
    }

    /// Thẻ gọn: mẫu câu và một ví dụ. Cách dùng, ví dụ khác, lỗi hay sai, cách nghe nằm sau "Xem thêm".
    private func compact(_ card: Card) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let p = card.pattern {
                Text(p).font(.system(size: 12, design: .monospaced)).foregroundColor(StickyStyle.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let ex = card.examples.first { ExampleRow(example: ex) }
            if model.showMore { CardDetail(card: card, skipBasics: true) }
        }
        .font(.system(size: 13))
        .foregroundColor(StickyStyle.ink)
    }

    @ViewBuilder
    private func detail(_ item: StudyItem) -> some View {
        if let card {
            compact(card)
        } else if state.generating.contains(item.id) || model.transientLoading {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("AI đang soạn cách dùng…").foregroundColor(StickyStyle.mute)
            }
        } else if let err = model.transientError ?? item.cardError {
            VStack(alignment: .leading, spacing: 6) {
                Text(err).foregroundColor(StickyStyle.bad).fixedSize(horizontal: false, vertical: true)
                Button("Thử lại") { model.onRetry() }
            }
        } else if !state.settings.aiEnabled {
            Text("AI đang tắt trong Cài đặt.").foregroundColor(StickyStyle.mute)
        } else {
            Text("Chưa có giải thích AI.").foregroundColor(StickyStyle.mute)
        }
    }

    private var links: some View {
        HStack(spacing: 16) {
            if let card, hasMore(card) {
                Button(model.showMore ? "Thu gọn ▴" : "Xem thêm ▾") { model.showMore.toggle() }
            }
            if state.settings.aiEnabled && !model.practicing {
                Button("✍️ Đặt câu") { model.practicing = true }
            }
        }
        .buttonStyle(.link)
        .font(.system(size: 12, weight: .medium))
        .foregroundColor(StickyStyle.accent)
    }

    private var practice: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let q = card?.quick?.promptVI {
                Text(q).font(.system(size: 12)).foregroundColor(StickyStyle.mute).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                TextField("Viết một câu tiếng Anh…", text: $model.sentence)
                    .textFieldStyle(.roundedBorder)
                    .focused($typing)
                    // Đặt focus ngay trong onAppear thì macOS bỏ qua (ô chưa gắn vào cửa sổ).
                    .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { typing = true } }
                    .onSubmit { model.onCheck() }
                Button { model.onCheck() } label: {
                    Text(model.checking ? "Đang chấm…" : "Chấm").lineLimit(1).fixedSize()
                }
                .layoutPriority(1)
                .disabled(model.checking || model.sentence.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if let e = model.errorText {
                Text(e).font(.system(size: 12)).foregroundColor(StickyStyle.bad).fixedSize(horizontal: false, vertical: true)
            }
            if let fb = model.feedback { FeedbackView(fb: fb, sentence: model.sentence).id("feedback") }
        }
    }

    private func intervalText(_ g: Grade, _ item: StudyItem) -> String {
        let now = Date()
        let early = item.srs.phase != .new && item.srs.due > now
        let next = Scheduler.apply(g, to: item.srs, now: now, early: early, config: state.schedulerConfig, calendar: state.settings.calendar)
        let secs = max(0, next.due.timeIntervalSince(now))
        if secs < 3600 { return "\(max(1, Int((secs / 60).rounded()))) phút" }
        if secs < 86400 { return "\(Int((secs / 3600).rounded())) giờ" }
        return "\(Int((secs / 86400).rounded(.up))) ngày"
    }

    private func gradeRow(_ item: StudyItem) -> some View {
        let suggested = model.result?.grade ?? model.feedback?.suggestedGrade
        // Đã tự chấm thì Enter nhận điểm đó; đang gõ câu ở ô đặt câu thì Enter để chấm câu, không chấm thẻ.
        let enterGrade = model.practicing ? nil : model.result?.grade
        return HStack(spacing: 8) {
            ForEach(Grade.allCases, id: \.self) { g in
                Button { model.onGrade(g) } label: {
                    VStack(spacing: 1) {
                        Text(g.label + (enterGrade == g ? " ↵" : "")).font(.system(size: 13, weight: .semibold))
                        Text(intervalText(g, item)).font(.system(size: 9)).foregroundColor(Color.black.opacity(0.5))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(GradeButtonStyle(highlight: suggested == g))
                .keyboardShortcut(KeyEquivalent(Character(String(g.rawValue + 1))), modifiers: [])
                .help("Phím \(g.rawValue + 1)")
            }
        }
        .foregroundColor(StickyStyle.ink)
        .background {
            if let g = enterGrade {
                Button("") { model.onGrade(g) }.keyboardShortcut(.defaultAction).frame(width: 0, height: 0).opacity(0)
            }
        }
    }
}

// MARK: - Nói tiếng Anh thế nào

@MainActor
final class TranslateModel: ObservableObject {
    let vi: String
    @Published var loading = true
    @Published var result: TranslationResult?
    @Published var error: String?
    @Published var added: Set<String> = []
    var noteIsStudy = false
    var hasNote = true
    var onAdd: (String, String) -> Void = { _, _ in }
    var onClose: () -> Void = {}
    var onRetry: () -> Void = {}

    init(vi: String) { self.vi = vi }
}

struct TranslateView: View {
    @ObservedObject var model: TranslateModel
    @Local private var contentHeight: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "text.bubble.fill").foregroundColor(StickyStyle.accent)
                Text("Nói tiếng Anh thế nào?").font(.system(size: 11, weight: .semibold)).foregroundColor(StickyStyle.mute)
                Spacer()
                Button { model.onClose() } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 18, height: 18).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundColor(StickyStyle.mute)
            }
            Text(model.vi).font(.system(size: 15, weight: .medium)).foregroundColor(StickyStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(GeometryReader { g in Color.clear.preference(key: ContentHeightKey.self, value: g.size.height) })
            }
            .frame(height: min(contentHeight, 400))
            .onPreferenceChange(ContentHeightKey.self) { contentHeight = $0 }
            HStack {
                if model.hasNote && !model.noteIsStudy && !model.added.isEmpty {
                    Text("Bật 🎓 trên ghi chú để được nhắc học cụm vừa thêm.").font(.system(size: 11)).foregroundColor(StickyStyle.mute)
                }
                Spacer()
                Button("Đóng") { model.onClose() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(14)
        .frame(width: 420, alignment: .leading)
        .background(WindowDragArea())
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StickyStyle.paper))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.black.opacity(0.12), lineWidth: 0.5))
        .environment(\.colorScheme, .light)
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
    }

    @ViewBuilder
    private var content: some View {
        if model.loading {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("AI đang nghĩ cách nói…").foregroundColor(StickyStyle.mute)
            }
        } else if let e = model.error {
            VStack(alignment: .leading, spacing: 6) {
                Text(e).foregroundColor(StickyStyle.bad).fixedSize(horizontal: false, vertical: true)
                Button("Thử lại") { model.onRetry() }
            }
        } else if let r = model.result {
            ForEach(Array(r.options.enumerated()), id: \.offset) { _, o in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .top, spacing: 6) {
                        Text(o.en).font(.system(size: 16, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        SpeakButton(text: o.en)
                        Spacer(minLength: 4)
                        Button(model.added.contains(o.en) ? "Đã thêm ✓" : "＋ Thêm") {
                            model.added.insert(o.en)
                            model.onAdd(o.en, model.vi)
                        }
                        .disabled(model.added.contains(o.en))
                    }
                    HStack(spacing: 6) {
                        if let reg = o.register { Chip(text: reg) }
                        if let n = o.noteVI {
                            Text(n).font(.system(size: 12)).foregroundColor(StickyStyle.mute).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if let k = r.keyPhrase {
                HStack(spacing: 6) {
                    SectionTitle(text: "Cụm đáng nhớ")
                    Text(k).font(.system(size: 13, weight: .medium))
                    Spacer()
                    Button(model.added.contains(k) ? "Đã thêm ✓" : "＋ Thêm") {
                        model.added.insert(k)
                        model.onAdd(k, "")
                    }
                    .disabled(model.added.contains(k))
                }
            }
            if let t = r.tipVI {
                Text(t).font(.system(size: 12)).foregroundColor(StickyStyle.mute).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

// MARK: - Kết thúc buổi học

struct SessionEndView: View {
    let done: Int
    let counts: Scheduler.Counts
    var onAhead: () -> Void
    var onMoreNew: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "graduationcap.fill").foregroundColor(StickyStyle.accent)
                Text("Học ngay").font(.system(size: 11, weight: .semibold)).foregroundColor(StickyStyle.mute)
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 18, height: 18).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundColor(StickyStyle.mute)
            }
            Text(done > 0 ? "Xong \(done) thẻ 👍" : "Hôm nay chưa có thẻ nào đến hạn")
                .font(.system(size: 18, weight: .semibold)).foregroundColor(StickyStyle.ink)
            Text("\(counts.due) thẻ đến hạn · \(counts.fresh) cụm mới chưa học · \(counts.learned) cụm đang nhớ")
                .font(.system(size: 12)).foregroundColor(StickyStyle.mute)
            HStack {
                if counts.learned > 0 { Button("Ôn trước vài thẻ") { onAhead() } }
                if counts.fresh > 0 { Button("Học thêm cụm mới") { onMoreNew() } }
                Spacer()
                Button("Đóng") { onClose() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(14)
        .frame(width: 420, alignment: .leading)
        .background(WindowDragArea())
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StickyStyle.paper))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.black.opacity(0.12), lineWidth: 0.5))
        .environment(\.colorScheme, .light)
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
    }
}
