import SwiftUI

struct ChatView: View {
    @EnvironmentObject var app: AppState
    let session: SessionItem
    @State private var messages: [ChatMessage] = []
    @State private var draft = ""
    @State private var sending = false
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                }
                .onChange(of: messages.count) { _ in
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .overlay {
                    if !loaded {
                        ProgressView()
                    } else if messages.isEmpty {
                        Text("这个会话还没有消息")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let err = app.lastError {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            HStack(alignment: .bottom, spacing: 8) {
                TextField("给这个会话发指令…", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .textFieldStyle(.roundedBorder)
                Button {
                    Task { await send() }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                }
                .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            while !Task.isCancelled {
                await load()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    private var displayTitle: String {
        if let title = session.title, !title.isEmpty {
            return title
        }
        return "会话"
    }

    @MainActor
    private func load() async {
        let result = await app.fetchMessages(sessionId: session.id)
        messages = result
        loaded = true
    }

    @MainActor
    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        sending = true
        draft = ""
        await app.sendMessage(sessionId: session.id, text: text)
        sending = false
        await load()
    }
}

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 3) {
            Text(message.role == .user ? "你" : "DSH")
                .font(.caption2)
                .foregroundStyle(.secondary)
            MarkdownText(content: message.text)
                .font(.body)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    message.role == .user ? Color.blue : Color.gray.opacity(0.18),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .foregroundStyle(message.role == .user ? Color.white : Color.primary)
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }
}
