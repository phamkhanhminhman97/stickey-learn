import Testing
import Foundation
@testable import StickyLearn

final class MockTransport: HTTPTransport {
    var queue: [(Int, String)]
    var failure: Error?
    private(set) var requests: [URLRequest] = []

    init(_ responses: [(Int, String)] = []) { queue = responses }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        if let f = failure { throw f }
        let (code, body) = queue.isEmpty ? (200, "{}") : queue.removeFirst()
        let http = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), http)
    }
}

/// Phản hồi chat completions chuẩn với nội dung cho trước.
func chatBody(_ content: String) -> String {
    let obj: [String: Any] = ["choices": [["message": ["role": "assistant", "content": content]]]]
    return String(data: try! JSONSerialization.data(withJSONObject: obj), encoding: .utf8)!
}

let cardJSON = #"{"phrase":"in a while","meaning_vi":"lâu rồi","kind":"cụm trạng từ","usage":["Hay đi với haven't + V3."],"examples":[{"en":"I haven't had coffee with my wife in a while.","vi":"Lâu rồi tôi chưa uống cà phê với vợ."}],"mistakes":[],"sound":null,"quick":{"prompt_vi":"Đặt một câu về việc bạn lâu rồi chưa làm."},"caveat":null}"#

func makeClient(_ t: MockTransport, key: String? = nil, effort: String? = "low") -> AIClient {
    AIClient(config: AIConfig(baseURL: "http://127.0.0.1:10100/v1/", model: "anthropic/claude-sonnet-5-5",
                              apiKey: key, reasoningEffort: effort), transport: t)
}

