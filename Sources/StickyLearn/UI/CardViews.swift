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

/// Thẻ là một ô chấm bài trên giấy trắng ngà: mực tím cho chữ, bút đỏ cho dấu chấm và chỗ sai.
enum StickyStyle {
    static let paper = Color(nsColor: Theme.paper)
    static let ink = Color(nsColor: Theme.ink)
    static let mute = Color(nsColor: Theme.inkSoft)
    static let meta = Color(nsColor: Theme.meta)
    static let accent = Color(nsColor: Theme.ink)
    static let good = Color(nsColor: Theme.ink)
    static let bad = Color(nsColor: Theme.red)
    static let red = Color(nsColor: Theme.red)

    static func serif(_ size: CGFloat, weight: NSFont.Weight = .regular) -> Font { Font(Theme.serif(size, weight: weight)) }
}

/// Dấu tích bút đỏ, vẽ được từng nét (trim) khi thẻ báo đúng.
struct TickShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.55))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// Ô gõ cụm của thẻ: ô nhập chuẩn, viền mảnh, chữ serif mực tím.
struct InkField: View {
    let placeholder: String
    @Binding var text: String
    var focus: FocusState<Bool>.Binding
    var onSubmit: () -> Void

    var body: some View {
        TextField("", text: $text)
            .textFieldStyle(.plain)
            .font(StickyStyle.serif(16))
            .foregroundColor(StickyStyle.ink)
            .focused(focus)
            .onSubmit(onSubmit)
            .padding(.horizontal, 12)
            .frame(height: 40)
            .background(alignment: .leading) {
                if text.isEmpty {
                    Text(placeholder).font(StickyStyle.serif(16)).foregroundColor(StickyStyle.meta)
                        .padding(.leading, 12).allowsHitTesting(false)
                }
            }
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(nsColor: Theme.inkSoft).opacity(0.45), lineWidth: 1))
    }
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

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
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
                            Text(m.wrong).foregroundColor(StickyStyle.bad).strikethrough(true, color: StickyStyle.bad)
                            Text(m.right).foregroundColor(StickyStyle.good).bold()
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

/// Kết quả chấm câu tự đặt: chốt ĐÚNG hay CHƯA ĐÚNG ngay dòng đầu, chỉ chỗ sai trước để người học tự sửa, rồi mới hiện câu đúng.
struct FeedbackView: View {
    @ObservedObject var model: CardModel
    let fb: SentenceFeedback
    /// Câu người học đã viết: bản sửa giống hệt thì không hiện lại.
    var sentence = ""
    /// Cụm này đã có thẻ chưa (nút lưu thành "Đã có thẻ").
    var hasCard: (String) -> Bool = { _ in false }
    @FocusState private var fixing: Bool

    private var right: Bool { fb.isRight(sentence: sentence) }
    private var canRetry: Bool { !right && !(fb.corrected ?? "").isEmpty }
    private var solved: Bool { model.fixResult == .correct }
    private var showAnswer: Bool { right || model.fixRevealed || solved || !canRetry }

