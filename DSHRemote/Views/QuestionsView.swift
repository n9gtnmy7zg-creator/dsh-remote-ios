import SwiftUI

struct QuestionsView: View {
    @EnvironmentObject var app: AppState
    @State private var rows: [QuestionSetRow] = []
    @State private var loaded = false
    @State private var workingKey: String?

    var body: some View {
        NavigationStack {
            List {
                if loaded && rows.isEmpty {
                    Section {
                        VStack(spacing: 8) {
                            Image(systemName: "questionmark.bubble")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("没有待回答的提问")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
                ForEach(rows) { row in
                    Section {
                        QuestionCard(row: row, working: workingKey == row.id) { answers in
                            Task { await submit(row, answers: answers) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("提问")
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
        let result = await app.fetchQuestions()
        rows = result
        loaded = true
    }

    @MainActor
    private func submit(_ row: QuestionSetRow, answers: [[String: Any]]) async {
        workingKey = row.id
        let ok = await app.answerQuestion(sessionId: row.sessionId, callId: row.set.callId, answers: answers)
        workingKey = nil
        if ok {
            await load()
        }
    }
}

struct QuestionCard: View {
    let row: QuestionSetRow
    let working: Bool
    let onSubmit: ([[String: Any]]) -> Void

    @State private var selections: [String: Set<String>] = [:]
    @State private var custom: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(row.sessionTitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            ForEach(row.set.questions) { question in
                VStack(alignment: .leading, spacing: 6) {
                    if let header = question.header, !header.isEmpty {
                        Text(header)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(question.question)
                        .font(.subheadline.weight(.medium))
                    if let detail = question.detail, !detail.isEmpty {
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let options = question.options, !options.isEmpty {
                        ForEach(options) { option in
                            optionButton(question: question, option: option)
                        }
                    }
                    TextField("自定义回答（可留空）", text: customBinding(for: question.id))
                        .textFieldStyle(.roundedBorder)
                        .font(.footnote)
                }
            }

            Button {
                onSubmit(buildAnswers())
            } label: {
                Text(working ? "提交中…" : "提交回答")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(working)
        }
        .padding(.vertical, 4)
    }

    private func customBinding(for id: String) -> Binding<String> {
        Binding(
            get: { custom[id] ?? "" },
            set: { custom[id] = $0 }
        )
    }

    private func optionButton(question: PendingQuestionItem, option: PendingQuestionOption) -> some View {
        let selected = selections[question.id]?.contains(option.label) ?? false
        return Button {
            var set = selections[question.id] ?? []
            if question.multiSelect == true {
                if selected {
                    set.remove(option.label)
                } else {
                    set.insert(option.label)
                }
            } else {
                set = [option.label]
            }
            selections[question.id] = set
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.label)
                        .foregroundStyle(.primary)
                    if let description = option.description, !description.isEmpty {
                        Text(description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func buildAnswers() -> [[String: Any]] {
        row.set.questions.map { question in
            var item: [String: Any] = [
                "id": question.id,
                "selected": Array(selections[question.id] ?? []).sorted()
            ]
            if let text = custom[question.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                item["custom"] = text
            }
            return item
        }
    }
}
