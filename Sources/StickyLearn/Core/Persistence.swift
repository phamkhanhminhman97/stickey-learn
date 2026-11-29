import Foundation

/// Lưu toàn bộ dữ liệu vào một file JSON trong Application Support.
/// Ghi nguyên tử, có sao lưu mỗi ngày, và khi file hỏng thì giữ bản hỏng lại rồi khôi phục từ bản sao lưu mới nhất.
final class JSONStore {
    let directory: URL
    private let fm = FileManager.default

    init(directory: URL) {
        self.directory = directory
    }

    static func defaultDirectory() -> URL {
        // STICKYLEARN_DATA_DIR cho phép chạy thử trên dữ liệu riêng mà không đụng ghi chú thật.
        if let override = ProcessInfo.processInfo.environment["STICKYLEARN_DATA_DIR"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("StickyLearn", isDirectory: true)
    }

    var dataURL: URL { directory.appendingPathComponent("data.json") }
    var backupsURL: URL { directory.appendingPathComponent("backups", isDirectory: true) }

    struct LoadResult {
        var data: AppData
        var message: String?
    }

    static func makeEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }

    static func makeDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    func load() -> LoadResult {
        guard fm.fileExists(atPath: dataURL.path) else { return LoadResult(data: AppData(), message: nil) }
        do {
            let bytes = try Data(contentsOf: dataURL)
            return LoadResult(data: try Self.makeDecoder().decode(AppData.self, from: bytes), message: nil)
        } catch {
            let stamp = Int(Date().timeIntervalSince1970)
            let corrupt = directory.appendingPathComponent("data.corrupt-\(stamp).json")
            try? fm.moveItem(at: dataURL, to: corrupt)
            if let backup = newestBackup(),
               let bytes = try? Data(contentsOf: backup),
               let data = try? Self.makeDecoder().decode(AppData.self, from: bytes) {
                return LoadResult(data: data, message: "File dữ liệu bị hỏng nên đã khôi phục từ bản sao lưu \(backup.lastPathComponent). Bản hỏng được giữ ở \(corrupt.lastPathComponent).")
            }
            return LoadResult(data: AppData(), message: "File dữ liệu bị hỏng và chưa có bản sao lưu. Bản hỏng được giữ ở \(corrupt.lastPathComponent).")
        }
    }

    func save(_ data: AppData) throws {
        try fm.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let bytes = try Self.makeEncoder().encode(data)
        try bytes.write(to: dataURL, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: dataURL.path)
    }

    func newestBackup() -> URL? {
        backupFiles().last
    }

    private func backupFiles() -> [URL] {
        let files = (try? fm.contentsOfDirectory(at: backupsURL, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.lastPathComponent.hasPrefix("data-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Mỗi ngày một bản sao lưu, giữ 14 bản gần nhất.
    func backupIfNeeded(now: Date, timeZone: TimeZone, keep: Int = 14) {
        guard fm.fileExists(atPath: dataURL.path) else { return }
        let target = backupsURL.appendingPathComponent("data-\(DayKey.key(for: now, timeZone: timeZone)).json")
        if !fm.fileExists(atPath: target.path) {
            try? fm.createDirectory(at: backupsURL, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try? fm.copyItem(at: dataURL, to: target)
        }
        let files = backupFiles()
        if files.count > keep {
            for f in files.prefix(files.count - keep) { try? fm.removeItem(at: f) }
        }
    }
}