    private var headline: (String, Color) {
        if right { return ("Đúng", StickyStyle.good) }
        return solved ? ("Sửa đúng rồi", StickyStyle.good) : ("Chưa đúng", StickyStyle.bad)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(headline.0).font(.system(size: 14, weight: .bold)).foregroundColor(headline.1)
            if !right { issues }
            if !right && !showAnswer { retry }
            if showAnswer { answer }
        }
        .font(.system(size: 13))
        .foregroundColor(StickyStyle.ink)
        .fixedSize(horizontal: false, vertical: true)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.55)))
    }

    /// Chưa xem đáp án thì chỉ nêu chỗ sai và luật; "đúng là gì" để người học tự tìm.
    private var issues: some View {
        ForEach(Array(fb.issues.enumerated()), id: \.offset) { _, i in
            VStack(alignment: .leading, spacing: 1) {
                if showAnswer, let w = i.wrong, let r = i.right {
                    Text("\(w) → \(r)").font(.system(size: 12, weight: .medium))
                } else if let w = i.wrong {
                    (Text("Chỗ sai: ").foregroundColor(StickyStyle.mute) + Text(w).foregroundColor(StickyStyle.bad).bold())
                        .font(.system(size: 12))
                }
                if let why = i.whyVI {
                    Text(why).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var retry: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                TextField("Sửa lại câu rồi Enter…", text: $model.fixAnswer)
                    .textFieldStyle(.roundedBorder)
                    .focused($fixing)
                    .onAppear {
                        if model.fixAnswer.isEmpty { model.fixAnswer = sentence }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { fixing = true }
                    }
                    .onSubmit { submit() }
                Button("Sửa") { submit() }
                    .disabled(model.fixAnswer.trimmingCharacters(in: .whitespaces).isEmpty)
                    .fixedSize()
            }
            HStack {
                switch model.fixResult {
                case .unchanged: Text("Câu vẫn như cũ, hãy sửa chỗ sai.").font(.system(size: 12)).foregroundColor(StickyStyle.bad)
                case .wrong: Text("Chưa đúng, thử lại.").font(.system(size: 12)).foregroundColor(StickyStyle.bad)
                case .close: Text("Gần đúng, còn lệch một chữ nhỏ. Thử lại.").font(.system(size: 12)).foregroundColor(StickyStyle.accent)
                default: EmptyView()
                }
                Spacer()
                Button("Xem câu đúng") { model.fixRevealed = true }
                    .buttonStyle(.link)
                    .foregroundColor(StickyStyle.mute)
                    .font(.system(size: 12))
            }
        }
    }

    private func submit() {
        guard !model.fixAnswer.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        model.fixResult = fb.retry(typed: model.fixAnswer, original: sentence)
    }

    @ViewBuilder
    private var answer: some View {
        if !right, let c = fb.corrected, TextTools.normalizeKey(c) != TextTools.normalizeKey(sentence) {
            (Text("Câu đúng: ").foregroundColor(StickyStyle.mute) + Text(c).foregroundColor(StickyStyle.good).bold())
                .fixedSize(horizontal: false, vertical: true)
        }
        if let n = fb.natural {
            Text("Tự nhiên hơn: " + n).fixedSize(horizontal: false, vertical: true)
        }
        if !right, let k = fb.keepPhrase?.trimmingCharacters(in: .whitespaces), !k.isEmpty {
            if hasCard(k) || model.saved.contains(k) {
                Text("Đã có thẻ «\(k)»").font(.system(size: 12)).foregroundColor(StickyStyle.good)
            } else {
                Button("Lưu «\(k)» thành thẻ") {
                    model.saved.insert(k)
                    model.onSave(k, fb.keepVI ?? "")
                }
                .font(.system(size: 12))
                .help("Thêm cụm này vào ghi chú để app nhắc lại. Mỗi buổi nên lưu tối đa 2 thẻ.")
            }
        }
    }
}

// MARK: - Thẻ nhắc / giải thích

@MainActor
final class CardModel: ObservableObject {
    enum Mode { case reminder, explain }
    /// recall: thẻ đã học hỏi chiều Việt → Anh, người học gõ cụm rồi app tự chấm. ask: thẻ chưa có nghĩa để hỏi ngược.
    /// copy: cụm mới, xem cụm và nghĩa rồi gõ lại một lần. verdict: chỉ báo đúng/sai rồi tự đóng.
    enum Stage { case ask, recall, copy, revealed, verdict, done }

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
    /// Chấm câu tự đặt: ô tự sửa lại câu, kết quả so với bản sửa của AI, và đã xem câu đúng chưa.
    @Published var fixAnswer = ""
    @Published var fixResult: SentenceFeedback.Retry?
    @Published var fixRevealed = false
    /// Cụm đã lưu thành thẻ từ lỗi của câu tự đặt.
    @Published var saved: Set<String> = []
    var sentenceLogged = false
    /// Dòng nhỏ dưới kết quả: lần ôn tới và thẻ tự đóng.
    @Published var closingText = ""

    var suggestedGrade: Grade? {
        if let r = result { return r.grade }
        return feedback?.suggestedGrade
    }

