import Combine
import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published var isConnected = false
    @Published var isDemo = false
    @Published var baseURL: URL?
    @Published var device: Device?
    @Published var lastError: String?
    @Published var busy = false

    private var token = ""
    private let tokenKey = "bridge_token"
    private let defaults = UserDefaults.standard
    let demo = DemoStore()

    init() {
        // 截图模式：只由 CI 通过启动参数触发，不写入持久存储
        if UserDefaults.standard.bool(forKey: "screenshotDemo") {
            isDemo = true
            isConnected = true
            baseURL = URL(string: "http://demo.local")!
            device = Device(id: "demo", name: "演示设备", scopes: ["chat.read", "chat.write"], rootIds: [])
            return
        }
        if defaults.bool(forKey: "demo_mode") {
            isDemo = true
            isConnected = true
            device = Device(id: "demo", name: "演示设备", scopes: ["chat.read", "chat.write"], rootIds: [])
            return
        }
        if let raw = defaults.string(forKey: "base_url"), let url = BridgeClient.normalizeBaseURL(raw) {
            baseURL = url
            token = KeychainStore.get(tokenKey) ?? ""
            if !token.isEmpty {
                isConnected = true
                if let data = defaults.data(forKey: "device"),
                   let saved = try? JSONDecoder().decode(Device.self, from: data) {
                    device = saved
                }
            }
        }
    }

    private var client: BridgeClient? {
        guard let baseURL else { return nil }
        return BridgeClient(baseURL: baseURL, token: token)
    }

    func connect(baseURLString: String, token rawToken: String) async {
        let trimmed = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = BridgeClient.normalizeBaseURL(baseURLString) else {
            lastError = "服务器地址格式不正确"
            return
        }
        guard !trimmed.isEmpty else {
            lastError = "请填写访问令牌"
            return
        }
        busy = true
        defer { busy = false }
        lastError = nil
        do {
            _ = try await BridgeClient.checkHealth(baseURL: url)
            let client = BridgeClient(baseURL: url, token: trimmed)
            let me = try await client.currentDevice()
            finishConnect(url: url, token: trimmed, device: me, demo: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func pair(baseURLString: String, code: String, deviceName: String) async {
        guard let url = BridgeClient.normalizeBaseURL(baseURLString) else {
            lastError = "服务器地址格式不正确"
            return
        }
        let trimmedCode = Self.normalizePairingCode(code)
        let trimmedName = deviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedCode.count >= 8 else {
            lastError = "配对码至少 8 位"
            return
        }
        guard !trimmedName.isEmpty else {
            lastError = "请填写设备名称"
            return
        }
        busy = true
        defer { busy = false }
        lastError = nil
        do {
            _ = try await BridgeClient.checkHealth(baseURL: url)
            let pairing = try await BridgeClient.exchangePairing(baseURL: url, code: trimmedCode, deviceName: trimmedName)
            finishConnect(url: url, token: pairing.token, device: pairing.device, demo: false)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// 配对码统一形态：只留字母数字再转大写（与服务端 normalizePairingCode 一致）
    nonisolated static func normalizePairingCode(_ raw: String) -> String {
        String(raw.uppercased().filter { $0.isLetter || $0.isNumber })
    }

    /// 解析电脑端给出的一行：`http://IP:端口#配对码`，也兼容多个候选地址逗号分隔和旧版 `配对码#地址`。
    nonisolated static func parsePairingLine(_ raw: String) -> (urls: [String], code: String)? {
        let line = raw.split(whereSeparator: { $0.isNewline })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { $0.contains("#") } ?? raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let hash = line.firstIndex(of: "#") else { return nil }
        let left = String(line[..<hash]).trimmingCharacters(in: .whitespacesAndNewlines)
        let right = String(line[line.index(after: hash)...]).trimmingCharacters(in: .whitespacesAndNewlines)
        func containsURL(_ value: String) -> Bool {
            value.lowercased().contains("http://") || value.lowercased().contains("https://")
        }
        let rawUrls: String
        let rawCode: String
        if containsURL(left) {
            rawUrls = left
            rawCode = right
        } else if containsURL(right) {
            rawUrls = right
            rawCode = left
        } else {
            return nil
        }
        let urls = rawUrls.split(separator: ",").map { part -> String in
            var text = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if let q = text.firstIndex(of: "?") {
                text = String(text[..<q])
            }
            return text
        }.filter { !$0.isEmpty }
        let code = normalizePairingCode(rawCode)
        guard !urls.isEmpty, code.count >= 8 else { return nil }
        return (urls, code)
    }

    func pairFromLine(_ line: String, deviceName: String) async {
        guard let parsed = Self.parsePairingLine(line) else {
            lastError = "配对链接格式不对，应为 http://地址:端口#配对码（多个地址用逗号分隔）"
            return
        }
        let trimmedName = deviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            lastError = "请填写设备名称"
            return
        }
        busy = true
        defer { busy = false }
        lastError = nil
        // 一次给多个候选地址时，先做健康检查挑出可达的，再只对可达地址兑换一次配对码
        // （配对码 10 分钟内有效且只能用一次，不能在不可达地址上白白消耗尝试次数）
        var reachable: [URL] = []
        for raw in parsed.urls {
            guard let url = BridgeClient.normalizeBaseURL(raw) else { continue }
            if (try? await BridgeClient.checkHealth(baseURL: url)) != nil {
                reachable.append(url)
            }
        }
        guard !reachable.isEmpty else {
            lastError = "连不上配对链接里的服务器地址，请确认手机和电脑在同一网络，或隧道已经开启"
            return
        }
        var lastFailure: Error?
        for url in reachable {
            do {
                let pairing = try await BridgeClient.exchangePairing(baseURL: url, code: parsed.code, deviceName: trimmedName)
                finishConnect(url: url, token: pairing.token, device: pairing.device, demo: false)
                return
            } catch let error as BridgeError {
                if case .http(let status, _) = error, status >= 400, status < 500 {
                    // 码不对/过期/已用过：换地址也没用，直接报错
                    lastError = error.localizedDescription
                    return
                }
                lastFailure = error
            } catch {
                lastFailure = error
            }
        }
        lastError = lastFailure?.localizedDescription ?? "配对失败"
    }

    func startDemo() {
        finishConnect(
            url: URL(string: "http://demo.local")!,
            token: "",
            device: Device(id: "demo", name: "演示设备", scopes: ["chat.read", "chat.write"], rootIds: []),
            demo: true
        )
    }

    func disconnect() {
        baseURL = nil
        token = ""
        device = nil
        isConnected = false
        isDemo = false
        lastError = nil
        defaults.removeObject(forKey: "base_url")
        defaults.removeObject(forKey: "device")
        defaults.set(false, forKey: "demo_mode")
        KeychainStore.delete(tokenKey)
    }

    private func finishConnect(url: URL, token: String, device: Device, demo: Bool) {
        self.baseURL = url
        self.token = token
        self.device = device
        self.isDemo = demo
        isConnected = true
        lastError = nil
        defaults.set(url.absoluteString, forKey: "base_url")
        defaults.set(demo, forKey: "demo_mode")
        if let data = try? JSONEncoder().encode(device) {
            defaults.set(data, forKey: "device")
        }
        if demo {
            KeychainStore.delete(tokenKey)
        } else {
            KeychainStore.set(token, for: tokenKey)
        }
    }

    func fetchSessions() async -> [SessionItem] {
        if isDemo { return demo.sessions }
        guard let client else { return [] }
        do {
            let items = try await client.listSessions()
            lastError = nil
            return items
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    func fetchWorkspaces() async -> [ChatWorkspace] {
        if isDemo { return demo.workspaces }
        guard let client else { return [] }
        do {
            let items = try await client.listWorkspaces()
            lastError = nil
            return items
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    func createSession(workspaceId: String) async -> SessionItem? {
        if isDemo { return demo.createSession(inWorkspace: workspaceId) }
        guard let client else { return nil }
        do {
            let created = try await client.createSession(workspaceId: workspaceId)
            lastError = nil
            let sessions = (try? await client.listSessions()) ?? []
            if let found = sessions.first(where: { $0.id == created.id }) {
                return found
            }
            return SessionItem(
                id: created.id,
                title: nil,
                workspaceTitle: nil,
                updatedAt: Int(Date().timeIntervalSince1970 * 1000),
                running: true,
                blank: true,
                pendingInteraction: nil
            )
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    func fetchApprovals() async -> [ApprovalRow] {
        if isDemo {
            return demo.approvals.map {
                ApprovalRow(approval: $0, sessionTitle: demo.title(for: $0.sessionId))
            }
        }
        guard let client else { return [] }
        do {
            let sessions = try await client.listSessions()
            var rows: [ApprovalRow] = []
            // 会话列表的 pendingInteraction == "approval" 时才有待审批请求，避免逐个扫描全部会话
            for session in sessions where session.pendingInteraction == "approval" {
                if let items = try? await client.pendingApprovals(sessionId: session.id) {
                    rows += items.map {
                        ApprovalRow(approval: $0, sessionTitle: session.title ?? "未命名会话")
                    }
                }
            }
            return rows
        } catch {
            return []
        }
    }

    func fetchQuestions() async -> [QuestionSetRow] {
        if isDemo { return demo.questionRows }
        guard let client else { return [] }
        do {
            let sessions = try await client.listSessions()
            var rows: [QuestionSetRow] = []
            // 被提问阻塞的会话仍处于 running 状态，只扫描运行中的会话，避免每轮请求全部会话
            for session in sessions where session.running {
                if let items = try? await client.pendingQuestions(sessionId: session.id) {
                    rows += items.map {
                        QuestionSetRow(set: $0, sessionId: session.id, sessionTitle: session.title ?? "未命名会话")
                    }
                }
            }
            return rows
        } catch {
            return []
        }
    }

    func answerQuestion(sessionId: String, callId: String, answers: [[String: Any]]) async -> Bool {
        if isDemo {
            demo.answerQuestion(callId: callId, answers: answers)
            return true
        }
        guard let client else { return false }
        do {
            try await client.answerQuestion(sessionId: sessionId, callId: callId, answers: answers)
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func fetchMessages(sessionId: String) async -> [ChatMessage] {
        if isDemo { return demo.messages[sessionId] ?? [] }
        guard let client else { return [] }
        do {
            let items = try await client.history(sessionId: sessionId)
            lastError = nil
            return items
        } catch {
            lastError = error.localizedDescription
            return []
        }
    }

    func sendMessage(sessionId: String, text: String) async {
        if isDemo {
            demo.send(sessionId: sessionId, text: text)
            return
        }
        guard let client else { return }
        do {
            try await client.sendMessage(sessionId: sessionId, text: text)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func decide(sessionId: String, approvalId: String, outcome: String) async {
        if isDemo {
            demo.decide(approvalId: approvalId, outcome: outcome)
            return
        }
        guard let client else { return }
        do {
            try await client.decide(sessionId: sessionId, approvalId: approvalId, outcome: outcome)
        } catch {
            lastError = error.localizedDescription
        }
    }
}
