# DSH Remote 上架操作手册

这份手册记录从空账号到提交 App Store 审核的每一步。其中带「你」的是必须由你本人完成的（账号、令牌、签名、提交），其余我可以代做。

## 一、GitHub 仓库（免费）

1. 注册并登录 https://github.com 。
2. 打开 https://github.com/new 新建仓库：
   - Repository name：`dsh-remote-ios`
   - 可见性：**Public**（免费使用 GitHub Pages 放隐私政策页，代码公开没关系）
   - 不要勾选 Add a README / .gitignore / license，保持空仓库
3. 生成一个临时 classic token（7 天有效）：
   - 头像 → Settings → Developer settings → Personal access tokens → Tokens (classic) → Generate new token (classic)
   - Note：`dsh-upload`；Expiration：`7 days`
   - 勾选权限：`repo`、`workflow`
   - 复制 `ghp_` 开头的字符串
4. 把 token 写进本机 `C:\Users\Lenovo\Documents\deepseek-harness\default-workspace\.git-token.txt`（只写一行 token），或直接发给助手。
5. 助手执行（无需本机装 Git）：
   ```powershell
   $env:GITHUB_TOKEN = Get-Content .git-token.txt -Raw
   python ios\scripts\github_upload.py --repo dsh-remote-ios --pages
   ```
   脚本会建仓库、上传 `ios/` 下全部文件（含 `.github` 隐藏 workflow）、开启 GitHub Pages 并触发部署。

6. 建立 App ID（用于后面的签名与 App Store Connect）：
   - https://developer.apple.com/account → Certificates, Identifiers & Profiles → Identifiers → `+`
   - 选 App IDs → App，Description 任意，Bundle ID 选 Explicit 填 `com.dshremote.app`
   - Capabilities 不用额外勾选，保存。

## 二、Apple 开发者账号与 API Key（你）

1. 等 Developer Program 审核通过（邮件通知，一般 1～2 天），登录 https://developer.apple.com/account 确认。
2. 记录 **Team ID**（Membership details 页面，10 位字符）。
3. 创建 App Store Connect API Key：
   - https://appstoreconnect.apple.com → Users and Access → Integrations → App Store Connect API → `+`
   - 名称任意（如 `dsh-ci`），权限选 **App Manager**（或 Admin）
   - 生成后下载 `AuthKey_XXXXXXXXXX.p8`（只能下载一次，妥善保存）
   - 记录 **Key ID** 与 **Issuer ID**
4. 在 GitHub 仓库 Settings → Secrets and variables → Actions 添加四个 Secret：
   - `APPLE_TEAM_ID`：Team ID
   - `ASC_KEY_ID`：Key ID
   - `ASC_ISSUER_ID`：Issuer ID
   - `ASC_PRIVATE_KEY_B64`：p8 文件的 Base64。PowerShell 生成：
     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("AuthKey_XXXXXXXXXX.p8"))
     ```
5. 在 GitHub Actions 里手动运行 **iOS** workflow，勾选「上传签名包到 TestFlight」。

## 三、App Store Connect 建 App（你）

1. https://appstoreconnect.apple.com → Apps → `+` → New App：
   - 平台 iOS
   - 名称：`DSH Remote`
   - 主要语言：简体中文（或 English，按需）
   - Bundle ID：`com.dshremote.app`
   - SKU：`dshremote`（任意唯一值）
2. 定价：US$0.99 买断（可随时调整）。可在协议、税务和银行业务里完成付费 App 协议与税务/收款信息，否则无法收款。
3. App 信息（文案见 `docs/app-store-listing.md`）：
   - 副标题、描述、关键词、技术支持 URL、隐私政策 URL
   - 隐私政策 URL：`https://<用户名>.github.io/dsh-remote-ios/privacy.html`
   - 技术支持 URL：`https://<用户名>.github.io/dsh-remote-ios/support.html`
4. App 隐私：选择 **Data Not Collected**。
5. 年龄分级：4+。
6. 截图：6.7 英寸（1290×2796）至少 3 张（会话列表、聊天、审批/提问），可在 CI 跑通后从模拟器或真机截图。
7. 审核备注（App Review Information）：
   - 写明「打开 App 点『先看看演示模式』即可体验全部界面，无需电脑、无需登录。」
   - 隐私政策 URL 同上。
   - 说明 App 只连接用户自己的电脑上运行的 DSH，不提供任何在线账号。
   - 说明 NSAllowsArbitraryLoads 原因：用户自建的局域网/隧道 HTTP 服务。

## 四、提交审核（你）

TestFlight 构建处理完成后，在 App Store Connect 选择该构建，填写出口合规（使用标准加密 → 勾选豁免），提交审核。

## 提示

- 中国区上架需要额外完成工信部 App 备案；如果暂时不想办，可以在 App 的 Availability 里先不选中国大陆。
- 收入结算：App Store Small Business Program（年收入 100 万美元以下佣金 15%）需要在 App Store Connect 里主动申请（账号持有人同意后生效）。
- 所有需要填入 App Store Connect 的文案、隐私政策与支持页都在 `docs/` 里；网址里的 `<用户名>` 在 GitHub 仓库建好后替换成实际用户名。
