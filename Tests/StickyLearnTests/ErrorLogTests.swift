import Testing
import Foundation
@testable import StickyLearn

/// Đọc bảng Sổ lỗi của NHAT-KY.md và che thẻ trùng lỗi đang chờ kiểm (không ôn trước ngày kiểm).
@Suite("ErrorLog")
struct ErrorLogTests {
    static let log = """
    # Nhật ký học

    ### Sổ lỗi — lỗi cụm và dùng từ (tối đa 5)

    | Lỗi (đúng ← sai hay gặp) | Sai gần nhất | Kiểm +7 | Kiểm +14 | Ghi chú |
    |---|---|---|---|---|
    | `there is/are` ← `have`; nghe rụng `there's` | 03/12 (câu 10) | ~10/12 | ~17/12 | bền nhất |
    | `talked about` ← `said about` | 02/12 | ~09/12 | ~16/12 | |
    | `decided to + V` ← `decided to I return` | 02/12 | ~09/12 | ~16/12 | |
    | `go home` ← `go to home` | 20/11 | qua 27/11 | qua 04/12 | |

    ### Theo dõi hình thái

    | Ngày | `-s` |
    |---|---|
    | `walks` | 50% |
    """

    var entries: [ErrorEntry] { ErrorLog.parse(Self.log, now: date(2026, 12, 4, 9), calendar: vnCalendar) }

    @Test func readsOnlyTheErrorTable() {
        let e = entries
        #expect(e.map(\.correct) == [["there is/are"], ["talked about"], ["decided to + V"], ["go home"]])
        #expect(e.map(\.pending) == [true, true, true, false])
        #expect(e[0].check7 == date(2026, 12, 10) && e[1].check14 == date(2026, 12, 16))
        #expect(ErrorLog.parse("# Không có sổ lỗi", now: date(2026, 12, 4), calendar: vnCalendar).isEmpty)
    }

    @Test func hidesCardsThatOverlapPendingErrors() {
        let fronts = ["there", "There's lots of", "decide", "talk about", "about", "to", "deal with a complaint", "go home"]
        let items = fronts.map { makeItem($0) }
        let hidden = PhraseGuard.hidden(items, errors: entries)
        #expect(items.filter { hidden.contains($0.id) }.map(\.front) == ["there", "There's lots of", "decide", "talk about"])
        #expect(PhraseGuard.alternatives("there is/are") == ["there is", "there are"])
        #expect(PhraseGuard.alternatives("decided to + V") == ["decided to"])
    }

    @Test func placeholderInTheCorrectFormStandsForAnyWords() {
        // Dòng thật của Sổ lỗi: "danh sách X" = `the X list` / `the list of X`.
        let list = ErrorEntry(title: "", correct: ["the X list", "the list of X"], check7: nil, check14: nil, pending: true)
        let fronts = ["check the bug list", "the list of bugs", "the list of", "a long list", "the bug"]
        let items = fronts.map { makeItem($0) }
        let hidden = PhraseGuard.hidden(items, errors: [list])
        #expect(items.filter { hidden.contains($0.id) }.map(\.front) == ["check the bug list", "the list of bugs", "the list of"])
        // Chỉ còn ô trống và chữ nhỏ thì không che hết mọi thẻ.
        let vague = ErrorEntry(title: "", correct: ["the X"], check7: nil, check14: nil, pending: true)
        #expect(PhraseGuard.hidden(items, errors: [vague]).isEmpty)
    }

    @MainActor @Test func unreadableLogIsReadAgainWithoutTheFileChanging() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("stickylearn-errorlog-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent(ErrorLog.fileName)
        try Data(Self.log.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path) }
        let state = AppState(store: JSONStore(directory: root.appendingPathComponent("data")))
        state.updateSettings { $0.studyFolder = root.path }
        _ = state.addNote(text: "there\ndeal with a complaint\n", study: true, isOpen: false)
        state.reloadErrorLog(force: true)
        #expect(state.hiddenItemIDs.isEmpty && state.errorLogStatus.hasPrefix("Không đọc được"))

