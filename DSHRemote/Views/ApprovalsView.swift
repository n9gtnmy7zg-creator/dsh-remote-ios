import SwiftUI

struct ApprovalsView: View {
    @EnvironmentObject var app: AppState
    @State private var rows: [ApprovalRow] = []
    @State private var loaded = false
    @State private var workingId: String?

    var body: some View {
        NavigationStack {
            List {
                if loaded && rows.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.shield")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("没有待审批的请求")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
                ForEach(rows) { row in
                    Section {
                        ApprovalCard(row: row, working: workingId == row.id) { outcome in
                            Task { await decide(row, outcome: outcome) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("审批")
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
        let result = await app.fetchApprovals()
        rows = result
        loaded = true
    }

    @MainActor
    private func decide(_ row: ApprovalRow, outcome: String) async {
        workingId = row.id
        await app.decide(sessionId: row.approval.sessionId, approvalId: row.approval.id, outcome: outcome)
        workingId = nil
        await load()
    }
}

struct ApprovalCard: View {
    let row: ApprovalRow
    let working: Bool
    let onDecision: (String) -> Void

    private var isHighRisk: Bool {
        row.approval.risk == "full-access"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(row.approval.toolName)
                    .font(.headline)
                Spacer()
                Text(isHighRisk ? "高风险" : "标准")
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background((isHighRisk ? Color.red : Color.orange).opacity(0.15), in: Capsule())
                    .foregroundStyle(isHighRisk ? .red : .orange)
            }
            Text(row.sessionTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let reason = row.approval.reason, !reason.isEmpty {
                Text(reason)
                    .font(.subheadline)
            }
            if let detail = row.approval.detail, !detail.isEmpty {
                Text(detail)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(8)
            }
            HStack(spacing: 12) {
                Button {
                    onDecision("allowed-once")
                } label: {
                    Text(working ? "…" : "同意一次")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(working)

                Button(role: .destructive) {
                    onDecision("rejected")
                } label: {
                    Text("拒绝")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(working)
            }
        }
        .padding(.vertical, 4)
    }
}
