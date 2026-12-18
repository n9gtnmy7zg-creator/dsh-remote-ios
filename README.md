# DSH Remote

原生 SwiftUI iOS 客户端，用来在手机上查看并指挥你电脑上的 DeepSeek Harness（DSH）。

## 功能

- 会话列表：显示运行中的会话、工作区、最近更新时间、待审批标记，5 秒自动刷新
- 新建会话：在会话列表右上角「+」选择工作区新建会话
- 会话内容：查看消息（Markdown 与代码块渲染）、发送新消息（进入队列）
- 提问：回答 DSH 的 `ask_user_question` 单选/多选/自定义问题
- 审批：待审批的请求一键「同意一次 / 拒绝」
- 连接：粘贴电脑端给出的一行「地址#配对码」（多个候选地址用逗号分隔，如 `http://IP:3090,http://xxx.trycloudflare.com#12345-67890`；也兼容「配对码#地址」），或手填服务器地址 + 一次性配对码 / 访问令牌
- 演示模式：内置示例会话与审批，不连接任何服务器（App Store 审核用）
- 令牌保存在系统钥匙串，支持断开连接并清除本地数据

## 目录

```
project.yml                 XcodeGen 工程定义（bundle id: com.dshremote.app）
ExportOptions.plist         归档导出配置（teamID 由 CI 注入）
DSHRemote/
  App/DSHRemoteApp.swift    入口
  Models/BridgeModels.swift API 模型
  Services/BridgeClient.swift  /api/v1 客户端
  Services/KeychainStore.swift
  Services/DemoStore.swift   演示数据
  Services/AppState.swift    全局状态与数据流
  Views/                     Connect / Sessions / NewSession / Chat / Questions / Approvals / Settings
  Resources/Info.plist
  Resources/Assets.xcassets
.github/workflows/ios.yml    CI：模拟器编译；手动触发上传 TestFlight / 生成 App Store 截图
.github/workflows/deploy-pages.yml  GitHub Pages：部署 docs/ 隐私政策与支持页
docs/                       隐私政策、支持页（HTML）、App Store 文案、上架操作手册（publish-guide.md）
DSHRemoteTests/             单元测试（配对链接解析、Markdown 分段）
scripts/                     图标生成、Swift 语法检查、GitHub 上传脚本（github_upload.py）
```

> 注意：`ios/` 目录本身就是 Git 仓库根目录，`.github/workflows/ios.yml` 必须位于仓库根下才会被 GitHub Actions 识别。

## 本地构建（macOS）

```bash
brew install xcodegen
cd ios
xcodegen generate
open DSHRemote.xcodeproj
```

或命令行：

```bash
xcodebuild -project DSHRemote.xcodeproj -scheme DSHRemote \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild test -project DSHRemote.xcodeproj -scheme DSHRemote \
  -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO
```

## 云端发布（GitHub Actions）

> 本机没有装 Git 也可以：在 GitHub 建好空仓库后，生成一个 classic token（勾选 `repo` + `workflow`，7 天有效），然后运行：
>
> ```powershell
> $env:GITHUB_TOKEN='ghp_xxx'
> python scripts/github_upload.py --repo dsh-remote-ios --pages
> ```
>
> 脚本会自动创建仓库（如果还没有）、上传 `ios/` 全部文件（含隐藏的 `.github` workflow）、启用 GitHub Pages 并触发 Pages 部署。

1. 把 `ios/` 作为仓库根目录推送到 GitHub。
2. 在仓库 Settings → Secrets and variables → Actions 中添加：
   - `APPLE_TEAM_ID`：Apple Developer 团队 ID（10 位）
   - `ASC_KEY_ID`：App Store Connect API Key ID
   - `ASC_ISSUER_ID`：App Store Connect Issuer ID
   - `ASC_PRIVATE_KEY_B64`：`AuthKey_XXXX.p8` 的 Base64（`base64 -i AuthKey_XXXX.p8`）
3. Actions → iOS → Run workflow，勾选「上传签名包到 TestFlight」；需要 6.7 英寸截图时同时勾「生成 App Store 6.7 英寸截图」，完成后在运行页下载 `app-store-screenshots` artifact（1290×2796，共 4 张：会话、聊天、审批、提问）。
4. 在 App Store Connect 完成 App 信息、隐私、定价后提交审核。

## 隐私政策与支持页（GitHub Pages）

`docs/index.html`、`docs/privacy.html`、`docs/support.html` 是上架所需的公开页面，由 `.github/workflows/deploy-pages.yml` 部署到 GitHub Pages：

1. 仓库 Settings → Pages → Build and deployment → Source 选 **GitHub Actions**。
2. 首次推送或手动运行 **Pages** workflow 后，页面地址为：
   - `https://<用户名>.github.io/<仓库名>/`
   - `https://<用户名>.github.io/<仓库名>/privacy.html`
   - `https://<用户名>.github.io/<仓库名>/support.html`
3. 把隐私政策 URL 与支持 URL 填入 App Store Connect；审核备注里也写隐私政策 URL。

## 服务端

电脑端安装并启用 `dsh-remote-bridge`（DSH 插件「手机设置」开启远程访问）。应用会请求
`http://<电脑IP>:3090/api/v1/...`（地址填根地址或带 `/api/v1` 都可以，会自动规范化）。
外网使用请自行在电脑端配置隧道（如 Cloudflare Tunnel），把公网地址填入应用。

## 上架清单

- [ ] App Store Connect 新建 App，Bundle ID `com.dshremote.app`（或在 `project.yml` 修改）
- [ ] 隐私政策 URL：把 `docs/` 发布到 GitHub Pages（`docs/privacy.html`、`docs/index.html`）
- [ ] 定价：US$0.99 买断（已选定，可在 App Store Connect 改）
- [ ] 审核备注说明「演示模式入口，审核无需电脑或账号」
- [ ] App 隐私标签：Data Not Collected
- [ ] 内购 / 订阅（后续可选）

## 已知限制

- 当前走的是 bridge 冻结的 REST `/api/v1`（2.x 可用；3.0 之前需迁移到 `/ws/mobile`）
- 无推送通知；外网访问需用户自行配置隧道
- 提问页只扫描运行中的会话（被提问阻塞的会话仍为 running）；超时后的「continued」提问可能不显示