        // Được cấp quyền: đổi quyền không đổi giờ sửa file, tick thường vẫn phải đọc lại.
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        state.reloadErrorLog()
        #expect(state.hiddenItemIDs.count == 1 && state.errorLogStatus.hasPrefix("Sổ lỗi có 4 lỗi"))
    }

    @MainActor @Test func newCardsUseTheDailyLimitOnceWhenStartedNotEachTimeShown() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("stickylearn-newcap-" + UUID().uuidString)
        let state = AppState(store: JSONStore(directory: root))
        state.updateSettings { $0.hideErrorCards = false }
        _ = state.addNote(text: "deal with a complaint\nin a while\n", study: true, isOpen: false)
        let limit = state.settings.reminders.maxNewPerDay
        let it = try #require(state.data.items.first)
        // Thẻ cụm mới hiện, tự ẩn, rồi hiện lại: chưa bắt đầu học nên chưa tính.
        state.recordPrompt(it, reminder: true)
        state.recordPrompt(it, reminder: true)
        #expect(state.newBudget == limit)
        state.grade(it.id, .good, kind: "prompt")
        #expect(state.newBudget == limit - 1)
        // Chấm lại cụm đã bắt đầu không ăn thêm suất.
        state.grade(it.id, .good, kind: "recall")
        #expect(state.newBudget == limit - 1)
    }

    @Test func findsTheFolder() {
        #expect(ErrorLog.folder(setting: nil, environment: [ErrorLog.envKey: "/tmp/ban-chep"])?.path == "/tmp/ban-chep")
        #expect(ErrorLog.folder(setting: "/a/english", environment: [:])?.path == "/a/english")
        #expect(ErrorLog.folder(setting: "", environment: [:]) == nil)
    }

    @Test func oldSettingsStillLoad() throws {
        let s = try JSONStore.makeDecoder().decode(Settings.self, from: Data(#"{"followPlan":true}"#.utf8))
        #expect(s.hideErrorCards && s.studyFolder == nil)
    }

    @MainActor @Test func appStateSkipsHiddenCardsAndFollowsTheFile() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("stickylearn-errorlog-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent(ErrorLog.fileName)
        try Data(Self.log.utf8).write(to: file)
        let state = AppState(store: JSONStore(directory: root.appendingPathComponent("data")))
        state.updateSettings { $0.studyFolder = root.path }
        _ = state.addNote(text: "there\ntalk about\ndeal with a complaint\n", study: true, isOpen: false)
        let byFront = Dictionary(uniqueKeysWithValues: state.data.items.map { ($0.front, $0.id) })
        #expect(state.hiddenItemIDs == [byFront["there"]!, byFront["talk about"]!])
        #expect(state.errorLogStatus.hasPrefix("Sổ lỗi có 4 lỗi, 3 lỗi đang chờ kiểm"))
        let upcoming = Set(state.upcomingReminders(now: date(2026, 12, 7, 9)).map(\.itemID))
        #expect(upcoming == [byFront["deal with a complaint"]!])
        #expect(state.nextCandidate(includeNotDue: true, ignoreNewCap: true, manual: true)?.front == "deal with a complaint")

        // AI ghi "qua" vào sổ: lần đọc sau (file đổi giờ sửa) thì thẻ trở lại.
        let passed = Self.log.replacingOccurrences(of: "~09/12 | ~16/12", with: "qua 09/12 | qua 16/12")
        try Data(passed.utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(60)], ofItemAtPath: file.path)
        state.reloadErrorLog()
        #expect(state.hiddenItemIDs == [byFront["there"]!])

        state.updateSettings { $0.hideErrorCards = false }
        #expect(state.hiddenItemIDs.isEmpty && state.errorLogStatus == "Đang tắt.")
    }
}
