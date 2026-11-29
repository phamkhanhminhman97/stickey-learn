import Testing
import Foundation
@testable import StickyLearn

@Suite("JSONStore")
struct PersistenceTests {
    func tempStore() -> JSONStore {
        JSONStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("stickylearn-test-" + UUID().uuidString))
    }

    @Test func missingFileGivesEmptyDataWithoutMessage() {
        let r = tempStore().load()
        #expect(r.message == nil)
        #expect(r.data.notes.isEmpty)
        #expect(r.data.settings == Settings())
    }

    @Test func roundTripKeepsEverything() throws {
        let store = tempStore()
        var d = AppData()
        d.notes = [Note(text: "hello", color: .green, frame: Rect(x: 1, y: 2, w: 300, h: 200),
                        isPinned: true, studyEnabled: true, now: date(2026, 11, 29, 9))]
        var item = makeItem("It depends", hint: "tuỳ")
        item.card = Card(phrase: "It depends", meaningVI: "Tuỳ", kind: "mẫu câu", usage: ["a"],
                         examples: [.init(en: "It depends.", vi: "Tuỳ.")],
                         mistakes: [.init(wrong: "x", right: "y", whyVI: "z")],
                         sound: .init(heardAs: "it-dép-pen", code: "1"), quick: .init(promptVI: "Đặt câu"))
        item.log = [ReviewLog(date: date(2026, 11, 29, 9), grade: .good, kind: "prompt")]
        d.items = [item]
        d.settings.model = "other-model"
        d.settings.reminders.intervalMinutes = 30
        d.errorStats = ["article": 3]
        d.runtime.lastPromptAt = date(2026, 11, 29, 8)
        d.runtime.days["2026-11-29"] = DayStat(counts: ["prompts": 2])
        try store.save(d)
        let r = store.load()
        #expect(r.message == nil)
        #expect(r.data == d)
    }

    @Test func savedFileIsPrivate() throws {
        let store = tempStore()
        try store.save(AppData())
        let attrs = try FileManager.default.attributesOfItem(atPath: store.dataURL.path)
        #expect((attrs[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }

    @Test func olderOrPartialFilesStillLoad() throws {
        let store = tempStore()
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        let json = #"{"notes":[{"text":"hi there","color":"green"}],"items":[{"front":"It depends"}]}"#
        try Data(json.utf8).write(to: store.dataURL)
        let r = store.load()
        #expect(r.message == nil)
        #expect(r.data.notes.first?.text == "hi there")
        #expect(r.data.notes.first?.color == .green)
        #expect(r.data.notes.first?.isOpen == true)
        #expect(r.data.items.first?.key == "it depends")
        #expect(r.data.settings.model == Settings().model)
    }

    @Test func corruptFileFallsBackToTheNewestBackupAndKeepsTheBadFile() throws {
        let store = tempStore()
        var d = AppData()
        d.notes = [Note(text: "precious", now: date(2026, 11, 28, 9))]
        try store.save(d)
        store.backupIfNeeded(now: date(2026, 11, 28, 10), timeZone: vnZone)
        try Data("{ not json".utf8).write(to: store.dataURL)
        let r = store.load()
        #expect(r.data.notes.first?.text == "precious")
        #expect(r.message != nil)
        let names = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
        #expect(names.contains { $0.hasPrefix("data.corrupt-") })
    }

    @Test func corruptFileWithoutBackupStartsEmptyButKeepsTheBadFile() throws {
        let store = tempStore()
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try Data("garbage".utf8).write(to: store.dataURL)
        let r = store.load()
        #expect(r.data.notes.isEmpty)
        #expect(r.message?.contains("chưa có bản sao lưu") == true)
        let names = try FileManager.default.contentsOfDirectory(atPath: store.directory.path)
        #expect(names.contains { $0.hasPrefix("data.corrupt-") })
    }

    @Test func backupsAreOnePerDayAndPrunedToFourteen() throws {
        let store = tempStore()
        try store.save(AppData())
        for day in 1...20 { store.backupIfNeeded(now: date(2026, 11, day, 9), timeZone: vnZone, keep: 14) }
        store.backupIfNeeded(now: date(2026, 11, 20, 22), timeZone: vnZone, keep: 14)
        let names = try FileManager.default.contentsOfDirectory(atPath: store.backupsURL.path).sorted()
        #expect(names.count == 14)
        #expect(names.first == "data-2026-11-07.json")
        #expect(names.last == "data-2026-11-20.json")
    }

    @Test func dayKeyUsesTheGivenTimeZone() {
        let late = date(2026, 11, 29, 23, 50)
        #expect(DayKey.key(for: late, timeZone: vnZone) == "2026-11-29")
        #expect(DayKey.key(for: late, timeZone: TimeZone(identifier: "Asia/Tokyo")!) == "2026-11-30")
    }
}
