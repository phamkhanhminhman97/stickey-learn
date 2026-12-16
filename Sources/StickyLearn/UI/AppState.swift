import AppKit
import SwiftUI

extension Notification.Name {
    /// Một ghi chú đổi (màu, ghim, chế độ học, hoặc chữ bị nơi khác sửa). object = UUID của ghi chú.
    static let stickyNoteChanged = Notification.Name("StickyLearn.noteChanged")
    /// Thêm, xoá, mở hoặc đóng ghi chú. object = UUID của ghi chú.
    static let stickyNotesStructureChanged = Notification.Name("StickyLearn.notesStructureChanged")
    static let stickyItemsChanged = Notification.Name("StickyLearn.itemsChanged")
}

enum AIStatus: Equatable {
    case unknown
    case ok
    case down(String)
}

/// Ghi chú đọc từ nơi khác (Stickies, clipboard) để nhập vào.
struct ImportedNote {
    var text: String
    var date: Date?

    /// Nhiều dòng "cụm tiếng Anh + nghĩa tiếng Việt" thì nhiều khả năng là sticky học từ.
    static func looksLikeVocabulary(_ text: String) -> Bool {
        let e = NoteParser.parse(text)
        return e.count >= 3 && e.filter { $0.hint != nil }.count >= 2
    }
}

/// Bộ não của ứng dụng: giữ dữ liệu, lịch ôn, và các lời gọi AI. Cửa sổ và thẻ nhắc chỉ đọc và ra lệnh qua đây.
@MainActor
final class AppState: ObservableObject {
    let store: JSONStore
    @Published private(set) var data: AppData
    @Published private(set) var aiStatus: AIStatus = .unknown
    @Published private(set) var generating: Set<UUID> = []
    /// Kết quả lần xét nhắc gần nhất (15 giây một lần): có thì Lịch nhắc nói được vì sao chưa nhắc.
    @Published var reminderDecision: ReminderDecision?
    /// Bảng Sổ lỗi đọc từ NHAT-KY.md: thẻ trùng dạng đúng của lỗi chưa kiểm bị che tới khi kiểm xong.
    @Published private(set) var errorEntries: [ErrorEntry] = []
    /// Kết quả lần đọc NHAT-KY.md gần nhất, hiện trong Cài đặt.
    @Published private(set) var errorLogStatus = ""
    private var errorLogStamp: (path: String, modified: Date?)?
    let loadMessage: String?
    private(set) var isTerminating = false

    private var saveTask: Task<Void, Never>?
    private var reconcileTask: Task<Void, Never>?
    private var lastBackupDay = ""

    init(store: JSONStore) {
        self.store = store
        let r = store.load()
        data = r.data
        loadMessage = r.message
    }

    // MARK: Lưu trữ