@Suite("AIClient")
struct AIClientTests {
    @Test func buildsAnOpenAIStyleRequestForTheLocalProxy() async throws {
        let t = MockTransport([(200, chatBody("pong"))])
        let text = try await makeClient(t).complete(system: "sys", user: "hello", maxTokens: 123)
        #expect(text == "pong")
        let req = t.requests[0]
        #expect(req.url?.absoluteString == "http://127.0.0.1:10100/v1/chat/completions")
        #expect(req.httpMethod == "POST")
        #expect(req.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(req.value(forHTTPHeaderField: "Authorization") == nil)
        let body = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String: Any]
        #expect(body["model"] as? String == "anthropic/claude-sonnet-5-5")
        #expect(body["max_tokens"] as? Int == 123)
        #expect(body["reasoning_effort"] as? String == "low")
        let msgs = body["messages"] as! [[String: String]]
        #expect(msgs.map { $0["role"] } == ["system", "user"])
        #expect(msgs.map { $0["content"] } == ["sys", "hello"])
    }

    @Test func sendsABearerKeyOnlyWhenOneIsConfigured() async throws {
        let t = MockTransport([(200, chatBody("a")), (200, chatBody("b"))])
        _ = try await makeClient(t, key: "secret").complete(system: "s", user: "u")
        #expect(t.requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer secret")
        _ = try await makeClient(t, key: "").complete(system: "s", user: "u")
        #expect(t.requests[1].value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func blankReasoningEffortIsOmitted() async throws {
        let t = MockTransport([(200, chatBody("a"))])
        _ = try await makeClient(t, effort: "  ").complete(system: "s", user: "u")
        let body = try JSONSerialization.jsonObject(with: t.requests[0].httpBody!) as! [String: Any]
        #expect(body["reasoning_effort"] == nil)
    }

    @Test func readsContentGivenAsAListOfParts() async throws {
        let raw = #"{"choices":[{"message":{"content":[{"type":"text","text":"hel"},{"type":"text","text":"lo"}]}}]}"#
        let t = MockTransport([(200, raw)])
        #expect(try await makeClient(t).complete(system: "s", user: "u") == "hello")
    }

    @Test func buildsACardFromFencedJSONAndStampsTheModel() async throws {
        let fenced = "Đây là thẻ:\n```json\n" + cardJSON + "\n```"
        let t = MockTransport([(200, chatBody(fenced))])
        let now = date(2026, 11, 29, 21)
        let card = try await makeClient(t).makeCard(front: "In a while", hint: "lâu rồi", examples: [],
                                                    profile: "p", slips: [("article", 3)], now: now)
        #expect(card.phrase == "in a while")
        #expect(card.meaningVI == "lâu rồi")
        #expect(card.examples.count == 1)
        #expect(card.quick?.promptVI.hasPrefix("Đặt") == true)
        #expect(card.model == "anthropic/claude-sonnet-5-5")
        #expect(card.generatedAt == now)
        let body = try JSONSerialization.jsonObject(with: t.requests[0].httpBody!) as! [String: Any]
        let msgs = body["messages"] as! [[String: String]]
        #expect(msgs[0]["content"]!.contains("article x3"))
        #expect(msgs[1]["content"]!.contains("In a while"))
        #expect(msgs[1]["content"]!.contains("lâu rồi"))
    }

    @Test func retriesOnceWhenTheFirstReplyIsNotJSON() async throws {
        let t = MockTransport([(200, chatBody("Xin lỗi, đây là giải thích...")), (200, chatBody(cardJSON))])
        let card = try await makeClient(t).makeCard(front: "x", hint: nil, examples: [], profile: "p", slips: [])
        #expect(card.meaningVI == "lâu rồi")
        #expect(t.requests.count == 2)
        let second = try JSONSerialization.jsonObject(with: t.requests[1].httpBody!) as! [String: Any]
        let user = (second["messages"] as! [[String: String]])[1]["content"]!
        #expect(user.contains("not valid JSON"))
    }

    @Test func givesUpAfterTwoUnreadableReplies() async {
        let t = MockTransport([(200, chatBody("no")), (200, chatBody("still no"))])
        do {
            _ = try await makeClient(t).makeCard(front: "x", hint: nil, examples: [], profile: "p", slips: [])
            Issue.record("expected an error")
        } catch let e as AIError {
            guard case .invalidJSON = e else { Issue.record("wrong error \(e)"); return }
        } catch {
            Issue.record("wrong error \(error)")
        }
    }

    @Test func emptyCardIsRejected() async {
        let t = MockTransport([(200, chatBody(#"{"phrase":"x","meaning_vi":"","usage":[],"examples":[]}"#)),
                               (200, chatBody(#"{"phrase":"x","meaning_vi":"","usage":[],"examples":[]}"#))])
        do {
            _ = try await makeClient(t).makeCard(front: "x", hint: nil, examples: [], profile: "p", slips: [])
            Issue.record("expected an error")
        } catch {
            #expect(error is AIError)
        }
    }

    @Test func httpErrorsCarryTheProxyMessage() async {
        let t = MockTransport([(401, #"{"error":{"message":"invalid api key"}}"#)])
        do {
            _ = try await makeClient(t).complete(system: "s", user: "u")
            Issue.record("expected an error")
        } catch let e as AIError {
            #expect(e == .http(401, "invalid api key"))
        } catch {
            Issue.record("wrong error \(error)")
        }
    }

    @Test func connectionFailureBecomesAFriendlyUnreachableError() async {
        let t = MockTransport()
        t.failure = URLError(.cannotConnectToHost)
        do {
            _ = try await makeClient(t).complete(system: "s", user: "u")
            Issue.record("expected an error")
        } catch let e as AIError {
            guard case .unreachable = e else { Issue.record("wrong error \(e)"); return }
            #expect(e.errorDescription?.contains("OpenCodex") == true)
        } catch {
            Issue.record("wrong error \(error)")
        }
    }

    @Test func missingBaseURLIsNotConfigured() async {
        let client = AIClient(config: AIConfig(baseURL: "  ", model: "m", apiKey: nil, reasoningEffort: nil), transport: MockTransport())
        do {
            _ = try await client.complete(system: "s", user: "u")
            Issue.record("expected an error")
        } catch {
            #expect(error as? AIError == .notConfigured)
        }
    }

    @Test func listsModelIds() async throws {
        let t = MockTransport([(200, #"{"object":"list","data":[{"id":"a"},{"id":"anthropic/claude-sonnet-5-5"}]}"#)])
        let ids = try await makeClient(t).listModels()
        #expect(ids == ["a", "anthropic/claude-sonnet-5-5"])
        #expect(t.requests[0].url?.absoluteString == "http://127.0.0.1:10100/v1/models")
        #expect(t.requests[0].httpMethod == nil || t.requests[0].httpMethod == "GET")
    }

    @Test func checksASentenceAndSuggestsAGrade() async throws {
        let reply = #"{"verdict":"ok","corrected":"My wife prepares breakfast.","natural":null,"used_phrase_ok":true,"issues":[{"type":"third_person_s","wrong":"prepare","right":"prepares","why_vi":"Chủ ngữ số ít thêm -s."}],"praise_vi":"Đúng ý."}"#
        let t = MockTransport([(200, chatBody(reply))])
        let fb = try await makeClient(t).checkSentence(phrase: "prepare breakfast", meaning: "làm bữa sáng", task: nil,
                                                       sentence: "My wife prepare breakfast.", profile: "p", slips: [])
        #expect(fb.verdict == "ok")
        #expect(fb.issues.first?.type == "third_person_s")
        #expect(fb.suggestedGrade == .good)
    }

    @Test func translatesAVietnameseIdea() async throws {
        let reply = #"{"options":[{"en":"My throat feels better.","register":"neutral","note_vi":"Cách nói thông thường."},{"en":"My throat doesn't hurt as much."}],"key_phrase":"feels better","tip_vi":null}"#
        let t = MockTransport([(200, chatBody(reply))])
        let r = try await makeClient(t).translate(vi: "họng đỡ đau", context: "", profile: "p", slips: [])
        #expect(r.options.count == 2)
        #expect(r.options[0].register == "neutral")
        #expect(r.keyPhrase == "feels better")
    }
}
