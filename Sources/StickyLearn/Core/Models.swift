import Foundation

extension KeyedDecodingContainer {
    /// Giá trị đã lưu, hoặc mặc định nếu dữ liệu cũ chưa có khoá: thêm trường mới không làm hỏng ghi chú đang có.
    func value<T: Decodable>(_ key: Key, default fallback: @autoclosure () -> T) -> T {
        if let v = try? decodeIfPresent(T.self, forKey: key) { return v }
        return fallback()
    }
}

// MARK: - Ghi chú

enum NoteColor: String, Codable, CaseIterable {
    case yellow, blue, green, pink, purple, gray

    var displayName: String {
        switch self {
        case .yellow: return "Vàng"
        case .blue: return "Xanh dương"
        case .green: return "Xanh lá"
        case .pink: return "Hồng"
        case .purple: return "Tím"
        case .gray: return "Xám"
        }
    }
}

struct Rect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
}

struct Note: Codable, Identifiable, Equatable {
    var id: UUID
    var text: String
    var color: NoteColor
    var frame: Rect?
    var isOpen: Bool
    var isPinned: Bool
    var studyEnabled: Bool
    var fontSize: Double
    var createdAt: Date
    var updatedAt: Date

    init(id: UUID = UUID(), text: String = "", color: NoteColor = .yellow, frame: Rect? = nil,
         isOpen: Bool = true, isPinned: Bool = false, studyEnabled: Bool = false,
         fontSize: Double = 14, now: Date = Date()) {
        self.id = id
        self.text = text
        self.color = color
        self.frame = frame
        self.isOpen = isOpen
        self.isPinned = isPinned
        self.studyEnabled = studyEnabled
        self.fontSize = fontSize
        self.createdAt = now
        self.updatedAt = now
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, default: UUID())
        text = c.value(.text, default: "")
        color = c.value(.color, default: NoteColor.yellow)
        frame = try? c.decodeIfPresent(Rect.self, forKey: .frame)
        isOpen = c.value(.isOpen, default: true)
        isPinned = c.value(.isPinned, default: false)
        studyEnabled = c.value(.studyEnabled, default: false)
        fontSize = c.value(.fontSize, default: 14.0)
        createdAt = c.value(.createdAt, default: Date())
        updatedAt = c.value(.updatedAt, default: Date())
    }

    /// Dòng đầu có chữ, dùng làm tên trong menu.
    var title: String {
        let line = text.split(whereSeparator: { $0.isNewline })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? "Ghi chú trống"
        return line.count > 48 ? String(line.prefix(48)) + "…" : line
    }
}

// MARK: - Lặp lại ngắt quãng

enum Grade: Int, Codable, CaseIterable {
    case again = 0, hard, good, easy

    var label: String {
        switch self {
        case .again: return "Quên"
        case .hard: return "Khó"
        case .good: return "Nhớ"
        case .easy: return "Dễ"
        }
    }
}

struct SRSState: Codable, Equatable {
    enum Phase: String, Codable { case new, learning, review, relearning }

    var phase: Phase
    var rung: Int
    var due: Date
    var reps: Int
    var lapses: Int
    var lastReviewed: Date?
    var lastGrade: Grade?

    init(now: Date) {
        phase = .new
        rung = 0
        due = now
        reps = 0
        lapses = 0
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        phase = c.value(.phase, default: Phase.new)
        rung = c.value(.rung, default: 0)
        due = c.value(.due, default: Date())
        reps = c.value(.reps, default: 0)
        lapses = c.value(.lapses, default: 0)
        lastReviewed = try? c.decodeIfPresent(Date.self, forKey: .lastReviewed)
        lastGrade = try? c.decodeIfPresent(Grade.self, forKey: .lastGrade)
    }
}

struct ReviewLog: Codable, Equatable {
    var date: Date
    var grade: Grade
    var kind: String
}

