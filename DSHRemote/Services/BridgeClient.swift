import Foundation

enum BridgeError: LocalizedError {
    case invalidURL
    case http(status: Int, message: String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "服务器地址无效"
        case .http(let status, let message):
            if status == 401 {
                return "认证失败：令牌或配对码不正确"
            }
            return "请求失败（HTTP \(status)）：\(message)"
        case .decoding(let message):
            return "服务器返回的数据格式无法解析：\(message)"
        }
    }
}

struct BridgeClient: Sendable {
    let baseURL: URL
    let token: String

    static func normalizeBaseURL(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        let lower = s.lowercased()
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") {
            s.removeLast()
        }
        if s.lowercased().hasSuffix("/api/v1") {
            s = String(s.dropLast(7))
        }
        return URL(string: s)
    }

    private static func seg(_ value: String) -> String {
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private func makeURL(_ path: String, query: [URLQueryItem]) -> URL? {
        guard var comps = URLComponents(string: baseURL.absoluteString + "/api/v1" + path) else { return nil }
        if !query.isEmpty {
            comps.queryItems = query
        }
        return comps.url
    }

    private func perform(_ method: String, _ path: String, query: [URLQueryItem] = [], body: [String: Any]? = nil) async throws -> Data {
        guard let url = makeURL(path, query: query) else { throw BridgeError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw BridgeError.http(status: 0, message: "服务器没有响应")
        }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw BridgeError.http(status: http.statusCode, message: String(text.prefix(300)))
        }
        return data
    }

    private func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await perform("GET", path, query: query)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw BridgeError.decoding(error.localizedDescription)
        }
    }

    private func post<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        let data = try await perform("POST", path, body: body)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw BridgeError.decoding(error.localizedDescription)
        }
    }

    static func checkHealth(baseURL: URL) async throws -> HealthResponse {
        let client = BridgeClient(baseURL: baseURL, token: "")
        return try await client.get("/healthz")
    }

    static func exchangePairing(baseURL: URL, code: String, deviceName: String) async throws -> PairingResponse {
        let client = BridgeClient(baseURL: baseURL, token: "")
        return try await client.post("/pairings/exchange", body: ["code": code, "deviceName": deviceName])
    }

    func currentDevice() async throws -> Device {
        try await get("/devices/self")
    }

    func listSessions() async throws -> [SessionItem] {
        struct Wrapper: Decodable { let items: [SessionItem] }
        let wrapper: Wrapper = try await get("/chat/sessions")
        return wrapper.items
    }

    func listWorkspaces() async throws -> [ChatWorkspace] {
        struct Wrapper: Decodable { let items: [ChatWorkspace] }
        let wrapper: Wrapper = try await get("/chat/workspaces")
        return wrapper.items
    }

    func createSession(workspaceId: String) async throws -> CreatedSession {
        struct Wrapper: Decodable { let session: CreatedSession }
        let wrapper: Wrapper = try await post(
            "/chat/sessions",
            body: [
                "workspaceId": workspaceId,
                "reuseBlank": true,
                "clientRequestId": UUID().uuidString
            ]
        )
        return wrapper.session
    }

    func history(sessionId: String, maxMessages: Int = 60) async throws -> [ChatMessage] {
        let data = try await perform(
            "GET",
            "/chat/sessions/\(Self.seg(sessionId))/messages",
            query: [URLQueryItem(name: "maxMessages", value: String(maxMessages))]
        )
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let events = root["events"] as? [[String: Any]] else {
            return []
        }
        return events.enumerated().compactMap { index, item in
            Self.parseEvent(item, index: index)
        }
    }

    private static func parseEvent(_ item: [String: Any], index: Int) -> ChatMessage? {
        let event = (item["event"] as? [String: Any]) ?? item
        guard let type = event["type"] as? String,
              type == "user/message" || type == "assistant/message" else {
            return nil
        }
        var parts: [[String: Any]] = []
        if let data = event["data"] as? [String: Any] {
            if let content = data["content"] as? [[String: Any]] {
                // user/message: data.content
                parts = content
            } else if let message = data["message"] as? [String: Any],
                      let content = message["content"] as? [[String: Any]] {
                // assistant/message: data.message.content（reasoning 之外只取 text part）
                parts = content
            }
        } else if let content = event["content"] as? [[String: Any]] {
            parts = content
        }
        let text = parts.compactMap { part -> String? in
            guard (part["type"] as? String) == "text", let value = part["text"] as? String else { return nil }
            return value
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.hasPrefix("Time sampled while preparing") else { return nil }
        let id = (event["seq"] as? Int).map { "seq-\($0)" } ?? "idx-\(index)"
        return ChatMessage(id: id, role: type == "user/message" ? .user : .assistant, text: text)
    }

    func pendingApprovals(sessionId: String) async throws -> [PendingApproval] {
        struct Wrapper: Decodable { let items: [PendingApproval] }
        let wrapper: Wrapper = try await get("/chat/sessions/\(Self.seg(sessionId))/approvals")
        return wrapper.items
    }

    func decide(sessionId: String, approvalId: String, outcome: String) async throws {
        _ = try await perform(
            "POST",
            "/chat/sessions/\(Self.seg(sessionId))/approvals/\(Self.seg(approvalId))/decision",
            body: ["outcome": outcome]
        )
    }

    func pendingQuestions(sessionId: String) async throws -> [PendingQuestionSet] {
        struct Wrapper: Decodable { let items: [PendingQuestionSet] }
        let wrapper: Wrapper = try await get("/chat/sessions/\(Self.seg(sessionId))/questions")
        return wrapper.items
    }

    func answerQuestion(sessionId: String, callId: String, answers: [[String: Any]]) async throws {
        _ = try await perform(
            "POST",
            "/chat/sessions/\(Self.seg(sessionId))/questions/\(Self.seg(callId))/answer",
            body: ["answers": answers]
        )
    }

    func sendMessage(sessionId: String, text: String) async throws {
        _ = try await perform(
            "POST",
            "/chat/sessions/\(Self.seg(sessionId))/messages",
            body: [
                "text": text,
                "mode": "queue",
                "clientTimeZone": TimeZone.current.identifier
            ]
        )
    }
}
