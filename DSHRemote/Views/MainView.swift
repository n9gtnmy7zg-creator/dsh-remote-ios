import SwiftUI

struct MainView: View {
    /// 可选起始页：截图构建时传入 "questions" / "approvals" / "settings"，正常使用为 nil。
    var initialTab: String? = nil
    @State private var selection = 0

    private var startingTab: Int {
        switch initialTab {
        case "questions": return 1
        case "approvals": return 2
        case "settings": return 3
        default: return 0
        }
    }

    var body: some View {
        TabView(selection: $selection) {
            SessionsView()
                .tabItem { Label("会话", systemImage: "bubble.left.and.bubble.right") }
                .tag(0)
            QuestionsView()
                .tabItem { Label("提问", systemImage: "questionmark.bubble") }
                .tag(1)
            ApprovalsView()
                .tabItem { Label("审批", systemImage: "checkmark.shield") }
                .tag(2)
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
                .tag(3)
        }
        .onAppear {
            selection = startingTab
        }
    }
}

struct SessionsView: View {
    @EnvironmentObject var app: AppState
    @State private var sessions: [SessionItem] = []
    @State private var loaded = false
    @State private var showNewSession = false
    @State private var newSession: SessionItem?

    var body: some View {
        NavigationStack {
            List {
                if app.isDemo {
                    Text("演示模式：以下为示例数据，不会连接任何服务器。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(sessions) { session in
                    NavigationLink {
                        ChatView(session: session)
                    } label: {
                        SessionRow(session: session)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("会话")
            .overlay {
                if !loaded {
                    ProgressView("加载中…")
                } else if let error = app.lastError, sessions.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                        Text("连接失败")
                            .foregroundStyle(.secondary)
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Text("下拉重试，或到「设置」断开后重新连接")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                } else if sessions.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("还没有会话")
                            .foregroundStyle(.secondary)
                        Text("在电脑上创建一个会话后，这里会自动出现")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showNewSession = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("新建会话")
                }
            }
            .sheet(isPresented: $showNewSession) {
                NewSessionView { session in
                    newSession = session
                    showNewSession = false
                    Task { await load() }
                }
                .environmentObject(app)
            }
            .navigationDestination(isPresented: Binding(
                get: { newSession != nil },
                set: { if !$0 { newSession = nil } }
            )) {
                if let session = newSession {
                    ChatView(session: session)
                }
            }
            .refreshable { await load() }
            .task {
                while !Task.isCancelled {
                    await load()
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                }
            }
        }
    }

    @MainActor
    private func load() async {
        let result = await app.fetchSessions()
        sessions = result
        loaded = true
    }
}

struct SessionRow: View {
    let session: SessionItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(session.running ? Color.green : Color.gray.opacity(0.35))
                .frame(width: 9, height: 9)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 3) {
                Text(displayTitle)
                    .font(.body.weight(.medium))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    if let workspace = session.workspaceTitle, !workspace.isEmpty {
                        Text(workspace)
                    }
                    if let updated = session.updatedAt {
                        Text(Date(timeIntervalSince1970: Double(updated) / 1000), style: .relative)
                    }
                    if session.running {
                        Text("运行中")
                    }
                    if session.pendingInteraction == "approval" {
                        Text("待审批")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    private var displayTitle: String {
        if let title = session.title, !title.isEmpty {
            return title
        }
        return "未命名会话"
    }
}