struct StudyItem: Codable, Identifiable, Equatable {
    var id: UUID
    var key: String
    var front: String
    var hint: String?
    var examples: [String]
    var sourceNoteIDs: [UUID]
    var active: Bool
    var suspended: Bool
    var card: Card?
    var cardError: String?
    var cardErrorAt: Date?
    var srs: SRSState
    var createdAt: Date
    var log: [ReviewLog]
    /// Giờ người học tự hẹn cho cụm này: tới giờ là nhắc (không chờ khoảng cách, số lần mỗi ngày hay giờ nhắc);
    /// trước giờ đó cụm không được nhắc tự động. Xoá khi thẻ đã hiện.
    var remindAt: Date?

    init(front: String, hint: String?, examples: [String], noteID: UUID, now: Date) {
        id = UUID()
        key = TextTools.normalizeKey(front)
        self.front = front
        self.hint = hint
        self.examples = examples
        sourceNoteIDs = [noteID]
        active = true
        suspended = false
        card = nil
        createdAt = now
        srs = SRSState(now: now)
        log = []
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, default: UUID())
        front = c.value(.front, default: "")
        key = c.value(.key, default: TextTools.normalizeKey(front))
        hint = try? c.decodeIfPresent(String.self, forKey: .hint)
        examples = c.value(.examples, default: [String]())
        sourceNoteIDs = c.value(.sourceNoteIDs, default: [UUID]())
        active = c.value(.active, default: true)
        suspended = c.value(.suspended, default: false)
        card = try? c.decodeIfPresent(Card.self, forKey: .card)
        cardError = try? c.decodeIfPresent(String.self, forKey: .cardError)
        cardErrorAt = try? c.decodeIfPresent(Date.self, forKey: .cardErrorAt)
        let created = c.value(.createdAt, default: Date())
        createdAt = created
        srs = c.value(.srs, default: SRSState(now: created))
        log = c.value(.log, default: [ReviewLog]())
        remindAt = try? c.decodeIfPresent(Date.self, forKey: .remindAt)
    }

    /// Nghĩa để hiện: ghi chú của người học, hoặc nghĩa AI nếu người học chưa ghi.
    var displayMeaning: String? {
        if let h = hint, !h.isEmpty { return h }
        if let m = card?.meaningVI, !m.isEmpty { return m }
        return nil
    }
}

// MARK: - Thống kê và trạng thái chạy

struct DayStat: Codable, Equatable {
    var counts: [String: Int] = [:]
    mutating func add(_ key: String, _ n: Int = 1) { counts[key, default: 0] += n }
    func get(_ key: String) -> Int { counts[key] ?? 0 }
}

struct RuntimeState: Codable, Equatable {
    var lastPromptAt: Date?
    var pausedUntil: Date?
    var days: [String: DayStat]
    var itemCooldown: [String: Date]

    init() {
        days = [:]
        itemCooldown = [:]
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lastPromptAt = try? c.decodeIfPresent(Date.self, forKey: .lastPromptAt)
        pausedUntil = try? c.decodeIfPresent(Date.self, forKey: .pausedUntil)
        days = c.value(.days, default: [String: DayStat]())
        itemCooldown = c.value(.itemCooldown, default: [String: Date]())
    }
}

