import AppKit

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// Vở ô li: chữ người học viết mực tím trên mọi màu giấy, bút đỏ chỉ để chấm bên lề và sửa chỗ sai.
enum Theme {
    /// Mực tím: chữ người học gõ.
    static let ink = NSColor(srgbRed: 0.294, green: 0.165, blue: 0.549, alpha: 1)
    /// Mực nhạt: nghĩa, mẹo, chữ phụ.
    static let inkSoft = NSColor(srgbRed: 0.361, green: 0.294, blue: 0.533, alpha: 1)
    /// Bút đỏ: dấu chấm, "đến hạn", chỗ sai. Không dùng để trang trí.
    static let red = NSColor(srgbRed: 0.816, green: 0.192, blue: 0.176, alpha: 1)
    /// Giấy trắng ngà của thẻ nhắc và các cửa sổ danh sách.
    static let paper = NSColor(srgbRed: 0.984, green: 0.980, blue: 0.961, alpha: 1)
    /// Chữ giao diện phụ (giờ, số lần).
    static let meta = NSColor(srgbRed: 0.416, green: 0.384, blue: 0.514, alpha: 1)
    /// Đường kẻ dòng xanh nhạt của vở.
    static let rule = NSColor(srgbRed: 0.431, green: 0.549, blue: 0.784, alpha: 0.24)

    /// Chữ cụm: serif hệ thống (New York), có đủ dấu tiếng Việt.
    static func serifItalic(_ size: CGFloat) -> NSFont {
        let f = serif(size)
        guard let d = f.fontDescriptor.withSymbolicTraits(.italic) as NSFontDescriptor? else { return f }
        return NSFont(descriptor: d, size: size) ?? f
    }

    static func serif(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        guard let d = base.fontDescriptor.withDesign(.serif) else { return base }
        return NSFont(descriptor: d, size: size) ?? base
    }
}

extension NoteColor {
    var background: NSColor {
        switch self {
        case .yellow: return NSColor(srgbRed: 1.000, green: 0.953, blue: 0.545, alpha: 1)
        case .blue: return NSColor(srgbRed: 0.718, green: 0.882, blue: 1.000, alpha: 1)
        case .green: return NSColor(srgbRed: 0.784, green: 0.961, blue: 0.659, alpha: 1)
        case .pink: return NSColor(srgbRed: 1.000, green: 0.784, blue: 0.867, alpha: 1)
        case .purple: return NSColor(srgbRed: 0.882, green: 0.800, blue: 1.000, alpha: 1)
        case .gray: return NSColor(srgbRed: 0.878, green: 0.878, blue: 0.878, alpha: 1)
        }
    }
}

/// Khoá API tuỳ chọn cho proxy: proxy OpenCodex trên máy này hiện không đòi khoá.
/// Lưu trong file chỉ chủ tài khoản đọc được, không dùng Keychain để tránh hộp thoại hỏi quyền sau mỗi lần build.
enum KeyFile {
    static func url(_ dir: URL) -> URL { dir.appendingPathComponent("ai-key") }

    static func read(_ dir: URL) -> String? {
        guard let s = try? String(contentsOf: url(dir), encoding: .utf8) else { return nil }
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    static func write(_ dir: URL, _ key: String) {
        let t = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let u = url(dir)
        if t.isEmpty {
            try? FileManager.default.removeItem(at: u)
            return
        }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? t.write(to: u, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: u.path)
    }
}
