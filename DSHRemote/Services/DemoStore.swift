import Foundation

final class DemoStore {
    private(set) var workspaces: [ChatWorkspace] = []
    private(set) var sessions: [SessionItem] = []
    private(set) var messages: [String: [ChatMessage]] = [:]
    private(set) var approvals: [PendingApproval] = []
    private(set) var questionRows: [QuestionSetRow] = []

    init() {
        seed()
    }

    func title(for sessionId: String) -> String {
        sessions.first { $0.id == sessionId }?.title ?? "未命名会话"
    }

    private func seed() {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        let s1 = SessionItem(
            id: "demo-session-1",
            title: "整理本周工作进展",
            workspaceTitle: "演示工作区",
            updatedAt: now - 60_000,
            running: true,
            blank: false,
            pendingInteraction: "approval"
        )
        let s2 = SessionItem(
            id: "demo-session-2",
            title: "优化登录接口超时问题",
            workspaceTitle: "演示工作区",
            updatedAt: now - 3_600_000,
            running: false,
            blank: false,
            pendingInteraction: nil
        )
        let s3 = SessionItem(
            id: "demo-session-3",
            title: "新会话",
            workspaceTitle: "演示工作区",
            updatedAt: now - 86_400_000,
            running: false,
            blank: true,
            pendingInteraction: nil
        )
        sessions = [s1, s2, s3]
        workspaces = [
            ChatWorkspace(
                id: "demo-workspace-1",
                title: "演示工作区",
                rootId: "demo-root",
                path: "demo-project",
                createdAt: "2026-12-15T00:00:00Z",
                updatedAt: "2026-12-15T00:00:00Z"
            )
        ]
        messages = [
            s1.id: [
                ChatMessage(role: .user, text: "帮我把这周的工作整理成一份进展清单，发给团队。"),
                ChatMessage(role: .assistant, text: "好的，我先汇总本周完成的 3 项任务：\n1. 完成移动端远程连接功能\n2. 修复审批列表刷新问题\n3. 补充接口文档\n\n需要我继续生成周报邮件草稿吗？"),
                ChatMessage(role: .user, text: "需要，重点写给产品经理看。"),
                ChatMessage(role: .assistant, text: "已生成草稿，正在等待你确认要执行的命令。")
            ],
            s2.id: [
                ChatMessage(role: .user, text: "登录接口有时候要等 10 秒，帮我看看是什么原因。"),
                ChatMessage(role: .assistant, text: "我检查了网关配置，初步判断是上游连接池过小。我准备修改 connectionPool 上限，需要你批准一次 shell 操作。")
            ],
            s3.id: []
        ]
        approvals = [
            PendingApproval(
                id: "demo-approval-1",
                sessionId: s1.id,
                toolName: "shell",
                reason: "执行周报导出脚本",
                detail: "npm run report -- --week 51",
                risk: "standard",
                requestedAt: now - 120_000
            )
        ]
        let demoQuestion = PendingQuestionSet(
            callId: "demo-call-1",
            state: "continued",
            viaBridge: true,
            questions: [
                PendingQuestionItem(
                    id: "q-report-scope",
                    question: "周报里要包含哪些内容？",
                    header: "周报范围",
                    detail: "可多选，也可以补充自定义说明。",
                    multiSelect: true,
                    options: [
                        PendingQuestionOption(label: "本周完成事项", description: "已完成的任务清单"),
                        PendingQuestionOption(label: "风险与阻塞", description: "需要产品经理关注的问题"),
                        PendingQuestionOption(label: "下周计划", description: "接下来要做的事情")
                    ]
                ),
                PendingQuestionItem(
                    id: "q-report-note",
                    question: "有需要补充的说明吗？",
                    header: nil,
                    detail: nil,
                    multiSelect: false,
                    options: nil
                )
            ]
        )
        questionRows = [
            QuestionSetRow(set: demoQuestion, sessionId: s2.id, sessionTitle: "优化登录接口超时问题")
        ]
    }

    func answerQuestion(callId: String, answers: [[String: Any]]) {
        questionRows.removeAll { $0.set.callId == callId }
    }

    func createSession(inWorkspace workspaceId: String) -> SessionItem? {
        guard let workspace = workspaces.first(where: { $0.id == workspaceId }) else { return nil }
        let session = SessionItem(
            id: "demo-session-\(UUID().uuidString)",
            title: "新会话",
            workspaceTitle: workspace.title,
            updatedAt: Int(Date().timeIntervalSince1970 * 1000),
            running: false,
            blank: true,
            pendingInteraction: nil
        )
        sessions.insert(session, at: 0)
        messages[session.id] = []
        return session
    }

    func decide(approvalId: String, outcome: String) {
        approvals.removeAll { $0.id == approvalId }
    }

    func send(sessionId: String, text: String) {
        var list = messages[sessionId] ?? []
        list.append(ChatMessage(role: .user, text: text))
        list.append(ChatMessage(role: .assistant, text: "（演示模式）已收到：\(text)\n真实连接后，这里会显示 DeepSeek Harness 的回答。"))
        messages[sessionId] = list
    }
}
