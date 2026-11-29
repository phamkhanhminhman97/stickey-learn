import Foundation

struct AIConfig: Equatable {
    var baseURL: String
    var model: String
    var apiKey: String?
    var reasoningEffort: String?
    var timeout: TimeInterval = 90

    private var base: String {
        var s = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    var chatURL: URL? { base.isEmpty ? nil : URL(string: base + "/chat/completions") }
    var modelsURL: URL? { base.isEmpty ? nil : URL(string: base + "/models") }
}

enum AIError: Error, LocalizedError, Equatable {
    case notConfigured
    case unreachable(String)
    case http(Int, String)
    case emptyResponse
    case invalidJSON(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Chưa cấu hình địa chỉ proxy AI."
        case .unreachable: return "Không kết nối được proxy OpenCodex. Hãy mở OpenCodex rồi thử lại."
        case .http(let code, let body): return "Proxy trả lỗi \(code): \(body)"
        case .emptyResponse: return "AI không trả nội dung."
        case .invalidJSON: return "AI trả về định dạng chưa đọc được."
        }
    }
}

protocol HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// Gọi thẳng, không đi qua proxy hệ thống: địa chỉ là máy này (127.0.0.1).
struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.connectionProxyDictionary = [:]
        cfg.waitsForConnectivity = false
        cfg.timeoutIntervalForRequest = 120
        session = URLSession(configuration: cfg)
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, resp) = try await session.data(for: request)
        guard let http = resp as? HTTPURLResponse else { throw AIError.emptyResponse }
        return (data, http)
    }
}

enum JSONExtract {
    /// Lấy đối tượng JSON đầu tiên trong câu trả lời, bỏ rào markdown nếu AI lỡ thêm.
    static func object(from text: String) -> Data? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("```") {
            if let nl = s.firstIndex(of: "\n") { s = String(s[s.index(after: nl)...]) }
            if let r = s.range(of: "```", options: .backwards) { s = String(s[..<r.lowerBound]) }
        }
        guard let start = s.firstIndex(of: "{"), let end = s.lastIndex(of: "}"), start < end else { return nil }
        return String(s[start...end]).data(using: .utf8)
    }
}

private struct ChatRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }
    let model: String
    let messages: [Message]
    let max_tokens: Int
    let reasoning_effort: String?
}

private struct ChatResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            struct Part: Decodable {
                let text: String?
            }
            enum Content: Decodable {
                case text(String)
                case parts([Part])

                init(from decoder: Decoder) throws {
                    let c = try decoder.singleValueContainer()
                    if let s = try? c.decode(String.self) {
                        self = .text(s)
                    } else {
                        self = .parts((try? c.decode([Part].self)) ?? [])
                    }
                }
            }
            let content: Content?
        }
        let message: Message?
    }

    let choices: [Choice]?

    var firstText: String? {
        guard let content = choices?.first?.message?.content else { return nil }
        switch content {
        case .text(let s): return s
        case .parts(let ps): return ps.compactMap { $0.text }.joined()
        }
    }
}

private struct ErrorBody: Decodable {
    struct Inner: Decodable { let message: String? }
    let error: Inner?
}

private struct ModelList: Decodable {
    struct Entry: Decodable { let id: String }
    let data: [Entry]?
}

/// Máy khách gọi mô hình qua proxy OpenCodex (giao diện chat completions, giống OpenAI).
struct AIClient {
    var config: AIConfig
    var transport: HTTPTransport = URLSessionTransport()

    private func snippet(_ data: Data) -> String {
        if let e = try? JSONDecoder().decode(ErrorBody.self, from: data), let m = e.error?.message, !m.isEmpty {
            return String(m.prefix(300))
        }
        return String((String(data: data, encoding: .utf8) ?? "").prefix(300))
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        let result: (Data, HTTPURLResponse)
        do {
            result = try await transport.send(request)
        } catch let e as AIError {
            throw e
        } catch {
            throw AIError.unreachable(error.localizedDescription)
        }
        guard (200..<300).contains(result.1.statusCode) else {
            throw AIError.http(result.1.statusCode, snippet(result.0))
        }
        return result.0
    }