    func scheduleSave(after delay: Double = 0.6) {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            if Task.isCancelled { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        do {
            try store.save(data)
        } catch {
            NSLog("StickyLearn: không lưu được dữ liệu: \(error.localizedDescription)")
        }
    }

    func prepareToTerminate() {
        isTerminating = true
        saveNow()
    }

    /// Việc vặt định kỳ: sao lưu mỗi ngày, bỏ cooldown đã hết hạn.
    func housekeeping(now: Date = Date()) {
        let day = dayKey(now)
        if day != lastBackupDay {
            lastBackupDay = day
            saveNow()
            store.backupIfNeeded(now: now, timeZone: settings.timeZone)
        }
        let before = data.runtime.itemCooldown.count
        data.runtime.itemCooldown = data.runtime.itemCooldown.filter { $0.value > now }
        if data.runtime.itemCooldown.count != before { scheduleSave() }
    }

    // MARK: Sổ lỗi (NHAT-KY.md)

    /// Đọc lại bảng Sổ lỗi khi file đổi (bộ nhắc gọi mỗi 15 giây). Không đọc được thì không che thẻ nào.
    func reloadErrorLog(force: Bool = false, now: Date = Date()) {
        func status(_ s: String) { if errorLogStatus != s { errorLogStatus = s } }
        guard settings.hideErrorCards, let folder = ErrorLog.folder(setting: settings.studyFolder) else {
            errorLogStamp = nil
            if !errorEntries.isEmpty { errorEntries = [] }
            status(settings.hideErrorCards ? "Chưa có thư mục english." : "Đang tắt.")
            return
        }
        let file = folder.appendingPathComponent(ErrorLog.fileName)
        let modified = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
        if !force, let s = errorLogStamp, s.path == file.path, s.modified == modified { return }
        errorLogStamp = (file.path, modified)
        do {
            let entries = ErrorLog.parse(try String(contentsOf: file, encoding: .utf8), now: now, calendar: settings.calendar)
            if entries != errorEntries { errorEntries = entries }
            status("Sổ lỗi có \(entries.count) lỗi, \(entries.filter(\.pending).count) lỗi đang chờ kiểm.")
        } catch {
            // Đọc lỗi (chưa có quyền, file iCloud chưa tải về) thì lần tick sau đọc lại, kể cả khi giờ sửa file không đổi.
            errorLogStamp = nil
            if !errorEntries.isEmpty { errorEntries = [] }
            status("Không đọc được \(file.path) (\(error.localizedDescription)). Cho phép ở System Settings → Privacy & Security → Files and Folders.")
        }
    }

    /// Thẻ trùng lỗi đang chờ kiểm: không được ôn trước nên tạm không nhắc, không đưa vào "Học ngay".
    var hiddenItemIDs: Set<UUID> { PhraseGuard.hidden(data.items, errors: errorEntries) }

    private var studyItems: [StudyItem] {
        let hidden = hiddenItemIDs
        return hidden.isEmpty ? data.items : data.items.filter { !hidden.contains($0.id) }
    }

    // MARK: Cài đặt

    var settings: Settings { data.settings }

    func updateSettings(_ change: (inout Settings) -> Void) {
        var s = data.settings
        change(&s)
        guard s != data.settings else { return }
        let log = (s.hideErrorCards, s.studyFolder) != (data.settings.hideErrorCards, data.settings.studyFolder)
        data.settings = s
        scheduleSave()
        if log { reloadErrorLog(force: true) }
    }

    var apiKey: String { KeyFile.read(store.directory) ?? "" }

    func setAPIKey(_ key: String) {
        KeyFile.write(store.directory, key)
        objectWillChange.send()
    }

    // MARK: Ghi chú

    func note(_ id: UUID) -> Note? { data.notes.first { $0.id == id } }

    private func mutateNote(_ id: UUID, notify: Bool = true, touch: Bool = true, _ change: (inout Note) -> Void) {
        guard let i = data.notes.firstIndex(where: { $0.id == id }) else { return }
        change(&data.notes[i])
        if touch { data.notes[i].updatedAt = Date() }
        scheduleSave()
        if notify { NotificationCenter.default.post(name: .stickyNoteChanged, object: id) }
    }

    @discardableResult
    func addNote(text: String = "", study: Bool = false, color: NoteColor = .yellow,
                 frame: Rect? = nil, isOpen: Bool = true) -> Note {
        let n = Note(text: text, color: color, frame: frame, isOpen: isOpen, studyEnabled: study,
                     fontSize: data.settings.defaultFontSize)
        data.notes.append(n)
        if study { reconcileNow() }
        scheduleSave()
        NotificationCenter.default.post(name: .stickyNotesStructureChanged, object: n.id)
        return n
    }

    func updateText(_ id: UUID, _ text: String) {
        mutateNote(id, notify: false) { $0.text = text }
        if note(id)?.studyEnabled == true { scheduleReconcile() }
    }

    func setColor(_ id: UUID, _ c: NoteColor) { mutateNote(id) { $0.color = c } }
    func setPinned(_ id: UUID, _ v: Bool) { mutateNote(id) { $0.isPinned = v } }
    func setFontSize(_ id: UUID, _ v: Double) { mutateNote(id) { $0.fontSize = min(max(v, 9), 40) } }
    func setFrame(_ id: UUID, _ r: Rect) { mutateNote(id, notify: false, touch: false) { $0.frame = r } }

    func setStudy(_ id: UUID, _ v: Bool) {
        mutateNote(id) { $0.studyEnabled = v }
        reconcileNow()
    }

    func setOpen(_ id: UUID, _ v: Bool) {
        mutateNote(id, notify: false) { $0.isOpen = v }
        NotificationCenter.default.post(name: .stickyNotesStructureChanged, object: id)
    }

    func deleteNote(_ id: UUID) {
        data.notes.removeAll { $0.id == id }
        reconcileNow()
        scheduleSave()
        NotificationCenter.default.post(name: .stickyNotesStructureChanged, object: id)
    }

    /// Thêm một dòng vào cuối ghi chú (ví dụ cách nói AI gợi ý); cửa sổ sẽ tự cập nhật.
    func appendLine(_ line: String, to id: UUID) {
        guard let n = note(id) else { return }
        let sep = n.text.isEmpty || n.text.hasSuffix("\n") ? "" : "\n"
        let newText = n.text + sep + line + "\n"
        mutateNote(id) { $0.text = newText }
        if n.studyEnabled { scheduleReconcile(after: 0.2) }
    }

    @discardableResult
    func importNotes(_ list: [ImportedNote]) -> Int {
        var added = 0
        for imp in list {
            let text = imp.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { continue }
            if data.notes.contains(where: { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) == text }) { continue }
            addNote(text: imp.text, study: ImportedNote.looksLikeVocabulary(text))
            added += 1
        }
        return added
    }

