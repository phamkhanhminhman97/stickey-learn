import AppKit

/// Nhập chữ từ ứng dụng Stickies của macOS. Chỉ đọc, không sửa hay xoá gì trong Stickies.
enum StickiesImporter {
    enum ImportError: Error, LocalizedError, Equatable {
        case notFound
        case noPermission

        var errorDescription: String? {
            switch self {
            case .notFound: return "Không thấy dữ liệu Stickies ở thư mục mặc định."
            case .noPermission: return "macOS đang chặn StickyLearn đọc dữ liệu của Stickies."
            }
        }
    }

    static var defaultDirectory: URL {
        URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Containers/com.apple.Stickies/Data/Library/Stickies", isDirectory: true)
    }

    static func load(from dir: URL = defaultDirectory) throws -> [ImportedNote] {
        let entries: [URL]
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.contentModificationDateKey], options: [])
        } catch {
            throw classify(error)
        }
        var out: [ImportedNote] = []
        for url in entries {
            guard ["rtfd", "rtf", "txt"].contains(url.pathExtension.lowercased()), let text = readText(url) else { continue }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            out.append(ImportedNote(text: text, date: date))
        }
        return out.sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
    }

    static func classify(_ error: Error) -> ImportError {
        let ns = error as NSError
        let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError
        let posix = [ns, underlying].compactMap { $0 }.filter { $0.domain == NSPOSIXErrorDomain }.map { $0.code }
        if ns.code == NSFileReadNoPermissionError || posix.contains(Int(EPERM)) || posix.contains(Int(EACCES)) {
            return .noPermission
        }
        return .notFound
    }

    static func readText(_ url: URL) -> String? {
        var raw: String?
        switch url.pathExtension.lowercased() {
        case "txt":
            raw = try? String(contentsOf: url, encoding: .utf8)
        case "rtf":
            raw = (try? NSAttributedString(url: url, options: [.documentType: NSAttributedString.DocumentType.rtf],
                                           documentAttributes: nil))?.string
        case "rtfd":
            raw = (try? NSAttributedString(url: url, options: [.documentType: NSAttributedString.DocumentType.rtfd],
                                           documentAttributes: nil))?.string
        default:
            break
        }
        let t = raw?.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        return (t?.isEmpty ?? true) ? nil : t
    }
}
