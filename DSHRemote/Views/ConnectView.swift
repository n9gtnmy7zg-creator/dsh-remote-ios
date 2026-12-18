import SwiftUI

struct ConnectView: View {
    @EnvironmentObject var app: AppState
    @State private var server = ""
    @State private var token = ""
    @State private var code = ""
    @State private var pairLine = ""
    @State private var deviceName = "我的 iPhone"
    @State private var mode: Mode = .pairingLink

    enum Mode: String, CaseIterable, Identifiable {
        case pairingLink = "配对链接"
        case pairing = "配对码"
        case token = "令牌连接"

        var id: String { rawValue }
    }

    private var trimmedServer: String {
        server.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSubmit: Bool {
        if app.busy { return false }
        switch mode {
        case .token:
            return !trimmedServer.isEmpty && !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .pairing:
            return !trimmedServer.isEmpty && code.trimmingCharacters(in: .whitespacesAndNewlines).count >= 8
        case .pairingLink:
            return pairLine.contains("#") && pairLine.trimmingCharacters(in: .whitespacesAndNewlines).count >= 10
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(.white)
                            .frame(width: 84, height: 84)
                            .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 22))
                        Text("DSH Remote")
                            .font(.title.bold())
                        Text("在手机上远程查看和指挥你的 DeepSeek Harness")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)

                Section("连接方式") {
                    Picker("方式", selection: $mode) {
                        ForEach(Mode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    if mode == .pairingLink {
                        TextField("配对链接", text: $pairLine, prompt: Text("http://192.168.1.10:3090#12345-67890"))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        TextField("设备名称", text: $deviceName)
                    } else {
                        TextField("服务器地址", text: $server, prompt: Text("http://192.168.1.10:3090"))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        if mode == .token {
                            SecureField("访问令牌", text: $token)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            TextField("配对码（8 位以上）", text: $code)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            TextField("设备名称", text: $deviceName)
                        }
                    }
                } header: {
                    Text("服务器")
                } footer: {
                    switch mode {
                    case .pairingLink:
                        Text("把电脑端「手机设置」/remote 或 /tunnel 给出的一整行「地址#配对码」粘到这里；多个候选地址（逗号分隔）会自动逐个尝试。")
                    case .pairing:
                        Text("配对码是电脑端显示的 10 位数字（如 12345-67890，横线可省略），10 分钟内有效且只能用一次。")
                    case .token:
                        Text("令牌可在电脑端「手机设置」的设备列表中找到；应用只把令牌保存在本机钥匙串。")
                    }
                }

                if let err = app.lastError {
                    Section {
                        Text(err)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                Section {
                    Button {
                        Task {
                            switch mode {
                            case .token:
                                await app.connect(baseURLString: server, token: token)
                            case .pairing:
                                await app.pair(baseURLString: server, code: code, deviceName: deviceName)
                            case .pairingLink:
                                await app.pairFromLine(pairLine, deviceName: deviceName)
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if app.busy {
                                ProgressView()
                                    .padding(.trailing, 6)
                            }
                            Text(app.busy ? "连接中…" : "连接")
                                .bold()
                            Spacer()
                        }
                    }
                    .disabled(!canSubmit)

                    Button("先看看演示模式") {
                        app.startDemo()
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("连接")
            .onAppear {
                if server.isEmpty, let url = app.baseURL, !app.isDemo {
                    server = url.absoluteString
                }
            }
        }
    }
}
