import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @State private var showPrivacy = false
    @State private var confirmDisconnect = false

    var body: some View {
        NavigationStack {
            Form {
                Section("连接") {
                    if app.isDemo {
                        LabeledContent("模式") {
                            Text("演示模式")
                        }
                    } else {
                        LabeledContent("服务器") {
                            Text(app.baseURL?.absoluteString ?? "-")
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        LabeledContent("设备") {
                            Text(app.device?.name ?? "-")
                        }
                    }
                }
                Section("关于") {
                    LabeledContent("版本") {
                        Text(appVersion)
                    }
                    Button("隐私政策") {
                        showPrivacy = true
                    }
                }
                Section {
                    Button("断开连接", role: .destructive) {
                        confirmDisconnect = true
                    }
                }
            }
            .navigationTitle("设置")
            .sheet(isPresented: $showPrivacy) {
                PrivacyView()
            }
            .confirmationDialog("确定断开连接？", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                Button("断开", role: .destructive) {
                    app.disconnect()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将删除本机保存的服务器地址和访问令牌。")
            }
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("DSH Remote 隐私政策")
                        .font(.title2.bold())
                    Text("生效日期：2026 年 12 月 15 日")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("DSH Remote 不收集、不上传、不出售任何个人数据。")
                        .font(.headline)
                    Text("1. 我们处理哪些数据")
                        .font(.headline)
                    Text("你主动填写的服务器地址、设备访问令牌和配对码仅保存在你的设备本地（令牌保存在系统钥匙串）。打开「演示模式」时，应用不连接任何服务器，也不发送任何网络请求。")
                    Text("2. 网络通信")
                        .font(.headline)
                    Text("在普通模式下，应用只与你填写的 DSH 服务器地址通信，用于获取会话列表、消息、待回答提问和待审批请求，以及发送你的消息、回答和审批决定。这些请求不经过我们的服务器。")
                    Text("3. 数据共享")
                        .font(.headline)
                    Text("我们不与任何第三方共享、出售或转让你的数据。")
                    Text("4. 数据删除")
                        .font(.headline)
                    Text("在「设置」中点击「断开连接」，即可删除本机保存的服务器地址、设备信息与访问令牌。")
                    Text("5. 联系我们")
                        .font(.headline)
                    Text("如对本政策有疑问，请通过 App Store 页面上的开发者联系方式与我们联系。")
                }
                .padding()
            }
            .navigationTitle("隐私政策")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
}
