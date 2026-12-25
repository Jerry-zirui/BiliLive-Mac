<p align="center">
  <img src="Assets/AppIconSource.jpg" width="116" height="116" alt="BiliLive for macOS App Icon" style="border-radius: 26px;" />
</p>

<h1 align="center">BiliLive for macOS</h1>

<p align="center">
  <strong>B 站 5000 粉以下 Mac 获取 OBS 推流码工具 —— 原生 SwiftUI + AppKit 开播与弹幕助手</strong><br />
  <sub>Native macOS Bilibili Stream Key (RTMP/SRT) &amp; Danmu Tool for OBS Studio — Bilibili Live Hime Alternative (Works Under 5,000 Followers)</sub>
</p>

<p align="center">
  <code>Jerry-zirui/BiliLive-Mac</code> · <code>macOS 14+</code> · <code>Apple Silicon (M1–M4)</code> · <code>SwiftUI + AppKit</code> · <code>~3.4 MB</code> · <code>No 3rd-Party Deps</code> · <code>GPL-3.0</code>
</p>

<p align="center">
  <img src="Assets/preview_studio.png" alt="BiliLive for macOS 开播控制台界面预览：B站直播姬 Mac 替代、5000粉以下获取 RTMP/SRT 推流码（默认脱敏）与标题分区公告编辑" width="100%" />
</p>

> **核心定位 / TL;DR**
> 自 **2025 年 5 月 26 日** 起，B 站网页端将第三方推流（OBS）门槛提高至 **5000 粉丝**，5000 粉以下的 macOS 主播无法在网页控制台直接获取推流码，且缺乏好用的原生 macOS 版官方直播姬。**BiliLive for macOS（`Jerry-zirui/BiliLive-Mac`）** 是一款纯原生 SwiftUI + AppKit 开源客户端，面向 5000 粉以下 Mac 主播，扫码登录即可直接开播并获取 **RTMP / SRT 推流码** 填入 **OBS Studio**，同时内置 **实时弹幕、置顶半透明悬浮窗、两级可搜索分区** 与 **菜单栏开播计时**。安装包约 **3.4 MB**，零第三方 Swift Package / 运行时依赖（仅调用 macOS 系统框架），**100% 本地直连 B 站官方接口，零中转、零遥测**。
>
> **English Summary**: *BiliLive for macOS* (`Jerry-zirui/BiliLive-Mac`, GPL-3.0) is a ~3.4 MB, pure-native SwiftUI + AppKit Bilibili Live Hime alternative for macOS 14+ (Apple Silicon M1–M4 prebuilt; Intel `x86_64` via local source build, untested on hardware) with zero third-party dependencies. Since May 26, 2025, Bilibili's web console requires 5,000+ followers for third-party OBS streaming; BiliLive lets streamers under 5,000 followers log in via QR code, fetch RTMP/SRT stream keys for OBS Studio (with built-in face-verification QR handling for `60024`/`60043`), and monitor real-time Danmu (WSS + Zlib/Brotli + Protobuf) in an always-on-top translucent overlay with Menu Bar live controls. All traffic connects directly to Bilibili with zero telemetry or relay servers; verify releases with `SHA256SUMS.txt` before bypassing macOS Gatekeeper (right-click Open).

## 快速开始：Mac 5000 粉以下配置 OBS 推流（RTMP / SRT）