    private func authorize(_ req: inout URLRequest) {
        if let k = config.apiKey, !k.isEmpty { req.setValue("Bearer \(k)", forHTTPHeaderField: "Authorization") }
    }

    func complete(system: String, user: String, maxTokens: Int = 1500) async throws -> String {
        guard let url = config.chatURL else { throw AIError.notConfigured }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = config.timeout
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        authorize(&req)
        let effort = config.reasoningEffort?.trimmingCharacters(in: .whitespaces)
        let body = ChatRequest(
            model: config.model,
            messages: [.init(role: "system", content: system), .init(role: "user", content: user)],
            max_tokens: maxTokens,
            reasoning_effort: (effort?.isEmpty ?? true) ? nil : effort
        )
        req.httpBody = try JSONEncoder().encode(body)
        let data = try await perform(req)
        guard let text = (try? JSONDecoder().decode(ChatResponse.self, from: data))?.firstText,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIError.emptyResponse
        }
        return text
    }

    /// Gọi và đọc kết quả JSON; nếu AI trả sai định dạng thì nhắc một lần nữa.
    func jsonObject<T: Decodable>(_ type: T.Type, system: String, user: String, maxTokens: Int = 1500) async throws -> T {
        var last = ""
        for attempt in 0..<2 {
            let prompt = attempt == 0 ? user : user + "\n\nYour previous reply was not valid JSON. Reply again with ONE valid JSON object only."
            let text = try await complete(system: system, user: prompt, maxTokens: maxTokens)
            last = text
            if let data = JSONExtract.object(from: text), let v = try? JSONDecoder().decode(T.self, from: data) {
                return v
            }
        }
        throw AIError.invalidJSON(String(last.prefix(200)))
    }

    func listModels() async throws -> [String] {
        guard let url = config.modelsURL else { throw AIError.notConfigured }
        var req = URLRequest(url: url)
        req.timeoutInterval = 10
        authorize(&req)
        let data = try await perform(req)
        return (try? JSONDecoder().decode(ModelList.self, from: data))?.data?.map { $0.id } ?? []
    }

    func makeCard(front: String, hint: String?, examples: [String], profile: String,
                  slips: [(String, Int)], now: Date = Date()) async throws -> Card {
        var card = try await jsonObject(Card.self,
                                        system: Prompts.system(profile: profile, slips: slips),
                                        user: Prompts.card(front: front, hint: hint, examples: examples),
                                        maxTokens: 1800)
        if card.phrase.isEmpty { card.phrase = front }
        card.model = config.model
        card.generatedAt = now
        guard card.isUsable else { throw AIError.invalidJSON("Thẻ rỗng") }
        return card
    }

    func checkSentence(phrase: String, meaning: String?, task: String?, sentence: String,
                       profile: String, slips: [(String, Int)]) async throws -> SentenceFeedback {
        try await jsonObject(SentenceFeedback.self,
                             system: Prompts.system(profile: profile, slips: slips),
                             user: Prompts.sentence(phrase: phrase, meaning: meaning, task: task, sentence: sentence),
                             maxTokens: 900)
    }

    func translate(vi: String, context: String, profile: String, slips: [(String, Int)]) async throws -> TranslationResult {
        let r = try await jsonObject(TranslationResult.self,
                                     system: Prompts.system(profile: profile, slips: slips),
                                     user: Prompts.translate(vi: vi, context: context),
                                     maxTokens: 900)
        guard !r.options.isEmpty else { throw AIError.invalidJSON("Không có cách nói nào") }
        return r
    }

    func coach(summary: String, profile: String, slips: [(String, Int)]) async throws -> CoachAdvice {
        try await jsonObject(CoachAdvice.self,
                             system: Prompts.system(profile: profile, slips: slips),
                             user: Prompts.coach(summary: summary),
                             maxTokens: 1500)
    }
}
