import AppKit
import AVFoundation

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

enum Theme {
    static let ink = NSColor(srgbRed: 0.12, green: 0.11, blue: 0.08, alpha: 1)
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

/// Đọc to bằng giọng hệ thống: luyện tai bằng cách nghe lại cụm và câu ví dụ.
@MainActor
final class Speaker {
    static let shared = Speaker()
    private let synth = AVSpeechSynthesizer()

    func speak(_ text: String) {
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-GB") ?? AVSpeechSynthesisVoice(language: "en-US")
        u.rate = 0.44
        synth.speak(u)
    }
}
