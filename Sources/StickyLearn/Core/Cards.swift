import Foundation

/// Trường rỗng "{}" của AI bị bỏ qua thay vì làm hỏng cả thẻ.
private struct SkipValue: Decodable {
    init(from decoder: Decoder) throws {}
}

extension KeyedDecodingContainer {
    /// Đọc mảng nhưng bỏ phần tử hỏng: một ví dụ sai định dạng không làm mất cả thẻ.
    func lenientArray<T: Decodable>(_ key: Key, of type: T.Type) -> [T] {
        guard var arr = try? nestedUnkeyedContainer(forKey: key) else { return [] }
        var out: [T] = []
        while !arr.isAtEnd {
            if let v = try? arr.decode(T.self) {
                out.append(v)
            } else {
                _ = try? arr.decode(SkipValue.self)
            }
        }
        return out
    }

    func stringList(_ key: Key) -> [String] {
        if let arr = try? decodeIfPresent([String].self, forKey: key) { return arr }
        if let s = try? decodeIfPresent(String.self, forKey: key) { return [s] }
        return []
    }

    func optionalString(_ key: Key) -> String? {
        guard let s = try? decodeIfPresent(String.self, forKey: key) else { return nil }
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

/// Thẻ học do AI sinh: nghĩa, cách dùng, ví dụ, lỗi hay gặp, cách nghe.
struct Card: Codable, Equatable {
    struct Example: Codable, Equatable {
        var en: String
        var vi: String?

        init(en: String, vi: String? = nil) { self.en = en; self.vi = vi }

        init(from decoder: Decoder) throws {
            if let s = try? decoder.singleValueContainer().decode(String.self) {
                en = s
                vi = nil
                return
            }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            en = try c.decode(String.self, forKey: .en)
            vi = c.optionalString(.vi)
        }
    }

    struct Mistake: Codable, Equatable {
        var wrong: String
        var right: String
        var whyVI: String?

        enum CodingKeys: String, CodingKey { case wrong, right, whyVI = "why_vi" }

        init(wrong: String, right: String, whyVI: String? = nil) { self.wrong = wrong; self.right = right; self.whyVI = whyVI }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            wrong = try c.decode(String.self, forKey: .wrong)
            right = try c.decode(String.self, forKey: .right)
            whyVI = c.optionalString(.whyVI)
        }
    }

    struct Sound: Codable, Equatable {
        var ipa: String?
        var heardAs: String?
        var tipVI: String?
        var code: String?

        enum CodingKeys: String, CodingKey { case ipa, heardAs = "heard_as", tipVI = "tip_vi", code }

        init(ipa: String? = nil, heardAs: String? = nil, tipVI: String? = nil, code: String? = nil) {
            self.ipa = ipa; self.heardAs = heardAs; self.tipVI = tipVI; self.code = code
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            ipa = c.optionalString(.ipa)
            heardAs = c.optionalString(.heardAs)
            tipVI = c.optionalString(.tipVI)
            if let s = c.optionalString(.code) {
                code = s
            } else if let n = try? c.decodeIfPresent(Int.self, forKey: .code) {
                code = String(n)
            }
        }

        var isEmpty: Bool { ipa == nil && heardAs == nil && tipVI == nil }
    }

    struct Quick: Codable, Equatable {
        var promptVI: String
        var answerHint: String?

        enum CodingKeys: String, CodingKey { case promptVI = "prompt_vi", answerHint = "answer_hint" }

        init(promptVI: String, answerHint: String? = nil) { self.promptVI = promptVI; self.answerHint = answerHint }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            promptVI = try c.decode(String.self, forKey: .promptVI)
            answerHint = c.optionalString(.answerHint)
        }
    }

    var phrase: String
    var meaningVI: String
    var kind: String?
    var pattern: String?
    var usage: [String]
    var examples: [Example]
    var mistakes: [Mistake]
    var sound: Sound?
    var quick: Quick?
    var caveat: String?
    var model: String?
    var generatedAt: Date?

