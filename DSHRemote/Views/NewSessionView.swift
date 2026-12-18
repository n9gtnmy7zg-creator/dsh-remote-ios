import SwiftUI

struct NewSessionView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let onCreated: (SessionItem) -> Void

    @State private var workspaces: [ChatWorkspace] = []
    @State private var loaded = false
    @State private var creatingId: String?

    var body: some View {
        NavigationStack {
            List {
                if loaded && workspaces.isEmpty {
                    Text("没有可用的工作区。请先在电脑上添加工作区，并确认设备有访问权限。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(workspaces) { workspace in
                    Button {
                        Task { await create(in: workspace) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(workspace.title)
                                    .foregroundStyle(.primary)
                                if !workspace.path.isEmpty {
                                    Text(workspace.path)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if creatingId == workspace.id {
                                ProgressView()
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .disabled(creatingId != nil)
                }
                if let error = app.lastError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle("新建会话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .task {
                workspaces = await app.fetchWorkspaces()
                loaded = true
            }
        }
    }

    @MainActor
    private func create(in workspace: ChatWorkspace) async {
        creatingId = workspace.id
        let session = await app.createSession(workspaceId: workspace.id)
        creatingId = nil
        if let session {
            onCreated(session)
        }
    }
}
