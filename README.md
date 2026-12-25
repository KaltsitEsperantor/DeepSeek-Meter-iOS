# DeepSeek Meter for iOS

DeepSeek Token / 费用监控 App 的 iOS 版本，从 Android 版
[DeepSeek-Meter](https://github.com/KaltsitEsperantor/DeepSeek-Meter)（Kotlin + Jetpack Compose）
逐页移植而来。使用 SwiftUI 实现，保持与 Android 版一致的平面卡片风格（无多余动效、无阴影卡片），
不依赖任何第三方库。

## 环境要求

- macOS + Xcode（已在 Xcode 26.5 上验证编译）
- 最低系统版本：**iOS 15.0**（支持 iPhone 6s / SE 第一代及之后、iPad Air 2 及之后的设备）
- 首次运行前需要安装 Xcode 的 iOS 平台组件（Xcode → Settings → Components，或
  `xcodebuild -downloadPlatform iOS`）

## 打开与运行

1. 用 Xcode 打开 `DeepSeekMeter.xcodeproj`
2. 在 Target `DeepSeekMeter` → Signing & Capabilities 中选择自己的 Team（模拟器可跳过）
3. 选择模拟器或真机运行（⌘R）

命令行构建（模拟器或真机需已安装 iOS 平台组件）：

```bash
xcodebuild -project DeepSeekMeter.xcodeproj -scheme DeepSeekMeter \
  -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

Bundle ID：`com.deepseek.meter`，版本：`1.4.4 (8)`，与 Android 版保持一致。

## 功能对照

| 模块 | iOS 实现 |
| --- | --- |
| 登录 | `WKWebView` 打开 `https://platform.deepseek.com/sign_in`，注入与 Android 相同的 `localStorage["userToken"]` 钩子脚本，仅接受 `deepseek.com` 域名回调 |
| 概览 | 服务异常提示条、错误卡片、余额主卡片（双环图 + 图例 + 多币种）、今日/本月统计、Token 用量趋势、消费金额趋势（按 API Key / 模型 / API Key × 模型堆叠）、最后更新时间 |
| 模型 | 单条粗线消费分布、GitHub 风格年度消费热力图、按模型聚合的卡片列表 |
| 状态 | FlashDuty 官方状态接口：整体状态、组件与 90 天可用性、当前事件、最近事件，60 秒轮询 |
| 设置 | 3 组 12 项（3 / 5 / 4）：语言、自动刷新、字体大小、自定义字体、环形图颜色、今日消费预警、低余额提醒、通知权限、登录与安全、检查更新、GitHub 仓库、关于应用 |
| 多语言 | 中文 / English / Русский / 日本語 / 한국어 / Deutsch / Italiano / Español，与 Android 版文案一致（系统相关文案已适配 iOS） |
| 外观 | 浅色 / 深色模式跟随系统，配色与 Android 版 `Theme.kt` 相同 |
| 字体 | 90% / 100% / 115% / 130% 全局字号；支持导入 TTF / OTF / TTC 作为全局自定义字体（CoreText 注册） |
| 充值 | 全屏 `WKWebView` 打开官方 `https://platform.deepseek.com/top_up`，与登录共用 Cookie / localStorage 会话 |
| 通知 | 本地通知：今日消费阈值（同一自然日 + 阈值去重）、低余额提醒（进入/离开状态去重）；前台同样显示横幅 |
| 后台刷新 | `BGAppRefreshTask`（标识符 `com.deepseek.meter.refresh`），最短间隔 15 分钟，实际执行时机由 iOS 决定 |
| 安全检查更新 | 启动时与手动检查 GitHub Releases 最新版本；发现新版本时弹窗提示 |

### 与 Android 版的差异

- **会话存储**：使用 iOS Keychain（系统加密，`AfterFirstUnlockThisDeviceOnly`）替代 Android Keystore + DataStore 的 AES-GCM 方案，同样不保存明文 Token、不输出请求头日志。
- **应用内更新**：iOS 无法像 Android 那样在应用内下载并安装 APK，检测到新版本后点击「立即更新」会打开 GitHub Release 页面；其余检查逻辑（tag 比较、忽略 draft / prerelease）与 Android 版一致。
- **后台刷新**：由 iOS 的 `BGAppRefreshTask` 调度，频率与执行时机由系统决定，最低约 15 分钟一次。

## 数据来源与统计规则

与 Android 版完全相同：

- 接口：`GET /api/v0/users/get_user_summary`、`/api/v0/usage/by_api_key/amount`、`/api/v0/usage/by_api_key/cost`，使用 `Authorization: Bearer <session>`。
- 剩余余额 = `normal_wallets` + `bonus_wallets`；已使用 = `total_costs.amount`；总额度 = 剩余 + 已使用。
- 今日 / 本月费用按设备当前时区聚合官方 cost 接口。
- 输入 Token = Cache Hit + Cache Miss；输出 Token = `RESPONSE_TOKEN`；总 Token = 输入 + 输出。
- 模型统计按官方返回的 `model` 动态聚合，按主币种费用、Token 用量排序。
- 趋势图横轴为当前月份每一天；消费金额趋势支持按 API Key、模型、API Key × 模型堆叠查看。
- 年度热力图按月份分批（每批最多 4 个月）拉取当年官方 cost 数据。

## 目录结构

```
DeepSeekMeter.xcodeproj/        Xcode 工程（使用文件夹同步分组，新增 Swift 文件会自动加入 Target）
Config/Info.plist               Info.plist（后台刷新标识符、方向、版本占位等）
DeepSeekMeter/
  App/                          App 入口、AppDelegate（通知代理 + BGTask 注册）、AppState（状态与业务调度）
  Data/                         Models、DeepSeekAPI、DashboardRepository、StatusRepository、
                                UpdateChecker、TokenStore（Keychain）、SettingsStore（UserDefaults）、
                                NotificationCoordinator、BackgroundRefresh
  Localization/L10n.swift       8 种语言文案（由 Android Localization.kt 生成并适配 iOS）
  Theme/Theme.swift             配色、全局字号 / 自定义字体环境、字体注册
  UI/                           RootView、LoginScreen、OverviewScreen、ModelsScreen、StatusScreen、SettingsScreen
  UI/Components/                Common（卡片/按钮/输入框/下拉等）、Charts（环形图/趋势图/热力图）、WebView
  Assets.xcassets               应用图标（由 Android 图标转换）与强调色
```

## 安全

- Session 仅保存在 iOS Keychain 中，不写入 UserDefaults、文件或日志。
- 所有网络请求均使用 HTTPS；WebView 仅允许 `http` / `https` 导航。
- `WKWebView` 仅向 `platform.deepseek.com` 及 `*.deepseek.com` 域名上报读取到的 Token。
- 应用未开启 `allowBackup` 等明文导出能力；未使用第三方 SDK。