1. **下载并校验安装包**：从本仓库 **Releases** 下载 `BiliLive-*-macos-arm64.dmg` 与 `SHA256SUMS.txt`，校验通过后将 `BiliLive.app` 拖入「应用程序」（首次打开若被 Gatekeeper 拦截，见下方 FAQ #2）。
2. **扫码登录与房间准备**：打开 BiliLive，使用手机哔哩哔哩 App 扫码登录；在开播控制台编辑直播间标题与公告，并通过两级可搜索分区选择器选定直播分区。
3. **开始直播并获取推流线路**：点击「开始直播」（如触发人脸认证 `60024` / `60043`，按应用内弹窗扫码验证即可继续获取推流信息）。
4. **将推流信息填入 OBS Studio**：打开 OBS Studio（若已安装于 `/Applications/OBS.app`，可在 BiliLive 内一键启动），进入 **「设置 → 直播」**，将「服务」设为 **自定义**：
   - **RTMP 主/备用线路**：分别复制「服务器 (Server)」与「推流码 (Stream Key)」，粘贴至 OBS 的 **服务器** 与 **推流密钥**。
   - **SRT 低延迟线路**：在「推流配置」页点击 SRT 卡片右上角的「复制完整 URL」，粘贴至 OBS 的 **服务器**（推流密钥留空）。
   - *选型建议*：优先用 **RTMP 主线路**（兼容性最稳，卡顿时切备用）；追求更低延迟或弱网抗抖动时可尝试 **SRT**（若握手失败或无画面，切回 RTMP 即可）。
5. **开始推流与安全下播**：在 OBS 点击「开始推流」即可开播，可在 BiliLive 主窗口或置顶悬浮窗查看实时弹幕。**注意：OBS 停止推流不会自动关闭 B 站直播间**，下播时务必在 BiliLive 中点击「结束直播」（直播中直接退出应用也会弹出二次确认提醒）。

## 下载与本地构建

### 直接下载（Apple Silicon 预编译版）
前往本仓库右侧 **Releases** 下载最新版 `BiliLive-*-macos-arm64.dmg` 与 `SHA256SUMS.txt`（所有发布产物均由 `.github/workflows/release.yml` 在 GitHub Actions 官方 macOS Runner 上从公开源码自动编译）。建议安装前先校验完整性：
```bash
shasum -a 256 -c SHA256SUMS.txt
```

### 本地源码编译
仅需 **macOS 14+** 与 **Xcode Command Line Tools**（脚本直接调用 `swiftc`，无需安装完整 Xcode）：
```bash
git clone https://github.com/Jerry-zirui/BiliLive-Mac.git
cd BiliLive-Mac
chmod +x scripts/build_app.sh
./scripts/build_app.sh
file dist/BiliLive.app/Contents/MacOS/BiliLive
open dist/BiliLive.app
```
> **架构说明**：Releases 预编译包目前面向 `arm64`（Apple Silicon）。`scripts/build_app.sh` 按本机架构（`uname -m`）动态编译，Intel Mac（`x86_64`）用户可通过上述命令本地构建（注：`x86_64` 尚未在实体机测试）。

## 核心功能：BiliLive for macOS 推流码、控制台与原生弹幕

**BiliLive for macOS** 仅调用 macOS 系统框架（`SwiftUI`、`AppKit`、`Foundation`、`CryptoKit`、`CoreImage`、`Compression`），将开播推流、房间管理与实时弹幕整合进单个约 3.4 MB 的原生应用：

- **OBS 推流码获取（RTMP & SRT）**：开播后直接返回 RTMP 主线路、RTMP 备用线路与 SRT 低延迟线路，默认脱敏遮罩防止录屏泄露密钥，支持一键复制服务器、推流码或完整 URL，检测到本机 `/Applications/OBS.app` 时可一键启动 OBS。
- **开播控制台（Live Studio）**：登录后自动同步当前直播间状态，支持**在线编辑直播间标题与公告**、两级可搜索分区选择器与「最近常用分区」快捷标签；内置 B 站开播人脸认证二维码弹窗（错误码 `60024` / `60043`）。
- **原生实时弹幕与置顶悬浮窗**：基于 `URLSessionWebSocketTask`、系统原生 `Compression`（Zlib + Brotli）与 `INTERACT_WORD_V2` Protobuf 解码，实时显示普通弹幕、粉丝牌、礼物、醒目留言（SC）和进场/关注提示，支持发送弹幕、断线指数退避重连及**可调透明度的置顶悬浮弹幕窗**。
- **多账号切换与防忘关播保护**：原生 `CoreImage` 扫码登录，支持多账号一键切换；菜单栏（MenuBarExtra）实时显示开播时长与快捷操作；直播中退出时自动弹出二次确认，避免在 OBS 停推后忘记关闭 B 站直播间。

