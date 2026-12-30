# 大江东处理中心 · iOS 未签名 IPA 出包工程

把现有的单文件网页 `company-issue-workflow.html` 包成 iOS App（WKWebView 壳），
在 GitHub Actions 的免费 macOS 机器上编译并输出 **未签名 IPA**，下载后用自己的证书（企业签 / 自签工具）签名安装。

- App 显示名：大江东处理中心
- 默认 Bundle ID：`com.dajiangdong.issueflow`（出包时可改）
- 最低系统：iOS 14.0，仅 iPhone、竖屏
- 页面完全内置（`Resources/www/index.html`），**离线可用**，不需要服务器
- 应用图标由现有中国邮政矢量标志生成（1024×1024）

---

## 一、怎么出包（GitHub Actions，无需 Mac）

1. 在 GitHub 新建一个**空仓库**（Private 也可以；免费账号每月有 2000 分钟 macOS 额度，单次出包约 3–6 分钟）。
2. 把本目录 `dajiangdong-ios/` 里的**全部内容**推到仓库根目录（注意 `.github` 是隐藏目录，别漏）：

   ```bash
   cd dajiangdong-ios
   git init
   git add -A
   git commit -m "init ios wrapper"
   git branch -M main
   git remote add origin https://github.com/<你的账号>/<仓库名>.git
   git push -u origin main
   ```

   或在 GitHub 网页仓库页选择 **Add file → Upload files**，把本目录里的 `Sources`、`Resources`、`scripts`、`project.yml`、`README.md`、`.gitignore` 拖进去，`.github/workflows/ios-unsigned-ipa.yml` 需要单独建（网页上传不支持隐藏目录时，用 **Add file → Create new file**，文件名填 `.github/workflows/ios-unsigned-ipa.yml`，内容照抄）。
3. 打开仓库 **Actions** 页 → 左侧「打包 iOS 未签名 IPA」→ **Run workflow**。
   - 需要换 Bundle ID 时在 `bundle_id` 里填，如 `com.yourcompany.djd`；
   - 桌面显示名默认「大江东处理中心」，可改 `display_name`。
4. 等 3–6 分钟变绿 → 点进这次运行 → 页面底部 **Artifacts** → 下载 `DaJiangDong-unsigned-ipa`（zip，解压得 `DaJiangDong-unsigned.ipa`）。

> 首次运行如果 Actions 是禁用状态，按页面提示点一次 Enable workflows。

## 二、有 Mac 时本地出包

```bash
brew install xcodegen          # 只需一次
bash scripts/build_ipa.sh      # 产物：build/DaJiangDong-unsigned.ipa
# 需要改 Bundle ID：
BUNDLE_ID=com.yourcompany.djd bash scripts/build_ipa.sh
```

脚本做的事：`xcodegen generate` → `xcodebuild`（Release / iphoneos / 全部签名关闭）→ 去掉 `_CodeSignature` → `Payload/` 压成 `.ipa`。

## 三、签名安装

未签名 IPA 不能直接装，需要用你的证书重签：

- **企业证书（In-House）**：用企业证书 + 对应描述文件重签，`Bundle ID` 必须和描述文件里的 App ID 一致（不一致就重新出包或改描述文件），安装后无需信任设备列表，适合厂内分发。
- **自签工具**（轻松签 / 爱思助手 / Sideloadly / AltStore 等）：把 IPA 拖进去，选证书签名安装即可。
- 免费 Apple ID 自签只有 7 天有效期，到期重签；企业证书到期也要重签，否则闪退。

## 四、常见修改

| 想改什么 | 改哪里 |
|---|---|
| 页面功能 / 内容 | 替换 `Resources/www/index.html`（就是 `company-issue-workflow.html` 的副本），然后重新出包 |
| Bundle ID | 出包时填 `bundle_id` 输入框，或改 `project.yml` 里的 `PRODUCT_BUNDLE_IDENTIFIER` |
| 桌面显示名 | 出包时填 `display_name`，或改 `Resources/Info.plist` 的 `CFBundleDisplayName` |
| 版本号 | `project.yml` 的 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` |
| 应用图标 | 替换 `Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`（1024×1024 不透明 PNG） |

## 五、壳做了什么

- `Sources/WebViewController.swift`：全屏 `WKWebView`，通过 `app://localhost/index.html` 加载内置页面，禁用双指缩放与回弹，跟随页面深浅主题切换状态栏文字颜色和底色。
- `Sources/AppSchemeHandler.swift`：自定义 scheme 处理器，把 `www/` 目录以内置资源返回给 WebView；用自定义 scheme 而不是 `file://`，`localStorage` 才能稳定持久化（事项、账号、通知都存在 App 沙盒里）。
- `Sources/SceneDelegate.swift` / `AppDelegate.swift`：标准窗口与场景入口。
- 页面里的 `<input type="file">` 由系统弹出「拍照 / 相册 / 选取文件」，`Info.plist` 已配好相机与相册用途说明。

## 六、必须知道的限制

- 这是**纯前端演示版**的壳：数据存在各自手机的 WebView 存储里，**多台手机之间不共享**，卸载重装或更换 Bundle ID 会丢数据；真实多人协同仍需先接后端（数据库、短信验证码、图片存储），之后只需把 `Resources/www/index.html` 换成连后端的版本重新出包即可。
- 企业证书只限本企业员工内部使用，证书被吊销则已安装的 App 会闪退，需要重新签名分发。