    // MARK: Thẻ học

    func scheduleReconcile(after delay: Double = 1.5) {
        reconcileTask?.cancel()
        reconcileTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            if Task.isCancelled { return }
            self?.reconcileNow()
        }
    }

    func reconcileNow() {
        reconcileTask?.cancel()
        let merged = ItemSync.reconcile(items: data.items, notes: data.notes, now: Date())
        guard merged != data.items else { return }
        data.items = merged
        scheduleSave()
        NotificationCenter.default.post(name: .stickyItemsChanged, object: nil)
    }

    func item(_ id: UUID) -> StudyItem? { data.items.first { $0.id == id } }
    func item(forKey key: String) -> StudyItem? { data.items.first { $0.key == key } }
    var liveItems: [StudyItem] { data.items.filter { Scheduler.isLive($0) } }
    func counts() -> Scheduler.Counts { Scheduler.counts(items: data.items, now: Date()) }

    private func mutateItem(_ id: UUID, notify: Bool = true, _ change: (inout StudyItem) -> Void) {
        guard let i = data.items.firstIndex(where: { $0.id == id }) else { return }
        change(&data.items[i])
        scheduleSave()
        if notify { NotificationCenter.default.post(name: .stickyItemsChanged, object: nil) }
    }

    func toggleSuspended(_ id: UUID) {
        mutateItem(id) { $0.suspended.toggle() }
    }

    /// Hẹn giờ nhắc riêng cho một cụm (nil = bỏ hẹn, quay về lịch nhắc thường).
    func setRemindAt(_ id: UUID, _ date: Date?) {
        mutateItem(id) {
            $0.remindAt = date
            if date != nil { $0.suspended = false }
        }
        objectWillChange.send()
    }

    /// Cụm đã tới giờ hẹn riêng.
    func pinnedDue(now: Date = Date()) -> StudyItem? { Scheduler.pinnedDue(items: studyItems, now: now) }

    /// Mốc "sáng mai": giờ bắt đầu nhắc của ngày mai.
    func tomorrowMorning(now: Date = Date()) -> Date {
        Scheduler.startOfDay(now, plusDays: 1, calendar: settings.calendar, minuteOfDay: settings.reminders.activeStartMinute)
    }

    func grade(_ id: UUID, _ g: Grade, kind: String) {
        guard let it = item(id) else { return }
        let now = Date()
        let early = it.srs.phase != .new && it.srs.due > now
        let next = Scheduler.apply(g, to: it.srs, now: now, early: early, config: schedulerConfig, calendar: settings.calendar)
        mutateItem(id) {
            $0.srs = next
            $0.remindAt = nil
            $0.log.append(ReviewLog(date: now, grade: g, kind: kind))
            if $0.log.count > 40 { $0.log.removeFirst($0.log.count - 40) }
        }
        bump("reviews")
        bump("grade_\(g.rawValue)")
        // Hạn mức cụm mới tính theo cụm bắt đầu học (lần chấm đầu), không theo số lần thẻ hiện: thẻ tự ẩn rồi hiện lại không ăn thêm suất.
        if it.srs.phase == .new { bump("newPrompts") }
    }

    /// Câu tự đặt đúng ngay lần đầu: ghi vào nhật ký ôn để tính vào "đã thuộc", không đổi lịch ôn (lịch do thẻ chấm lo).
    func logSentence(_ id: UUID, now: Date = Date()) {
        mutateItem(id, notify: false) {
            $0.log.append(ReviewLog(date: now, grade: .good, kind: "sentence"))
            if $0.log.count > 40 { $0.log.removeFirst($0.log.count - 40) }
        }
    }

    // MARK: Số liệu theo ngày

    /// Thẻ đến hạn từ giờ bắt đầu nhắc của ngày hôm đó, nên đổi giờ nhắc thì lịch ôn đi theo.
    var schedulerConfig: SchedulerConfig {
        var c = SchedulerConfig()
        c.dueMinuteOfDay = settings.reminders.activeStartMinute
        return c
    }

    func dayKey(_ date: Date = Date()) -> String { DayKey.key(for: date, timeZone: settings.timeZone) }

    private func bump(_ key: String, _ n: Int = 1) {
        data.runtime.days[dayKey(), default: DayStat()].add(key, n)
        if data.runtime.days.count > 150 {
            for k in data.runtime.days.keys.sorted().prefix(data.runtime.days.count - 150) { data.runtime.days[k] = nil }
        }
        scheduleSave()
    }

    var today: DayStat { data.runtime.days[dayKey()] ?? DayStat() }
    var promptsToday: Int { today.get("prompts") }
    var newBudget: Int { max(0, settings.reminders.maxNewPerDay - today.get("newPrompts")) }

    func recordPrompt(_ item: StudyItem, reminder: Bool) {
        if reminder {
            data.runtime.lastPromptAt = Date()
            bump("prompts")
        }
        // Thẻ đã hiện thì giờ hẹn riêng xong việc; bấm "Để sau" thì cụm quay về lịch thường.
        if self.item(item.id)?.remindAt != nil { mutateItem(item.id) { $0.remindAt = nil } }
        scheduleSave()
    }

    func markSessionEnd() {
        data.runtime.lastPromptAt = Date()
        scheduleSave()
    }

    func setCooldown(_ id: UUID, minutes: Int) {
        data.runtime.itemCooldown[id.uuidString] = Date().addingTimeInterval(Double(minutes) * 60)
        scheduleSave()
    }

    /// manual = người học tự bấm "Học ngay": bỏ hạn mức cụm mới mỗi ngày và bỏ thời gian chờ cho dòng vừa gõ.
    func nextCandidate(includeNotDue: Bool = false, ignoreNewCap: Bool = false, manual: Bool = false) -> StudyItem? {
        let now = Date()
        if manual, let pinned = pinnedDue(now: now) { return pinned }
        let daily = (ignoreNewCap || manual) ? 99 : newBudget
        return Scheduler.pickNext(items: studyItems, now: now, newBudget: min(daily, studyCounts().freeSlots),
                                  newMinAge: manual ? 0 : 120,
                                  cooldown: data.runtime.itemCooldown, includeNotDue: includeNotDue)
    }

    func pause(until: Date?) {
        data.runtime.pausedUntil = until
        scheduleSave()
        objectWillChange.send()
    }

    var pausedUntil: Date? {
        guard let p = data.runtime.pausedUntil, p > Date() else { return nil }
        return p
    }

    /// Các lần nhắc tự động sắp tới, để màn hình Lịch nhắc cho biết cụm nào được nhắc khi nào.
    func upcomingReminders(limit: Int = 30, now: Date = Date()) -> [ReminderPreview.Slot] {
        ReminderPreview.upcoming(items: studyItems, now: now, lastPromptAt: data.runtime.lastPromptAt,
                                 promptsToday: promptsToday, newPromptsToday: today.get("newPrompts"),
                                 pausedUntil: pausedUntil, cooldown: data.runtime.itemCooldown,
                                 settings: settings.reminders, calendar: settings.calendar,
                                 activeSlots: studyCounts().freeSlots, limit: limit)
    }

    /// Nhịp học của tuần này hoặc tuần trước (xem WeekStats).
    func weekStats(weeksAgo: Int = 0, now: Date = Date()) -> WeekStats.Week {
        WeekStats.week(items: data.items, now: now, weeksAgo: weeksAgo, calendar: settings.calendar)
    }

    struct StudyCounts: Equatable {
        var active: Int
        var limit: Int
        var mastered: Int
        var waiting: Int
        var freeSlots: Int { max(0, limit - active) }
    }

    /// Đang học (đã bắt đầu, chưa thuộc) / giới hạn, đã thuộc, cụm mới đang chờ chỗ.
    func studyCounts() -> StudyCounts {
        let cal = settings.calendar
        return StudyCounts(active: Mastery.activeCount(data.items, calendar: cal), limit: settings.reminders.maxActive,
                           mastered: Mastery.masteredCount(data.items, calendar: cal),
                           waiting: data.items.filter { Scheduler.isLive($0) && $0.srs.phase == .new }.count)
    }

    /// "21:28", "mai 06:00", "02/12 06:00" theo múi giờ trong Cài đặt.
    func reminderTimeText(_ date: Date, now: Date = Date()) -> String {
        let cal = settings.calendar
        let f = DateFormatter()
        f.timeZone = settings.timeZone
        if date <= now { return "bây giờ" }
        // Làm tròn lên phút: 21:27:58 hiện là 21:28, không hứa sớm hơn lúc thẻ có thể hiện.
        let d = Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 60).rounded(.up) * 60)
        if cal.isDate(d, inSameDayAs: now) {
            f.dateFormat = "HH:mm"
            return f.string(from: d)
        }
        f.dateFormat = "HH:mm"
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(d, inSameDayAs: tomorrow) {
            return "mai " + f.string(from: d)
        }
        f.dateFormat = "dd/MM HH:mm"
        return f.string(from: d)
    }

    // MARK: AI qua proxy OpenCodex

    var aiConfig: AIConfig {
        AIConfig(baseURL: settings.baseURL, model: settings.model, apiKey: KeyFile.read(store.directory),
                 reasoningEffort: settings.reasoningEffort)
    }

    private var slips: [(String, Int)] { data.errorStats.map { ($0.key, $0.value) } }

    private func noteAI(_ error: Error) -> String {
        let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        aiStatus = .down(msg)
        return msg
    }

    func generateCard(for id: UUID, force: Bool = false) async {
        guard settings.aiEnabled, let it = item(id), !generating.contains(id) else { return }
        if it.card != nil && !force { return }
        generating.insert(id)
        defer {
            generating.remove(id)
            enrichPending()
        }
        do {
            let card = try await AIClient(config: aiConfig).makeCard(
                front: it.front, hint: it.hint, examples: it.examples, profile: settings.profile, slips: slips)
            mutateItem(id) { $0.card = card; $0.cardError = nil; $0.cardErrorAt = nil }
            aiStatus = .ok
        } catch {
            let msg = noteAI(error)
            mutateItem(id) { $0.cardError = msg; $0.cardErrorAt = Date() }
        }
    }

    /// Soạn thẻ cho một dòng chưa thuộc thẻ nào (giải thích nhanh): không lưu.
    func transientCard(front: String, hint: String?, examples: [String]) async throws -> Card {
        do {
            let c = try await AIClient(config: aiConfig).makeCard(
                front: front, hint: hint, examples: examples, profile: settings.profile, slips: slips)
            aiStatus = .ok
            return c
        } catch {
            _ = noteAI(error)
            throw error
        }
    }

    /// Soạn nền thẻ AI cho các cụm mới (chờ 20 giây cho dòng gõ xong, tối đa 2 yêu cầu cùng lúc, lỗi thì thử lại sau 10 phút).
    func enrichPending() {
        guard settings.aiEnabled else { return }
        let now = Date()
        let todo = data.items.filter {
            Scheduler.isLive($0) && $0.card == nil && !generating.contains($0.id)
                && now.timeIntervalSince($0.createdAt) >= 20
                && ($0.cardErrorAt.map { now.timeIntervalSince($0) > 600 } ?? true)
        }
        for it in todo.prefix(max(0, 2 - generating.count)) {
            let id = it.id
            Task { @MainActor [weak self] in await self?.generateCard(for: id) }
        }
    }

    func regenerateAllCards() {
        for i in data.items.indices { data.items[i].card = nil; data.items[i].cardError = nil; data.items[i].cardErrorAt = nil }
        scheduleSave()
        NotificationCenter.default.post(name: .stickyItemsChanged, object: nil)
        enrichPending()
    }

    func checkSentence(phrase: String, meaning: String?, task: String?, sentence: String) async throws -> SentenceFeedback {
        do {
            let fb = try await AIClient(config: aiConfig).checkSentence(
                phrase: phrase, meaning: meaning, task: task, sentence: sentence, profile: settings.profile, slips: slips)
            for issue in fb.issues { data.errorStats[issue.type, default: 0] += 1 }
            bump("sentences")
            scheduleSave()
            aiStatus = .ok
            return fb
        } catch {
            _ = noteAI(error)
            throw error
        }
    }

    func translate(vi: String, context: String) async throws -> TranslationResult {
        do {
            let r = try await AIClient(config: aiConfig).translate(vi: vi, context: context, profile: settings.profile, slips: slips)
            aiStatus = .ok
            return r
        } catch {
            _ = noteAI(error)
            throw error
        }
    }

    func coachAdvice() async throws -> CoachAdvice {
        do {
            let r = try await AIClient(config: aiConfig).coach(summary: coachSummary(), profile: settings.profile, slips: slips)
            aiStatus = .ok
            return r
        } catch {
            _ = noteAI(error)
            throw error
        }
    }

    func testConnection() async -> (ok: Bool, message: String) {
        do {
            let ids = try await AIClient(config: aiConfig).listModels()
            aiStatus = .ok
            if ids.isEmpty { return (true, "Kết nối được proxy, nhưng proxy chưa trả danh sách model.") }
            if ids.contains(settings.model) { return (true, "Kết nối được. Có model \(settings.model) (\(ids.count) model).") }
            return (false, "Kết nối được proxy nhưng không có model \"\(settings.model)\". Có: " + ids.prefix(6).joined(separator: ", "))
        } catch {
            return (false, noteAI(error))
        }
    }

    func availableModels() async -> [String] {
        (try? await AIClient(config: aiConfig).listModels()) ?? []
    }

    /// Số liệu thật gửi cho "huấn luyện viên" AI: không gửi nội dung ghi chú, chỉ các cụm khó và lỗi hay gặp.
    func coachSummary(now: Date = Date()) -> String {
        let cal = settings.calendar
        var reviews = 0, again = 0, hard = 0, good = 0, easy = 0, sentences = 0, activeDays = 0
        for back in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: -back, to: now),
                  let s = data.runtime.days[DayKey.key(for: d, timeZone: settings.timeZone)] else { continue }
            let r = s.get("reviews")
            if r > 0 || s.get("sentences") > 0 { activeDays += 1 }
            reviews += r
            again += s.get("grade_0"); hard += s.get("grade_1"); good += s.get("grade_2"); easy += s.get("grade_3")
            sentences += s.get("sentences")
        }
        let c = counts()
        var lines = [
            "Last 7 days: active days \(activeDays)/7, card reviews \(reviews) (forgot \(again), hard \(hard), good \(good), easy \(easy)), own sentences checked \(sentences).",
            "Cards: \(c.total) in total, \(c.learned) started, \(c.due) due now, \(c.fresh) not started.",
        ]
        let hardest = liveItems.filter { $0.srs.lapses > 0 }.sorted { $0.srs.lapses > $1.srs.lapses }.prefix(6)
            .map { "\"\($0.front)\" (forgotten \($0.srs.lapses)x)" }
        if !hardest.isEmpty { lines.append("Hardest phrases: " + hardest.joined(separator: "; ") + ".") }
        if let s = Prompts.slipsLine(slips) { lines.append(s) }
        if reviews < 10 { lines.append("Note: very little data so far; say so instead of drawing strong conclusions.") }
        return lines.joined(separator: "\n")
    }

    // MARK: Trạng thái nhắc cho menu

    func reminderStatusText(now: Date = Date()) -> String {
        let s = settings.reminders
        if !s.enabled { return "Nhắc học: đang tắt" }
        if let p = pausedUntil {
            let f = DateFormatter()
            f.timeZone = settings.timeZone
            f.dateFormat = Calendar.current.isDate(p, inSameDayAs: now) ? "HH:mm" : "dd/MM HH:mm"
            return "Tạm dừng đến \(f.string(from: p))"
        }
        if !ReminderPolicy.isWithinActiveHours(now, s, settings.calendar) { return "Ngoài giờ nhắc (yên tĩnh)" }
        return "Hôm nay đã nhắc \(promptsToday)/\(s.maxPromptsPerDay) lần"
    }
}