enum DayKey {
    static func key(for date: Date, timeZone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

// MARK: - Cài đặt

struct ReminderSettings: Codable, Equatable {
    var enabled = true
    var intervalMinutes = 45
    var activeStartMinute = 6 * 60
    var activeEndMinute = 22 * 60 + 45
    var maxPromptsPerDay = 8
    var maxNewPerDay = 3
    /// Số cụm đang học cùng lúc (đã bắt đầu, chưa thuộc); cụm mới chỉ vào khi còn chỗ.
    var maxActive = 8
    var maxIdleMinutes = 5
    var warmupSeconds = 120
    var autoDismissSeconds = 240

    init() {}

    /// Số lần nhắc tối đa mỗi ngày mà giờ nhắc và khoảng cách cho phép (lần đầu đúng giờ bắt đầu, các lần sau cách nhau đủ khoảng).
    var capacityPerDay: Int {
        let span = activeEndMinute >= activeStartMinute ? activeEndMinute - activeStartMinute : 1440 - activeStartMinute + activeEndMinute
        guard span > 0 else { return 0 }
        return (span - 1) / max(1, intervalMinutes) + 1
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ReminderSettings()
        enabled = c.value(.enabled, default: d.enabled)
        intervalMinutes = c.value(.intervalMinutes, default: d.intervalMinutes)
        activeStartMinute = c.value(.activeStartMinute, default: d.activeStartMinute)
        activeEndMinute = c.value(.activeEndMinute, default: d.activeEndMinute)
        maxPromptsPerDay = c.value(.maxPromptsPerDay, default: d.maxPromptsPerDay)
        maxNewPerDay = c.value(.maxNewPerDay, default: d.maxNewPerDay)
        maxActive = c.value(.maxActive, default: d.maxActive)
        maxIdleMinutes = c.value(.maxIdleMinutes, default: d.maxIdleMinutes)
        warmupSeconds = c.value(.warmupSeconds, default: d.warmupSeconds)
        autoDismissSeconds = c.value(.autoDismissSeconds, default: d.autoDismissSeconds)
    }
}

struct Settings: Codable, Equatable {
    static let defaultProfile = """
    - Người học: người Việt, lập trình viên backend, có vợ và hai con nhỏ, đi làm bằng xe máy; đang học thạc sĩ khoa học máy tính, muốn học tiến sĩ ở nước ngoài.
    - ĐỌC tiếng Anh tốt; NGHE và NÓI yếu. Ngữ pháp CHỦ ĐỘNG chỉ ở mức A2: chắc hiện tại đơn, quá khứ đơn, tiếp diễn, hiện tại hoàn thành, tương lai đơn. Đừng gọi là "ngữ pháp B2".
    - Đích: IELTS 5,5 (nhắm 6,0–6,5) và nói được trong phỏng vấn công việc, phỏng vấn học tiến sĩ.
    - Lỗi lặp khi viết/nói: thiếu -s ngôi ba và số nhiều; mạo từ (dư a trước từ không đếm được hoặc số nhiều, rụng an); thiếu hoặc nhầm giới từ (for + V thay vì to + V, spend time on, on weekends); thiếu be; dư be hoặc to trước động từ gốc (I'm try to learning, want to buys); dùng have thay cho There is/are; sai thứ tự sở hữu (my near house → near my house, old his motorbike → his old motorbike); V-ing sau giới từ; nối hai câu chỉ bằng dấu phẩy; dịch sát tiếng Việt.
    - Học theo CỤM ĐÓNG GÓI dính giới từ (depend on, focus on, spend time on, before going to bed) và KHUNG THAY RUỘT (allows [người] to [V], have enough [N]). Không dạy luật chia thì kiểu trắc nghiệm.
    - Giải thích cực ngắn, kiểu "hai công tắc" (to + hành động, for + danh từ) hoặc ví dụ lập trình (spend(time, on=phone)). Mỗi lần chỉ nêu 1–2 nút lỗi quan trọng nhất, không giảng dồn nhiều luật.
    - Khi chấm câu: chốt ĐÚNG hay CHƯA ĐÚNG trước; chỉ chỗ sai để người học tự sửa, câu đúng đưa sau; không khen suông.
    - Ghét học thuộc và giải thích dài: ngắn, cụ thể, dùng được ngay.
    - Chủ đề đời thường để đặt ví dụ: công việc lập trình, con nhỏ và trường học, vợ và gia đình, cà phê, siêu thị, cuối tuần, đi làm bằng xe máy, Đà Nẵng, thạc sĩ và nghiên cứu, học tiến sĩ.
    """

    /// Hồ sơ mặc định của các bản trước: ai còn dùng nguyên bản cũ (chưa tự sửa) thì được chuyển sang hồ sơ mới.
    static let legacyProfiles: [String] = [
        """
        - Người học: người Việt, lập trình viên backend (5 năm), có hai con nhỏ, đang học thạc sĩ khoa học máy tính.
        - Đọc tiếng Anh khá (khoảng B2); nghe yếu; nói và viết ở mức A2–B1.
        - Lỗi hay gặp khi viết/nói: -s ngôi thứ ba và số nhiều, mạo từ a/an/the, giới từ in/on/at/to/for, thiếu "be", V-ing sau giới từ, quá khứ -ed. Khi nghe hay rụng chữ nhỏ ('s, 're, an, -s, n't).
        - Mục tiêu: nghe nói giao tiếp hằng ngày trước, sau đó VSTEP B2 / IELTS.
        - Không thích học thuộc và giải thích dài: ưu tiên ngắn, cụ thể, dùng được ngay.
        - Chủ đề đời thường để đặt ví dụ: công việc lập trình, con nhỏ và trường học, vợ và gia đình, cà phê, siêu thị, cuối tuần, đi làm bằng xe máy, học toán.
        """,
    ]

    var baseURL = "http://127.0.0.1:10100/v1"
    var model = "anthropic/claude-sonnet-5-5"
    var reasoningEffort = "low"
    var aiEnabled = true
    var reminders = ReminderSettings()
    var profile = Settings.defaultProfile
    /// "system" = theo múi giờ của máy; mặc định giờ Việt Nam vì lịch học tính theo giờ Việt Nam.
    var timeZoneID = "Asia/Ho_Chi_Minh"
    var launchAtLogin = false
    var showInDock = true
    var defaultFontSize = 14.0
    /// Không nhắc thẻ trùng lỗi đang chờ kiểm trong Sổ lỗi của NHAT-KY.md.
    var hideErrorCards = true
    /// Thư mục english chứa NHAT-KY.md; nil = thư mục mặc định nếu có, "" = không dùng.
    var studyFolder: String?

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        baseURL = c.value(.baseURL, default: d.baseURL)
        model = c.value(.model, default: d.model)
        reasoningEffort = c.value(.reasoningEffort, default: d.reasoningEffort)
        aiEnabled = c.value(.aiEnabled, default: d.aiEnabled)
        reminders = c.value(.reminders, default: d.reminders)
        let savedProfile = c.value(.profile, default: d.profile)
        profile = Settings.legacyProfiles.contains(savedProfile) ? d.profile : savedProfile
        timeZoneID = c.value(.timeZoneID, default: d.timeZoneID)
        launchAtLogin = c.value(.launchAtLogin, default: d.launchAtLogin)
        showInDock = c.value(.showInDock, default: d.showInDock)
        defaultFontSize = c.value(.defaultFontSize, default: d.defaultFontSize)
        hideErrorCards = c.value(.hideErrorCards, default: d.hideErrorCards)
        studyFolder = try? c.decodeIfPresent(String.self, forKey: .studyFolder)
    }

    var timeZone: TimeZone {
        if timeZoneID == "system" { return TimeZone.current }
        return TimeZone(identifier: timeZoneID) ?? TimeZone.current
    }

    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }
}

// MARK: - Toàn bộ dữ liệu

struct AppData: Codable, Equatable {
    static let currentVersion = 1

    var schemaVersion: Int
    var notes: [Note]
    var items: [StudyItem]
    var settings: Settings
    var runtime: RuntimeState
    /// Loại lỗi gặp khi đặt câu (third_person_s, article…) và số lần: để AI biết người học hay sai gì.
    var errorStats: [String: Int]

    init() {
        schemaVersion = AppData.currentVersion
        notes = []
        items = []
        settings = Settings()
        runtime = RuntimeState()
        errorStats = [:]
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = c.value(.schemaVersion, default: AppData.currentVersion)
        notes = c.lenientArray(.notes, of: Note.self)
        items = c.lenientArray(.items, of: StudyItem.self)
        settings = c.value(.settings, default: Settings())
        runtime = c.value(.runtime, default: RuntimeState())
        errorStats = c.value(.errorStats, default: [String: Int]())
    }
}