    enum CodingKeys: String, CodingKey {
        case phrase, meaningVI = "meaning_vi", kind, pattern, usage, examples, mistakes, sound, quick, caveat, model
        case generatedAt = "generated_at"
    }

    init(phrase: String, meaningVI: String, kind: String? = nil, pattern: String? = nil, usage: [String] = [],
         examples: [Example] = [], mistakes: [Mistake] = [], sound: Sound? = nil, quick: Quick? = nil,
         caveat: String? = nil, model: String? = nil, generatedAt: Date? = nil) {
        self.phrase = phrase; self.meaningVI = meaningVI; self.kind = kind; self.pattern = pattern
        self.usage = usage; self.examples = examples; self.mistakes = mistakes; self.sound = sound
        self.quick = quick; self.caveat = caveat; self.model = model; self.generatedAt = generatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        phrase = c.optionalString(.phrase) ?? ""
        meaningVI = c.optionalString(.meaningVI) ?? ""
        kind = c.optionalString(.kind)
        pattern = c.optionalString(.pattern)
        usage = c.stringList(.usage).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        examples = c.lenientArray(.examples, of: Example.self)
        mistakes = c.lenientArray(.mistakes, of: Mistake.self)
        sound = try? c.decodeIfPresent(Sound.self, forKey: .sound)
        if let s = sound, s.isEmpty { sound = nil }
        quick = try? c.decodeIfPresent(Quick.self, forKey: .quick)
        caveat = c.optionalString(.caveat)
        model = c.optionalString(.model)
        generatedAt = try? c.decodeIfPresent(Date.self, forKey: .generatedAt)
    }

    /// Thẻ có đủ nội dung để hiện (AI đôi khi trả JSON hợp lệ nhưng rỗng).
    var isUsable: Bool { !meaningVI.isEmpty || !usage.isEmpty || !examples.isEmpty }
}

/// Nhận xét của AI cho câu người học tự đặt.
struct SentenceFeedback: Codable, Equatable {
    struct Issue: Codable, Equatable {
        var type: String
        var wrong: String?
        var right: String?
        var whyVI: String?

        enum CodingKeys: String, CodingKey { case type, wrong, right, whyVI = "why_vi" }

        init(type: String, wrong: String? = nil, right: String? = nil, whyVI: String? = nil) {
            self.type = type; self.wrong = wrong; self.right = right; self.whyVI = whyVI
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            type = c.optionalString(.type) ?? "other"
            wrong = c.optionalString(.wrong)
            right = c.optionalString(.right)
            whyVI = c.optionalString(.whyVI)
        }
    }

    var verdict: String
    var corrected: String?
    var natural: String?
    var usedPhraseOK: Bool?
    var issues: [Issue]
    /// Cụm đáng lưu thành thẻ: chỗ người học sai nhiều nhất, kèm giới từ (ví dụ "spend time on").
    var keepPhrase: String?
    var keepVI: String?

    enum CodingKeys: String, CodingKey {
        case verdict, corrected, natural, usedPhraseOK = "used_phrase_ok", issues
        case keepPhrase = "keep_phrase", keepVI = "keep_vi"
    }

    init(verdict: String, corrected: String? = nil, natural: String? = nil, usedPhraseOK: Bool? = nil,
         issues: [Issue] = [], keepPhrase: String? = nil, keepVI: String? = nil) {
        self.verdict = verdict; self.corrected = corrected; self.natural = natural
        self.usedPhraseOK = usedPhraseOK; self.issues = issues
        self.keepPhrase = keepPhrase; self.keepVI = keepVI
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        verdict = (c.optionalString(.verdict) ?? "ok").lowercased()
        corrected = c.optionalString(.corrected)
        natural = c.optionalString(.natural)
        usedPhraseOK = try? c.decodeIfPresent(Bool.self, forKey: .usedPhraseOK)
        issues = c.lenientArray(.issues, of: Issue.self)
        keepPhrase = c.optionalString(.keepPhrase)
        keepVI = c.optionalString(.keepVI)
    }

