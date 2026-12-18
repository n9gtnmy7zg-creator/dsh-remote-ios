import SwiftUI

@main
struct DSHRemoteApp: App {
    @StateObject private var app = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(app)
                .tint(.blue)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var app: AppState

    /// 截图模式：只由 CI 用启动参数 `-screenshotDemo YES -screen <页面>` 触发，正常启动时为 nil。
    private var screenshotScreen: String? {
        UserDefaults.standard.string(forKey: "screen")
    }

    var body: some View {
        Group {
            if let screen = screenshotScreen {
                switch screen {
                case "chat":
                    NavigationStack {
                        ChatView(session: app.demo.sessions[0])
                    }
                case "newsession":
                    NewSessionView { _ in }
                default:
                    MainView(initialTab: screen)
                }
            } else if app.isConnected {
                MainView()
            } else {
                ConnectView()
            }
        }
        .animation(.default, value: app.isConnected)
    }
}
