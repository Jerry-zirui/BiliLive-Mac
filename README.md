<p align="center">
  <img src="Assets/AppIconSource.jpg" width="116" height="116" alt="BiliLive for macOS App Icon" style="border-radius: 26px;" />
</p>

<h1 align="center">BiliLive for macOS</h1>

<p align="center">
  <strong>纯原生 SwiftUI 打造的 macOS 哔哩哔哩（B站）第三方开播与弹幕助手</strong><br />
  <sub>Native macOS SwiftUI Bilibili Live Streaming &amp; Danmu Assistant for OBS Studio (RTMP / SRT)</sub>
</p>

<p align="center">
  <code>macOS 14+</code> · <code>Apple Silicon (M1–M4)</code> · <code>Swift 6 &amp; SwiftUI</code> · <code>~3.4 MB</code> · <code>Zero Dependencies</code> · <code>GPL-3.0</code>
</p>

<p align="center">
  <img src="Assets/hero_banner.jpg" alt="BiliLive for macOS 视觉展示：开播控制台、RTMP/SRT推流配置与实时弹幕" width="100%" />
</p>

> **TL;DR / 项目简介**
> **BiliLive** 是一款专为 macOS 设计的开源免费哔哩哔哩第三方直播辅助工具。它让你在 Mac 上无需安装哔哩哔哩直播姬，即可一键开播并获取 **RTMP / SRT 推流码** 接入 **OBS Studio**，同时提供 **两级可搜索分区切换**、**实时弹幕监控与发送**、**置顶半透明悬浮弹幕窗** 以及 **macOS 菜单栏开播计时**。全量代码使用 Apple 原生框架从零编写，安装包仅约 **3.4 MB**，**100% 本地直连 B 站接口，零中转、零遥测**。
>
> **English Summary**: *BiliLive for macOS* is a lightweight (~3.4 MB), open-source, pure-native SwiftUI desktop app for streaming on Bilibili without official Live姬 bloat. Fetch RTMP &amp; SRT stream keys for OBS Studio, manage room titles and searchable partitions, monitor/send real-time Danmu (WSS + Zlib/Brotli + Protobuf) in an always-on-top translucent floating overlay, and control live status directly from the macOS Menu Bar.

## 为什么选择 BiliLive？

| 维度 | BiliLive (原生 SwiftUI) | 传统 Python / Electron / WebView 方案 |
| :--- | :--- | :--- |
| **应用体积** | **~3.4 MB**（零第三方运行时） | 120 MB – 200+ MB |
| **系统体验** | 原生 macOS 毛玻璃材质、深浅色自适应、菜单栏常驻 | 跨平台套壳 UI、高内存占用 |
| **推流线路** | **RTMP 主线路 + RTMP 备用 + SRT 低延迟**，默认脱敏防录屏 | 单一展示，缺少隐私保护 |
| **分区切换** | **两级实时搜索 + 最近常用分区一键切换** | 冗长多级下拉菜单 |
| **弹幕体验** | **主窗口 + 置顶半透明悬浮弹幕窗**（支持 SC / 礼物 / 粉丝牌 / 进场） | 仅普通列表窗口 |
| **安全可信** | **全量开源 + GitHub Actions 云端自动构建 + SHA256 校验** | 本地手工打包，难以审计 |

<p align="center">
  <img src="Assets/feature_showcase.jpg" alt="BiliLive 悬浮弹幕窗与 RTMP/SRT 一键复制特性展示" width="100%" />
</p>

## 核心功能一览

