# App Store 上架文案（草稿）

## 基本信息

- App 名称：DSH Remote
- 副标题：在手机上指挥你的 AI 编程助手
- 主分类：Developer Tools（开发者工具）
- 次分类：Productivity
- 年龄分级：4+
- Bundle ID：com.dshremote.app
- 定价：US$0.99 买断（已选定；可在 App Store Connect 随时改价）

## 市场观察（2026-12-15 查询美区/国区 App Store）

- DSH Mobile: Agent Remote（免费，美区评分 4.6 / 10 条）
- Fish Pocket: DSH Agent（免费，美区评分 4.9 / 103 条；引擎在 App 内）
- DSH Pocket / Pocket for DSH（免费，需装配套电脑插件）
- AI-HUB（免费，需配套插件）
- DSH Teamwork（免费）
- DeepHarness（US$0.99 / ¥1）
- 掌中鲸（免费，第三方，需自有桌面伴侣 App，与 dsh-remote-bridge 不兼容）
- 「DSH Remote」作为名称在搜索结果中未见完全同名 App（但「掌中鲸」副标题含 DSH Remote）

## 简介（Promotional Text，≤170 字符）

在手机上查看电脑上的 DeepSeek Harness 会话，发送指令，快速处理待审批请求。数据只在你和你的电脑之间传输。

## 描述（Description）

DSH Remote 是 DeepSeek Harness（DSH）的移动端搭档。它连接你电脑上正在运行的 DSH 服务，让你离开电脑时也能掌握进度。

主要功能：
- 会话列表：查看正在运行和最近的会话
- 新建会话：在手机上选择工作区即可开始新会话
- 实时聊天：查看消息并给会话发送新指令
- 审批处理：对需要确认的操作一键「同意一次」或「拒绝」
- 简单连接：粘贴电脑端的一行配对链接，或输入服务器地址和一次性配对码 / 访问令牌
- 提问回答：手机上回答 DSH 的 `ask_user_question` 单选/多选问题
- 演示模式：无需电脑即可体验全部界面
- 隐私优先：访问令牌保存在系统钥匙串，数据只与你的服务器通信

注意：完整功能需要你在电脑上安装并运行 DeepSeek Harness 及远程桥插件；演示模式无需任何服务端。

## 关键词（≤100 字符）

DSH,DeepSeek,Harness,remote,编程,助手,终端,AI,approval,agent

## 审核备注（App Review Notes）

本 App 是用户自有电脑上 DeepSeek Harness 服务的客户端。审核时无需电脑或账号：请在欢迎页点击「先看看演示模式」，即可体验会话列表、聊天和审批等全部界面。演示模式不发送任何网络请求。隐私政策：<部署后的 privacy.html URL>。说明：应用允许用户填入自建服务器（局域网 IP 或隧道 HTTP 地址），因此 Info.plist 开启了 ATS 例外 NSAllowsArbitraryLoads；应用本身不内置任何服务器，也不收集用户数据。

## App 隐私标签

- Data Not Collected（不收集数据）
- 说明：应用仅在本地保存服务器地址与令牌；所有网络请求由用户发起并直接发往用户自己的服务器。

## 审核前需准备

- 支持 URL：`https://<用户名>.github.io/dsh-remote-ios/support.html`（部署 GitHub Pages 后）
- 隐私政策 URL：`https://<用户名>.github.io/dsh-remote-ios/privacy.html`
- 截图：6.7 英寸（1290×2796）至少 3 张：会话列表、聊天、审批；可附提问页。GitHub Actions 运行 iOS workflow 时勾选「生成 App Store 6.7 英寸截图」，会自动用演示模式截 4 张并在 artifact `app-store-screenshots` 里给出
- App 图标：1024×1024 PNG（`DSHRemote/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`）