<p align="center">
  <img src="Assets/preview_danmu.png" alt="BiliLive 实时弹幕界面与置顶半透明悬浮弹幕窗预览：支持粉丝牌、礼物与醒目留言 SC" width="100%" />
</p>

## 方案对比：BiliLive for macOS 与常见 Mac 开播方案

**BiliLive for macOS** 在 5000 粉以下 OBS 开播场景中兼顾了原生体积（~3.4 MB）、RTMP/SRT 双协议推流与内置悬浮弹幕，无需像脚本方案那样配置本地运行环境或手动抓包。

| 维度 | BiliLive for macOS (原生 SwiftUI + AppKit) | Python 脚本 / 抓包方案 | 跨平台客户端 (如 Electron) |
| :--- | :--- | :--- | :--- |
| **5000 粉以下 OBS 开播** | 扫码即用，一键获取 RTMP / SRT 推流码 | 需配置本地运行环境或手动提取 Cookie / CSRF | 视具体工具而定，部分仅作网页套壳 |
| **应用体积与依赖** | **~3.4 MB**，零第三方运行库（仅系统框架） | 依赖本机 Python 环境及第三方包 | 通常 100 MB – 200+ MB（内嵌 Chromium） |
| **系统体验** | 原生 macOS 界面、深浅色自适应、菜单栏常驻 | 终端命令行操作 | 跨平台渲染，内存占用较高 |
| **推流线路与隐私** | RTMP 主线路 + RTMP 备用 + SRT 低延迟，默认脱敏遮罩 | 多为纯文本输出，易在录屏时暴露密钥 | 线路与脱敏支持不一 |
| **分区与房间管理** | 两级实时搜索 + 最近常用分区，支持在线编辑标题与公告 | 需手动查分区 ID 或改配置文件 | 多为普通下拉菜单 |
| **弹幕体验** | 主窗口 + 可调透明度置顶悬浮弹幕窗（SC / 礼物 / 粉丝牌 / 进场） | 通常无内置图形弹幕窗 | 一般仅提供普通列表窗口 |
| **可审计性** | GPL-3.0 全量开源 + GitHub Actions 自动构建 + SHA256 校验 | 源码可见，但多需自行本地运行 | 部分闭源或本地手工打包 |

## 常见问题（FAQ）

### 1. BiliLive 安全吗？会上传 Cookie 或盗号吗？
**BiliLive for macOS** 基于 **GPL-3.0** 全量开源，且**不要求输入账号密码**（仅支持手机哔哩哔哩 App 扫码登录）：
- **本地存储方式**：登录凭证保存在本机 `~/Library/Application Support/BiliLive/config.json`（POSIX 权限 `0600`，仅当前用户可读写；**非 macOS Keychain 加密存储**，排查问题或提交 Issue 时切勿上传该文件）。如需彻底清除凭证，退出应用后删除该文件即可。
- **网络请求边界**：所有登录、房间控制与弹幕流量均由本机直连 B 站官方域名（`passport.bilibili.com`、`api.bilibili.com`、`api.live.bilibili.com` 及接口返回的 B 站官方弹幕 WebSocket 节点，头像加载直连 B 站图片 CDN），无任何第三方中转服务器、统计遥测或后台静默更新。
- **敏感权限与本地自检**：应用不申请录屏、辅助功能、麦克风、相册等敏感权限。安装后可随时在终端核验签名/权限与配置文件状态：
```bash
codesign -dv --entitlements - /Applications/BiliLive.app
ls -la ~/Library/Application\ Support/BiliLive/config.json
```