- **开播控制台（Live Studio）**：登录后自动同步当前直播间标题、分区、公告与开播状态；内置两级可搜索分区选择器与「最近常用分区」快捷标签；完整支持 B 站开播人脸认证弹窗（错误码 `60024` / `60043`）。
- **OBS 推流无缝对接（RTMP &amp; SRT）**：开播后即刻生成 RTMP 主线路、RTMP 备用线路与 SRT 低延迟线路，默认脱敏防止录屏/推流泄露密钥，一键复制服务器、推流码或完整 URL；检测到本机安装 `/Applications/OBS.app` 时支持一键启动 OBS。
- **原生实时弹幕与置顶悬浮窗**：基于 `URLSessionWebSocketTask` 与系统原生 `Compression`（Zlib + Brotli）及 `INTERACT_WORD_V2` Protobuf 解码，实时呈现普通弹幕、粉丝牌、礼物、醒目留言（SC）和进场/关注提示，支持发送弹幕、断线指数退避重连与**可调透明度的置顶悬浮弹幕窗**。
- **多账号切换与安全退出保护**：原生 `CoreImage` 高清扫码登录，支持多 B 站账号一键切换；菜单栏（MenuBarExtra）实时显示开播时长并支持快捷复制推流码或停播；直播中退出软件时弹出原生确认框，避免在 OBS 停推后忘记关闭 B 站直播间。

## 常见问题（FAQ）

### 1. 如何在 Mac 上不用哔哩哔哩直播姬，直接用 OBS 推流到 B 站？
下载并打开 **BiliLive.app** → 使用手机哔哩哔哩 App 扫码登录 → 设置直播标题与分区 → 点击「开始直播」获取 **RTMP 服务器地址** 与 **推流密钥** → 粘贴到 OBS Studio 的「设置 → 直播 → 服务（自定义）」中即可开始推流。下播时请在 BiliLive 中点击「结束直播」。

### 2. BiliLive 安全吗？会上传或窃取我的 B 站 Cookie 吗？
**不会。** 本项目采用 **100% 本地直连架构**：所有登录、开播与弹幕网络请求均直接发往 B 站官方接口，不经过任何第三方服务器，不含任何数据统计或遥测代码；应用也不申请录屏、辅助功能、麦克风、相册或全盘访问权限。所有预编译安装包均由 GitHub Actions 官方 macOS Runner 从本仓库公开源码直接编译生成并附带 `SHA256SUMS.txt` 校验。

### 3. 首次打开提示“无法验证开发者”或“已损坏”怎么办？
目前项目尚未购买 Apple Developer 开发者账号（\$99/年）进行公证签名。请在 Finder 中**右键点击 `BiliLive.app` → 打开**，或在终端执行以下命令解除隔离属性：
```bash
xattr -dr com.apple.quarantine /Applications/BiliLive.app
```

### 4. 支持哪些 macOS 版本和芯片？
支持 **macOS 14 (Sonoma) 及以上版本**（已实测兼容 macOS 15 / macOS 26），原生编译支持 **Apple Silicon（M1 / M2 / M3 / M4）**，Intel Mac 也可通过下方本地脚本一键编译。

## 下载与本地构建

- **直接下载**：前往本仓库右侧 **Releases** 下载最新版 `BiliLive-*-macos-arm64.dmg`，将 `BiliLive.app` 拖入「应用程序」即可使用。
- **本地源码编译**（仅需 macOS 14+ 与 Xcode Command Line Tools）：
```bash
git clone git@github.com:Jerry-zirui/BiliLive-Mac.git
cd BiliLive-Mac
chmod +x scripts/build_app.sh
./scripts/build_app.sh
open dist/BiliLive.app
```

## 支持与赞赏

如果 **BiliLive** 帮你省去了折腾直播姬的时间、让你的 Mac 直播体验更清爽顺手，欢迎右上角点一个 **Star** 支持一下！

- **当前赞赏目标**：众筹 **Apple Developer 开发者账号年费（\$99/年）**，达成后将第一时间升级为**苹果官方公证签名版**，彻底告别首次打开的安全弹窗。
- 欢迎通过仓库顶部的 **Sponsor** 按钮或后续补充的微信 / 支付宝赞赏码请作者喝杯咖啡。

## 致谢与声明

- 接口协议流程参考了开源项目 `ChaceQC/bilibili_live_stream_code`，本项目全部客户端代码、架构与界面均基于 SwiftUI 原生从零独立实现。
- 本项目基于 **GPL-3.0** 协议开源，仅供个人学习与技术交流使用，与哔哩哔哩官方无任何关联；请遵守平台直播规范，任何不当使用造成的后果由使用者自行承担。
