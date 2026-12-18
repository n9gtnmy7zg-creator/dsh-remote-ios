import Foundation

struct HealthResponse: Decodable, Sendable {
    let ok: Bool
    let version: String
    let pluginVersion: String
}

struct Device: Codable, Sendable {
    let id: String
    let name: String
    let scopes: [String]
    let rootIds: [String]
}

struct PairingResponse: Decodable, Sendable {
    let token: String
    let device: Device
}

struct ChatWorkspace: Decodable, Identifiable, Sendable {
    let id: String
    let title: String
    let rootId: String
    let path: String
    let createdAt: String
    let updatedAt: String
}

struct CreatedSession: Decodable, Sendable {
    let id: String
    let agentPreset: String?
}

struct SessionItem: Decodable, Identifiable, Sendable {
    let id: String
    let title: String?
    let workspaceTitle: String?
    let updatedAt: Int?
    let running: Bool
    let blank: Bool
    let pendingInteraction: String?
}

struct PendingApproval: Decodable, Identifiable, Sendable {
    let id: String
    let sessionId: String
    let toolName: String
    let reason: String?
    let detail: String?
    let risk: String
    let requestedAt: Int
}

struct ChatMessage: Identifiable, Sendable {
    enum Role: Sendable {
        case user
        case assistant
    }

    let id: String
    let role: Role
    let text: String

    init(id: String = UUID().uuidString, role: Role, text: String) {
        self.id = id
        self.role = role
        self.text = text
    }
}

struct ApprovalRow: Identifiable, Sendable {
    let approval: PendingApproval
    let sessionTitle: String

    var id: String { approval.id }
}

struct PendingQuestionOption: Decodable, Identifiable, Sendable {
    let label: String
    let description: String?

    var id: String { label }
}

struct PendingQuestionItem: Decodable, Identifiable, Sendable {
    let id: String
    let question: String
    let header: String?
    let detail: String?
    let multiSelect: Bool?
    let options: [PendingQuestionOption]?
}

struct PendingQuestionSet: Decodable, Identifiable, Sendable {
    let callId: String
    let state: String?
    let viaBridge: Bool?
    let questions: [PendingQuestionItem]

    var id: String { callId }
}

struct QuestionSetRow: Identifiable, Sendable {
    let set: PendingQuestionSet
    let sessionId: String
    let sessionTitle: String

    var id: String { sessionId + ":" + set.callId }
}