    var onReveal: () -> Void = {}
    var onAnswer: () -> Void = {}
    var onGrade: (Grade) -> Void = { _ in }
    var onSkip: () -> Void = {}
    var onClose: () -> Void = {}
    /// Bỏ qua thời gian chờ ở bước kết quả: đóng thẻ (hoặc sang thẻ kế) ngay.
    var onContinue: () -> Void = {}
    var onCheck: () -> Void = {}
    var onRetry: () -> Void = {}
    var onSave: (String, String) -> Void = { _, _ in }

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
                switch model.stage {
                case .ask:
                    phrase(item)
                    askArea
                case .recall: recallArea(item)
                case .copy: copyArea(item)
                case .revealed:
                    phrase(item)
                    revealedArea(item)
                case .verdict:
                    if let r = model.result { VerdictView(result: r, closing: model.closingText) }
                case .done:
                    phrase(item)
                    Text(model.doneText ?? "Đã ghi").font(.system(size: 13, weight: .medium)).foregroundColor(StickyStyle.meta)
                }
            } else {
                Text("Thẻ này không còn nữa.").foregroundColor(StickyStyle.mute)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, 18)
        .frame(width: 420, alignment: .leading)
        .background(WindowDragArea())
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(StickyStyle.paper))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.black.opacity(0.12), lineWidth: 0.5))
        .environment(\.colorScheme, .light)
        .background(GeometryReader { g in Color.clear.preference(key: HeightKey.self, value: g.size.height) })
    }

    private var asking: Bool { model.stage == .recall || model.stage == .copy || model.stage == .ask }

    private var header: some View {
        HStack(spacing: 10) {
            Text(model.header).font(.system(size: 12)).foregroundColor(StickyStyle.meta).lineLimit(1)
            Spacer()
            Button { model.onClose() } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundColor(StickyStyle.mute)
            .keyboardShortcut(model.mode == .explain ? .cancelAction : nil)
            .help(model.mode == .explain ? "Đóng (Esc)" : "Đóng")
        }
        .background {
            // Ở bước kết quả, Enter hay Esc đóng thẻ ngay không cần chờ.
            if model.stage == .verdict {
                Button("") { model.onContinue() }.keyboardShortcut(.defaultAction).opacity(0)
                Button("") { model.onContinue() }.keyboardShortcut(.cancelAction).opacity(0)
            }
        }
    }

    private func phrase(_ item: StudyItem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.front)
                .font(StickyStyle.serif(24, weight: .semibold))
                .foregroundColor(StickyStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            // Thẻ AI ghi cụm khác chữ trong ghi chú (đổi thì, sửa lỗi): nêu ra để người học tự quyết có sửa ghi chú không.
            if model.stage != .ask, let p = card?.phrase.nilIfEmpty, TextTools.normalizeKey(p) != TextTools.normalizeKey(item.front) {
                Text("Thẻ AI ghi: " + p)
                    .font(.system(size: 12))
                    .foregroundColor(StickyStyle.meta)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var askArea: some View {
        HStack {
            Button("Hiện nghĩa") { model.onReveal() }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
            Spacer()
            skipButton
        }
        .padding(.top, 4)
    }

    private var skipButton: some View {
        Button("Để sau 30 phút") { model.onSkip() }
            .keyboardShortcut(.cancelAction)
            .buttonStyle(.plain)
            .font(.system(size: 13))
            .foregroundColor(StickyStyle.meta)
    }

    /// Cụm mới: xem cụm và nghĩa, gõ lại một lần cho tay nhớ; app chấm rồi tự đóng như thẻ ôn.
    private func copyArea(_ item: StudyItem) -> some View {
        let meaning = card?.meaningVI.nilIfEmpty ?? item.hint ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            phrase(item)
            if !meaning.isEmpty {
                Text(meaning).font(.system(size: 14)).foregroundColor(StickyStyle.mute)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            if let ex = card?.examples.first {
                Text(ex.en).font(StickyStyle.serif(14).italic()).foregroundColor(StickyStyle.mute)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            InkField(placeholder: "Gõ lại cụm một lần rồi Enter", text: $model.answer, focus: $answering) {
                if !model.answer.trimmingCharacters(in: .whitespaces).isEmpty { model.onAnswer() }
            }
            .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { answering = true } }
            .padding(.top, 16)
            HStack {
                Spacer()
                skipButton
            }
            .padding(.top, 12)
        }
    }

    /// Thẻ ôn: chỉ nghĩa tiếng Việt và ô gõ. Ví dụ, cách dùng, nút chấm đều không nằm ở đây.
    private func recallArea(_ item: StudyItem) -> some View {
        let cue = card?.meaningVI.nilIfEmpty ?? item.hint ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            Text(cue)
                .font(StickyStyle.serif(26, weight: .medium))
                .foregroundColor(StickyStyle.ink)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            // Enter ở ô trống không tính là "Không nhớ": một cú Enter thừa sau bước kết quả sẽ rơi vào thẻ kế.
            InkField(placeholder: "Gõ cụm tiếng Anh rồi Enter", text: $model.answer, focus: $answering) {
                if !model.answer.trimmingCharacters(in: .whitespaces).isEmpty { model.onAnswer() }
            }
                .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { answering = true } }
                .padding(.top, 18)
            HStack {
                Button("Không nhớ") {
                    model.answer = ""
                    model.onAnswer()
                }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(StickyStyle.ink)
                Spacer()
                skipButton
            }
            .padding(.top, 14)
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
        case .correct: title = "Gõ đúng cụm"
        case .close: title = "Gần đúng cụm"
        case .wrong: title = r.typed.isEmpty ? "Chưa nhớ cụm" : "Chưa đúng cụm"
        }
        return VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if r.verdict != .correct && !r.typed.isEmpty {
                Text("Bạn gõ: ").foregroundColor(StickyStyle.mute)
                    + marked(r.typed) { $0.foregroundColor(StickyStyle.bad).strikethrough() }
            }
            if r.verdict != .correct && !r.typed.isEmpty {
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
            if model.mode == .reminder { selfGrade }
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
                Button(model.showMore ? "Thu gọn" : "Xem thêm") { model.showMore.toggle() }
            }
            if state.settings.aiEnabled && !model.practicing {
                Button("Đặt câu") { model.practicing = true }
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
            if let fb = model.feedback {
                FeedbackView(model: model, fb: fb, sentence: model.sentence,
                             hasCard: { state.item(forKey: TextTools.normalizeKey($0)) != nil })
                    .id("feedback")
            }
        }
    }

    /// Thẻ chưa có nghĩa để hỏi ngược: tự nhận nhớ hay chưa, không còn bốn mức chấm.
    private var selfGrade: some View {
        HStack {
            Button("Chưa nhớ") { model.onGrade(.again) }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(StickyStyle.red)
            Spacer()
            Button("Nhớ") { model.onGrade(.good) }
                .buttonStyle(InkButtonStyle())
                .keyboardShortcut(.defaultAction)
        }
    }
}