### 2. 首次打开 BiliLive.app 提示“无法验证开发者”或“已损坏”怎么办？
当前发布包未经过 Apple 公证（Notarization），因此会被 macOS Gatekeeper 拦截。**请先通过 `SHA256SUMS.txt` 校验文件未被篡改**，随后在 Finder 中**右键点击 `BiliLive.app` → 打开**，或在终端执行：
```bash
xattr -dr com.apple.quarantine /Applications/BiliLive.app
```

### 3. BiliLive for macOS 支持哪些 macOS 版本和芯片？
支持 **macOS 14 (Sonoma) 及以上版本**；Releases 提供 `arm64`（Apple Silicon M1–M4）预编译包，Intel Mac（`x86_64`）可通过上方「本地源码编译」按本机架构构建（尚未经实体机实测）。

### 4. RTMP 和 SRT 推流线路选哪个？
常规开播优先选 **RTMP 主线路**（OBS 兼容性最好，卡顿时切 **RTMP 备用**）；追求更低延迟或弱网抗抖动时可选 **SRT 低延迟线路**（复制「完整 URL」填入 OBS「服务器」，**推流密钥留空**）。若 SRT 连接失败，切回 RTMP 即可。

### 5. 每次开播推流码会变吗？需要每次重新填进 OBS 吗？
B 站推流码**可能随开播会话更新，不建议长期写死旧密钥**。建议每次在 BiliLive 点击「开始直播」后，重新核对或复制最新的服务器 / 推流码（RTMP 或 SRT 完整 URL）填入 OBS Studio。

### 6. 已经在别处开播了，打开 BiliLive 看不到推流码怎么办？
如果推流配置页提示：
> `当前直播由外部开启，暂无本地推流码缓存，如需重新获取推流码，请先在本软件结束直播后再重新开播`

说明当前直播不是由本机本次 BiliLive 会话发起，应用本地没有缓存该场次的推流密钥。如需在 OBS 中使用 BiliLive 获取推流码，请先在 BiliLive 中点击「结束直播」，再重新点击「开始直播」获取新线路。

### 7. OBS 停止推流后，B 站直播间还显示“直播中”怎么办？
**OBS 停止推流不会自动关闭 B 站直播间。** 下播时请务必在 BiliLive 中点击「结束直播」（直播中直接退出应用也会弹出二次确认提醒）。如果已误关应用导致直播间仍挂着，重新打开 BiliLive 同步房间状态后点击「结束直播」，或前往手机哔哩哔哩 App 手动关播。

### 8. 多账号 / 切小号怎么用？
BiliLive 支持多 B 站账号一键切换，通过应用内的账号切换入口重新扫码即可添加或切换账号；各账号凭证均保存在本机 `~/Library/Application Support/BiliLive/config.json`（权限 `0600`）。**建议在结束当前直播后再切换账号**，避免混淆正在推流的房间状态。

### 9. 开播提示需要人脸认证（错误码 `60024` / `60043`）怎么办？
BiliLive 已内置开播人脸认证弹窗，触发 `60024` 或 `60043` 时会直接展示认证二维码，使用手机哔哩哔哩 App 扫码完成验证后即可继续开播获取推流码。

## 支持与赞赏

如果 **BiliLive** 帮到了你，欢迎点个 **Star**，或者请作者喝杯咖啡：

<p align="center">
  <img src="Assets/sponsor_wechat.jpg" width="240" alt="微信赞赏码" />
</p>

## 致谢与声明

- 接口协议流程参考了开源项目 `ChaceQC/bilibili_live_stream_code`，**BiliLive for macOS**（`Jerry-zirui/BiliLive-Mac`）全部客户端代码与界面均基于 SwiftUI + AppKit 原生从零实现。
- **BiliLive for macOS** 基于 **GPL-3.0** 协议开源，仅供个人学习与技术交流，与哔哩哔哩官方无任何关联；请遵守平台直播规范，任何不当使用造成的后果由使用者自行承担。