    /// ĐÚNG hay CHƯA ĐÚNG: chỉ "good", hoặc bản sửa giống hệt câu đã viết và không còn lỗi nào, mới là ĐÚNG.
    func isRight(sentence: String) -> Bool {
        if verdict == "good" { return true }
        guard issues.isEmpty, let c = corrected else { return false }
        return TextTools.normalizeKey(c) == TextTools.normalizeKey(sentence)
    }

    /// Người học tự sửa lại câu: so với bản sửa của AI. Chữ nhỏ (giới từ, mạo từ) lệch thì chỉ là "gần đúng", vì đó chính là chỗ người học hay sai.
    enum Retry: Equatable { case unchanged, wrong, close, correct }

    func retry(typed: String, original: String) -> Retry {
        guard let target = corrected, !target.isEmpty else { return .wrong }
        if TextTools.normalizeKey(typed) == TextTools.normalizeKey(original) { return .unchanged }
        switch AnswerCheck.check(typed: typed, target: target).verdict {
        case .correct: return .correct
        case .close: return .close
        case .wrong: return .wrong
        }
    }

    /// Điểm gợi ý: chấm theo việc có nhớ và dùng đúng cụm, không trừ nặng vì lỗi ngữ pháp nhỏ.
    var suggestedGrade: Grade {
        if usedPhraseOK == false { return .again }
        if verdict == "fix" { return .hard }
        return .good
    }
}

/// Cách nói một ý tiếng Việt bằng tiếng Anh.
struct TranslationResult: Codable, Equatable {
    struct Option: Codable, Equatable {
        var en: String
        var register: String?
        var noteVI: String?

        enum CodingKeys: String, CodingKey { case en, register, noteVI = "note_vi" }

        init(en: String, register: String? = nil, noteVI: String? = nil) {
            self.en = en; self.register = register; self.noteVI = noteVI
        }

        init(from decoder: Decoder) throws {
            if let s = try? decoder.singleValueContainer().decode(String.self) {
                en = s
                return
            }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            en = try c.decode(String.self, forKey: .en)
            register = c.optionalString(.register)
            noteVI = c.optionalString(.noteVI)
        }
    }

    var options: [Option]
    var keyPhrase: String?
    var tipVI: String?

    enum CodingKeys: String, CodingKey { case options, keyPhrase = "key_phrase", tipVI = "tip_vi" }

    init(options: [Option], keyPhrase: String? = nil, tipVI: String? = nil) {
        self.options = options; self.keyPhrase = keyPhrase; self.tipVI = tipVI
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        options = c.lenientArray(.options, of: Option.self)
        keyPhrase = c.optionalString(.keyPhrase)
        tipVI = c.optionalString(.tipVI)
    }
}

/// Lời khuyên hằng tuần từ AI dựa trên số liệu học thật.
struct CoachAdvice: Codable, Equatable {
    struct Focus: Codable, Equatable {
        var titleVI: String
        var whyVI: String?
        var actionVI: String?

        enum CodingKeys: String, CodingKey { case titleVI = "title_vi", whyVI = "why_vi", actionVI = "action_vi" }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            titleVI = try c.decode(String.self, forKey: .titleVI)
            whyVI = c.optionalString(.whyVI)
            actionVI = c.optionalString(.actionVI)
        }
    }

    struct Line: Codable, Equatable {
        var speaker: String
        var text: String

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            speaker = c.optionalString(.speaker) ?? "A"
            text = try c.decode(String.self, forKey: .text)
        }
    }

    var summaryVI: String
    var focus: [Focus]
    var dialogue: [Line]

    enum CodingKeys: String, CodingKey { case summaryVI = "summary_vi", focus, dialogue }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        summaryVI = c.optionalString(.summaryVI) ?? ""
        focus = c.lenientArray(.focus, of: Focus.self)
        dialogue = c.lenientArray(.dialogue, of: Line.self)
    }
}