// MARK: - Kết quả: chỉ đúng hay sai

/// Kết quả gõ cụm. Đúng: bút đỏ tích bên cụm. Sai: bút đỏ viết cụm đúng ngay trên chữ vừa gõ và gạch chữ sai.
struct VerdictView: View {
    let result: AnswerCheck.Result
    let closing: String
    @Local private var inked = false

    private var title: String {
        switch result.verdict {
        case .correct: return "Đúng"
        case .close: return "Gần đúng"
        case .wrong: return result.typed.isEmpty ? "Chưa nhớ" : "Chưa đúng"
        }
    }

    private func words(_ tokens: [AnswerCheck.Token], mark: (Text) -> Text) -> Text {
        tokens.enumerated().reduce(Text("")) { acc, e in
            acc + Text(e.offset > 0 ? " " : "") + (e.element.wrong ? mark(Text(e.element.text)) : Text(e.element.text))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if result.verdict == .correct {
                    HStack(alignment: .center, spacing: 12) {
                        TickShape()
                            .trim(from: 0, to: inked ? 1 : 0)
                            .stroke(StickyStyle.red, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                            .frame(width: 22, height: 17)
                        words(result.target) { $0 }
                            .font(StickyStyle.serif(24, weight: .semibold))
                            .foregroundColor(StickyStyle.ink)
                    }
                } else if result.typed.isEmpty {
                    words(result.target) { $0 }
                        .font(StickyStyle.serif(24, weight: .semibold).italic())
                        .foregroundColor(StickyStyle.red)
                        .opacity(inked ? 1 : 0)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        words(result.target) { $0.underline(true, color: StickyStyle.red) }
                            .font(StickyStyle.serif(22).italic())
                            .foregroundColor(StickyStyle.red)
                            .opacity(inked ? 1 : 0)
                            .offset(y: inked ? 0 : 4)
                        // Thiếu chữ thì chữ gõ không có từ nào sai để gạch riêng: gạch cả dòng, như cô sửa bài.
                        words(result.typed) { $0 }
                            .strikethrough(inked, color: StickyStyle.red)
                            .font(StickyStyle.serif(22))
                            .foregroundColor(StickyStyle.ink)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
            (Text(title).fontWeight(.semibold).foregroundColor(result.verdict == .correct ? StickyStyle.ink : StickyStyle.red)
                + Text(closing.isEmpty ? "" : " · " + closing).foregroundColor(StickyStyle.meta))
                .font(.system(size: 12.5))
                .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35).delay(0.12)) { inked = true }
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
                    Text("Bật học (nút hình mũ ở góc ghi chú) để được nhắc cụm vừa thêm.").font(.system(size: 11)).foregroundColor(StickyStyle.mute)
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
                        Spacer(minLength: 4)
                        Button(model.added.contains(o.en) ? "Đã thêm" : "Thêm") {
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
                    Button(model.added.contains(k) ? "Đã thêm" : "Thêm") {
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
    let study: AppState.StudyCounts
    var week = ""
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
            Text(done > 0 ? "Xong \(done) thẻ." : "Hôm nay chưa có thẻ nào đến hạn")
                .font(StickyStyle.serif(20, weight: .semibold)).foregroundColor(StickyStyle.ink)
            Text("Đang học \(study.active)/\(study.limit) · đã thuộc \(study.mastered) · \(study.waiting) cụm mới chờ · \(counts.due) đến hạn")
                .font(.system(size: 12)).foregroundColor(StickyStyle.mute)
            if !week.isEmpty {
                Text("Tuần này: " + week).font(.system(size: 12)).foregroundColor(StickyStyle.mute)
            }
            HStack {
                if counts.learned > 0 { Button("Ôn trước vài thẻ") { onAhead() } }
                if counts.fresh > 0 && study.freeSlots > 0 { Button("Học thêm cụm mới") { onMoreNew() } }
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
