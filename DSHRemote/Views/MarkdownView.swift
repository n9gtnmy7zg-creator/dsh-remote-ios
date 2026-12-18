import SwiftUI

/// 轻量 Markdown 渲染：行内样式交给 AttributedString，围栏代码块单独渲染。
struct MarkdownText: View {
    let content: String

    enum Segment {
        case text(String)
        case code(String, String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(Self.segments(from: content).enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let text):
                    Text(Self.attributed(text))
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                case .code(let code, let language):
                    CodeBlock(code: code, language: language)
                }
            }
        }
    }

    nonisolated static func segments(from raw: String) -> [Segment] {
        var result: [Segment] = []
        var buffer: [String] = []
        var language = ""
        var inCode = false
        for line in raw.components(separatedBy: .newlines) {
            if line.hasPrefix("```") {
                if inCode {
                    result.append(.code(buffer.joined(separator: "\n"), language))
                    buffer = []
                    language = ""
                    inCode = false
                } else {
                    if !buffer.isEmpty {
                        result.append(.text(buffer.joined(separator: "\n")))
                        buffer = []
                    }
                    language = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    inCode = true
                }
            } else {
                buffer.append(line)
            }
        }
        if inCode {
            result.append(.code(buffer.joined(separator: "\n"), language))
        } else if !buffer.isEmpty {
            result.append(.text(buffer.joined(separator: "\n")))
        }
        return result
    }

    nonisolated static func attributed(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }
}

private struct CodeBlock: View {
    let code: String
    let language: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !language.isEmpty {
                Text(language)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
    }
}
