import AppKit
import SwiftUI

final class CardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Cửa sổ nổi hiện thẻ nhắc, giải thích nhanh, và cách nói tiếng Anh. Không cướp phím của app đang gõ dở.
@MainActor
final class CardController: NSObject, NSWindowDelegate {
    private struct Session {
        var active = false
        var left = 0
        var done = 0
        var ahead = false
        var extraNew = false
        var near: NSRect?
    }

    private let state: AppState
    private var panel: CardPanel?
    private var model: CardModel?
    private var translateModel: TranslateModel?
    private var anchor = NSPoint.zero
    private var screenBounds = NSRect.zero
    private var placing = false
    private var dismissTimer: Timer?
    private var session = Session()

    var isVisible: Bool { panel?.isVisible ?? false }

    init(state: AppState) {
        self.state = state
    }

    // MARK: Cửa sổ

    private func makePanel() -> CardPanel {
        let p = CardPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 220),
                          styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
                          backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .floating
        p.hidesOnDeactivate = false
        p.isMovableByWindowBackground = true
        p.isReleasedWhenClosed = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.appearance = NSAppearance(named: .aqua)
        p.delegate = self
        return p
    }

    /// `near`: khung cửa sổ ghi chú; có thì đặt thẻ cạnh ghi chú, không thì ở góc trên bên phải màn hình.
    private func present(_ root: AnyView, key: Bool, near: NSRect? = nil) {
        // Hẹn giờ tự ẩn thuộc về thẻ đang hiện; thẻ mới thay chỗ thì huỷ (showReminder đặt lại sau khi hiện).
        dismissTimer?.invalidate()
        dismissTimer = nil
        let wrapped = root.onPreferenceChange(HeightKey.self) { [weak self] h in
            MainActor.assumeIsolated { self?.resize(to: h) }
        }
        let host = NSHostingView(rootView: AnyView(wrapped))
        let p = panel ?? makePanel()
        panel = p
        p.contentView = host
        if !p.isVisible { place(p, height: 240, near: near) }
        if key {
            NSApp.activate(ignoringOtherApps: true)
            p.makeKeyAndOrderFront(nil)
        } else {
            p.orderFrontRegardless()
        }
    }

    private func place(_ p: NSPanel, height: CGFloat, near: NSRect? = nil) {
        let w: CGFloat = 420, gap: CGFloat = 12
        let mouse = NSEvent.mouseLocation
        let screen = near.flatMap { r in NSScreen.screens.first(where: { $0.frame.intersects(r) }) }
            ?? NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        screenBounds = vis
        anchor = NSPoint(x: vis.maxX - 18, y: vis.maxY - 18)
        if let r = near {
            // Bên phải ghi chú; hết chỗ thì bên trái; cả hai đều chật thì giữ góc màn hình.
            if r.maxX + gap + w <= vis.maxX {
                anchor = NSPoint(x: r.maxX + gap + w, y: min(r.maxY, vis.maxY))
            } else if r.minX - gap - w >= vis.minX {
                anchor = NSPoint(x: r.minX - gap, y: min(r.maxY, vis.maxY))
            }
        }
        placing = true
        p.setFrame(frame(height: height), display: true)
        placing = false
    }

    /// Mép trên giữ cố định khi thẻ cao lên; chạm đáy màn hình thì đẩy cả thẻ lên.
    private func frame(height: CGFloat) -> NSRect {
        let y = max(anchor.y - height, screenBounds.minY)
        return NSRect(x: anchor.x - 420, y: y, width: 420, height: height)
    }

    private func resize(to h: CGFloat) {
        guard let p = panel, h > 30 else { return }
        let newH = min(max(h, 90), 680)
        guard abs(p.frame.height - newH) > 0.5 else { return }
        placing = true
        p.setFrame(frame(height: newH), display: true)
        placing = false
    }

    func windowDidMove(_ notification: Notification) {
        guard !placing, let p = panel else { return }
        anchor = NSPoint(x: p.frame.maxX, y: p.frame.maxY)
    }

    func dismiss() {
        dismissTimer?.invalidate()
        dismissTimer = nil
        panel?.orderOut(nil)
        model = nil
        translateModel = nil
        if session.active {
            session.active = false
            state.markSessionEnd()
        }
    }

    // MARK: Tự ẩn khi không ai đáp

    private func startDismissTimer() {
        dismissTimer?.invalidate()
        let secs = Double(state.settings.reminders.autoDismissSeconds)
        dismissTimer = Timer.scheduledTimer(withTimeInterval: secs, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.autoDismiss() }
        }
    }

    private func autoDismiss() {
        guard let m = model, m.mode == .reminder,
              m.stage == .ask || ((m.stage == .recall || m.stage == .copy) && m.answer.isEmpty),
              !session.active else { return }
        state.setCooldown(m.itemID, minutes: 30)
        dismiss()
    }

    // MARK: Nhắc và học ngay

    func showReminder(itemID: UUID, pinned: Bool = false) {
        guard let it = state.item(itemID) else { return }
        let header = clockText() + (pinned ? " · giờ bạn hẹn" : it.srs.phase == .new ? " · cụm mới" : " · lần \(it.srs.reps + 1)")
        let m = makeCard(it, header: header)
        present(AnyView(ReminderCardView(model: m, state: state)), key: false)
        ensureCard(for: itemID, transient: nil)
        startDismissTimer()
    }

    /// Mở thẻ của một cụm ngay (từ Lịch nhắc hay Danh sách cụm); không tính vào số lần nhắc.
    func showItem(_ itemID: UUID) {
        guard let it = state.item(itemID) else { return }
        session.active = false
        state.recordPrompt(it, reminder: false)
        let m = makeCard(it, header: "Ôn ngay · " + (it.srs.phase == .new ? "cụm mới" : "lần \(it.srs.reps + 1)"))
        present(AnyView(ReminderCardView(model: m, state: state)), key: true)
        ensureCard(for: itemID, transient: nil)
    }

    /// Kiểu hỏi theo StudyMode: cụm mới hiện thẻ; đã học thì gõ cụm từ nghĩa tiếng Việt hoặc nghe chép câu ví dụ.
    private func makeCard(_ it: StudyItem, header: String) -> CardModel {
        let stage: CardModel.Stage
        switch StudyMode.choose(it) {
        case .learn: stage = .copy
        case .recall: stage = .recall
        case .ask: stage = .ask
        }
        let m = CardModel(itemID: it.id, mode: .reminder, stage: stage, header: header)
        wire(m)
        return m
    }

    func startSession(max: Int = 5, ahead: Bool = false, extraNew: Bool = false, near: NSRect? = nil) {
        session = Session(active: true, left: max, done: 0, ahead: ahead, extraNew: extraNew, near: near)
        nextInSession()
    }

    private func nextInSession() {
        guard session.active, session.left > 0,
              let it = state.nextCandidate(includeNotDue: session.ahead, ignoreNewCap: session.extraNew, manual: true) else {
            endSession()
            return
        }
        state.recordPrompt(it, reminder: false)
        let m = makeCard(it, header: "Ôn ngay · thẻ \(session.done + 1)/\(session.done + session.left)")
        present(AnyView(ReminderCardView(model: m, state: state)), key: true, near: session.near)
        ensureCard(for: it.id, transient: nil)
    }

    private func endSession() {
        let done = session.done
        let near = session.near
        session.active = false
        state.markSessionEnd()
        model = nil
        translateModel = nil
        let view = SessionEndView(
            done: done, counts: state.counts(), study: state.studyCounts(), week: WeekStats.text(state.weekStats()),
            onAhead: { [weak self] in self?.startSession(max: 3, ahead: true) },
            onMoreNew: { [weak self] in self?.startSession(max: 3, extraNew: true) },
            onClose: { [weak self] in self?.dismiss() })
        present(AnyView(view), key: true, near: near)
    }

    // MARK: Giải thích nhanh và dịch ý

    func explainText(_ raw: String, noteID: UUID?, near: NSRect? = nil) {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = NoteParser.parseLine(cleaned) else {
            NSSound.beep()
            return
        }
        if TextTools.isLikelyVietnamese(parsed.front) {
            translate(vi: NoteParser.stripMarker(cleaned), noteID: noteID, near: near)
        } else {
            explain(front: parsed.front, hint: parsed.hint, noteID: noteID, near: near)
        }
    }

    private func explain(front: String, hint: String?, noteID: UUID?, near: NSRect?) {
        state.reconcileNow()
        let key = TextTools.normalizeKey(front)
        var transient: StudyItem?
        let id: UUID
        if let it = state.item(forKey: key), it.active {
            id = it.id
        } else {
            let t = StudyItem(front: front, hint: hint, examples: [], noteID: noteID ?? UUID(), now: Date())
            transient = t
            id = t.id
        }
        let m = CardModel(itemID: id, mode: .explain, stage: .revealed, header: "Giải thích nhanh")
        m.transient = transient
        wire(m)
        present(AnyView(ReminderCardView(model: m, state: state)), key: true, near: near)
        ensureCard(for: id, transient: transient)
    }

    private func translate(vi: String, noteID: UUID?, near: NSRect?) {
        let tm = TranslateModel(vi: vi)
        tm.hasNote = noteID != nil
        tm.noteIsStudy = noteID.flatMap { state.note($0) }?.studyEnabled ?? false
        model = nil
        translateModel = tm
        tm.onClose = { [weak self] in self?.dismiss() }
        tm.onAdd = { [weak self] en, viText in
            guard let self else { return }
            let line = viText.isEmpty ? en : "\(en)        \(viText)"
            if let id = noteID {
                self.state.appendLine(line, to: id)
            } else {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(line, forType: .string)
            }
        }
        tm.onRetry = { [weak self, weak tm] in
            guard let self, let tm else { return }
            self.runTranslate(tm)
        }
        present(AnyView(TranslateView(model: tm)), key: true, near: near)
        runTranslate(tm)
    }

    private func runTranslate(_ tm: TranslateModel) {
        tm.loading = true
        tm.error = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                tm.result = try await self.state.translate(vi: tm.vi, context: "")
            } catch {
                tm.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            tm.loading = false
        }
    }

    // MARK: Nối dây

    private func wire(_ m: CardModel) {
        model = m
        translateModel = nil
        m.onReveal = { [weak self, weak m] in
            guard let self, let m else { return }
            m.stage = .revealed
            self.ensureCard(for: m.itemID, transient: m.transient)
            self.dismissTimer?.invalidate()
        }
        m.onAnswer = { [weak self, weak m] in
            guard let self, let m else { return }
            let item = m.transient ?? self.state.item(m.itemID)
            let target = AnswerCheck.target(front: item?.front ?? "", cardPhrase: (m.transientCard ?? item?.card)?.phrase,
                                            typed: m.answer)
            let r = AnswerCheck.check(typed: m.answer, target: target)
            m.result = r
            self.showVerdict(m, grade: r.grade, kind: m.stage == .copy ? "prompt" : "recall", correct: r.verdict == .correct)
        }
        m.onGrade = { [weak self, weak m] g in self?.handleGrade(g, m) }
        m.onSkip = { [weak self, weak m] in self?.handleSkip(m) }
        m.onClose = { [weak self] in self?.dismiss() }
        m.onContinue = { [weak self, weak m] in self?.advance(after: m) }
        m.onCheck = { [weak self, weak m] in self?.check(m) }
        m.onSave = { [weak self, weak m] en, vi in
            guard let self, let m else { return }
            let line = vi.isEmpty ? en : "\(en)        \(vi)"
            if let id = (m.transient ?? self.state.item(m.itemID))?.sourceNoteIDs.first {
                self.state.appendLine(line, to: id)
            } else {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(line, forType: .string)
            }
        }
        m.onRetry = { [weak self, weak m] in
            guard let self, let m else { return }
            m.transientError = nil
            if m.transient != nil {
                m.transientCard = nil
                self.ensureCard(for: m.itemID, transient: m.transient)
            } else {
                Task { @MainActor in await self.state.generateCard(for: m.itemID, force: true) }
            }
        }
    }

    private func handleGrade(_ g: Grade, _ m: CardModel?) {
        guard let m else { return }
        if m.transient == nil { state.grade(m.itemID, g, kind: m.result == nil ? "prompt" : "recall") }
        if session.active {
            session.done += 1
            session.left -= 1
            nextInSession()
        } else {
            m.stage = .done
            m.doneText = "Đã ghi: \(g.label)"
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 900_000_000)
                if self?.model === m { self?.dismiss() }
            }
        }
    }

    /// Chấm theo kết quả gõ, báo đúng/sai, rồi tự đóng (hay sang thẻ kế trong buổi ôn). Không hỏi thêm gì.
    private func showVerdict(_ m: CardModel, grade g: Grade, kind: String, correct: Bool) {
        dismissTimer?.invalidate()
        if m.transient == nil {
            state.grade(m.itemID, g, kind: kind)
            if let due = state.item(m.itemID)?.srs.due {
                m.closingText = "lần tới " + state.reminderTimeText(due)
            }
        }
        m.stage = .verdict
        let wait: UInt64 = correct ? 1_500_000_000 : 3_200_000_000
        Task { @MainActor [weak self, weak m] in
            try? await Task.sleep(nanoseconds: wait)
            self?.advance(after: m)
        }
    }

    /// Sau bước kết quả: buổi ôn thì sang thẻ kế, không thì đóng. Gọi hai lần (Enter rồi hết giờ) chỉ có tác dụng một lần.
    private func advance(after m: CardModel?) {
        guard let m, model === m, m.stage == .verdict else { return }
        m.stage = .done
        if session.active {
            session.done += 1
            session.left -= 1
            nextInSession()
        } else {
            dismiss()
        }
    }

    private func clockText() -> String {
        let f = DateFormatter()
        f.timeZone = state.settings.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: Date())
    }

    private func handleSkip(_ m: CardModel?) {
        guard let m else { return }
        state.setCooldown(m.itemID, minutes: 30)
        if session.active {
            session.left -= 1
            nextInSession()
        } else {
            dismiss()
        }
    }

    private func check(_ m: CardModel?) {
        guard let m, !m.checking else { return }
        let sentence = m.sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sentence.isEmpty else { return }
        let item = m.transient ?? state.item(m.itemID)
        let card = m.transientCard ?? item?.card
        let phrase = card?.phrase.nilIfEmpty ?? item?.front ?? ""
        let meaning = card?.meaningVI.nilIfEmpty ?? item?.hint
        let task = card?.quick?.promptVI
        m.checking = true
        m.errorText = nil
        m.feedback = nil
        m.fixAnswer = ""
        m.fixResult = nil
        m.fixRevealed = false
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let fb = try await self.state.checkSentence(phrase: phrase, meaning: meaning, task: task, sentence: sentence)
                m.feedback = fb
                // Câu tự đặt đúng ngay lần đầu và dùng đúng cụm: tính vào "đã thuộc" (chỉ với cụm đã lưu, không với thẻ giải thích tạm).
                if fb.verdict == "good", fb.usedPhraseOK == true, m.transient == nil, !m.sentenceLogged {
                    m.sentenceLogged = true
                    self.state.logSentence(m.itemID)
                }
            } catch {
                m.errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
            m.checking = false
        }
    }

    /// Soạn thẻ AI nếu chưa có (thẻ đã lưu thì để AppState lo, dòng chưa thuộc thẻ nào thì soạn tạm trong cửa sổ).
    private func ensureCard(for id: UUID, transient: StudyItem?) {
        if let t = transient, let m = model {
            guard m.transientCard == nil, !m.transientLoading, state.settings.aiEnabled else { return }
            m.transientLoading = true
            Task { @MainActor [weak self] in
                guard let self else { return }
                do {
                    m.transientCard = try await self.state.transientCard(front: t.front, hint: t.hint, examples: t.examples)
                    m.transientError = nil
                } catch {
                    m.transientError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                }
                m.transientLoading = false
            }
            return
        }
        if let it = state.item(id), it.card == nil {
            Task { @MainActor [weak self] in await self?.state.generateCard(for: it.id) }
        }
    }
}
