<p align="center">
  <img src="Assets/AppIconSource.jpg" width="128" height="128" alt="BiliLive Icon" style="border-radius: 28px;" />
</p>

<h1 align="center">BiliLive for macOS</h1>

<p align="center">
  专为 macOS 打造的纯原生 SwiftUI 哔哩哔哩第三方开播与弹幕助手<br />
  <strong>约 3 MB 极简体积 · 零第三方依赖 · 100% 本地直连 · 置顶悬浮弹幕窗</strong>
</p>

## 为什么做这个工具？

macOS 端一直缺少一款好看、轻量、顺手的 B 站第三方推流助手。现有方案大多基于 Python + PyInstaller 或 Electron 封装，体积动辄上百 MB，界面简陋且缺少原生 macOS 交互体验。

**BiliLive** 完全使用 Apple 原生框架（SwiftUI、AppKit、CryptoKit、Compression、CoreImage、URLSessionWebSocketTask）从零编写：

| 特性 | BiliLive (原生 SwiftUI) | 传统 Python / WebView 封装 |
| :--- | :--- | :--- |
| 应用体积 | **~3.4 MB** | 120 MB – 200+ MB |
| 运行时依赖 | **零外部依赖** | 内嵌 Python / Qt / Chromium |
| macOS 原生体验 | 毛玻璃材质、深浅色自适应、菜单栏计时 | 跨平台套壳界面 |
| 分区选择 | **两级实时搜索 + 最近常用快捷切换** | 传统多级下拉 |
| 弹幕监控 | **主窗口 + 置顶半透明悬浮弹幕窗** | 仅主窗口 |
| 安全可审计 | **全开源 + GitHub Actions 云端自动构建** | 多数本地打包 |

## 核心功能

- **开播控制台**：自动同步房间标题、分区、公告与开播状态；支持两级可搜索分区选择器与「最近常用分区」快捷标签；原生弹窗支持开播人脸认证（`60024` / `60043`）。
- **RTMP / SRT 推流配置**：支持 RTMP 主线路、RTMP 备用线路与 SRT 低延迟线路，默认脱敏防录屏泄露，一键复制服务器 / 推流码 / 完整地址；检测到本机安装 OBS 时支持一键启动。
- **实时弹幕与悬浮窗**：原生 WSS 弹幕接收（支持 Zlib + Brotli 解压与 `INTERACT_WORD_V2` Protobuf 解码），展示弹幕、粉丝牌、礼物、醒目留言（SC）及进场/关注提示，支持直接发送弹幕与断线指数退避重连；内置可调透明度的**置顶悬浮弹幕窗**。
- **多账号与安全退出**：原生 CoreImage 扫码登录，支持多账号一键切换；菜单栏常驻显示开播计时与快捷停播；直播中退出应用时自动弹出确认提醒，避免在 OBS 停推后忘记关闭 B 站直播间。

## 安全与隐私说明

- **100% 本地直连**：所有登录、开播与弹幕请求均从本机直接发往 B 站官方接口，**不经过任何第三方中转服务器，无任何遥测或统计埋点**。
- **最小权限**：仅使用基础出站网络，不申请录屏、辅助功能、麦克风、相册或全盘访问权限。
- **可复现构建**：Releases 中的 `.dmg` / `.zip` 均由 GitHub Actions 官方 macOS Runner 直接从本仓库源码自动编译并附带 `SHA256SUMS.txt` 校验。

## 安装与自行构建

### 方式一：下载预编译版本

前往本仓库右侧 **Releases** 下载最新版 `BiliLive-*-macos-arm64.dmg`，将 `BiliLive.app` 拖入「应用程序」即可。

> **首次打开提示**：由于目前尚未购买 Apple Developer 开发者账号（\$99/年）进行公证签名，首次打开若提示“无法验证开发者”，请在 Finder 中**右键点击 `BiliLive.app` → 打开**，或在终端执行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/BiliLive.app
> ```

### 方式二：本地源码编译（仅需 macOS 14+ 与 Xcode Command Line Tools）

```bash
git clone git@github.com:Jerry-zirui/BiliLive-Mac.git
cd BiliLive-Mac
chmod +x scripts/build_app.sh
./scripts/build_app.sh
open dist/BiliLive.app
```

## 支持与赞赏

如果这个小工具帮你省去了折腾直播姬的时间、让你的 Mac 直播体验更顺手，欢迎点个 **Star**，或者请作者喝杯咖啡：

- **当前目标**：众筹 Apple Developer 开发者账号年费（\$99/年），达成后将第一时间升级为**苹果官方公证签名版**，彻底告别首次打开的安全提示！
- 你可以在这里放入你的 **微信赞赏码 / 支付宝收款码** 图片（例如 `Assets/sponsor_wechat.png`）或爱发电主页链接。

## 致谢与声明

- 接口流程参考了开源项目 `ChaceQC/bilibili_live_stream_code`，本项目所有客户端代码与界面均基于 SwiftUI 原生从零实现。
- 本项目仅供个人学习与技术交流使用，与哔哩哔哩官方无任何关联；请遵守平台直播规范，任何不当使用造成的后果由使用者自行承担。
