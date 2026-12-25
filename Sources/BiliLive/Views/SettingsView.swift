import SwiftUI

struct SettingsView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("账号与设置")
                    .font(.system(size: 22, weight: .bold))

                accountsCard
                preferencesCard
                aboutCard
            }
            .padding(24)
        }
    }

    // MARK: - Multi-Account Management
    private var accountsCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("已登录账号")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button {
                        vm.startQRLogin()
                    } label: {
                        Label("添加账号", systemImage: "plus")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BiliTheme.pink)
                    .controlSize(.small)
                }

                if vm.sortedAccounts.isEmpty {
                    Text("当前没有已登录的 B 站账号，点击右上角「添加账号」扫码登录。")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    VStack(spacing: 10) {
                        ForEach(vm.sortedAccounts) { acc in
                            let isCurrent = acc.uid == vm.currentAccount?.uid
                            HStack(spacing: 12) {
                                AvatarView(urlString: acc.face, size: 38)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(acc.uname)
                                            .font(.system(size: 13.5, weight: .semibold))
                                        Text("LV\(acc.level)")
                                            .font(.system(size: 10, weight: .bold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(Capsule().fill(BiliTheme.pink.opacity(0.16)))
                                            .foregroundStyle(BiliTheme.pink)
                                        if isCurrent {
                                            Text("当前使用")
                                                .font(.system(size: 10.5, weight: .semibold))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(Capsule().fill(Color.green.opacity(0.16)))
                                                .foregroundStyle(.green)
                                        }
                                    }

                                    Text("UID \(acc.uid) · 房间号 \(acc.roomId) · 粉丝 \(acc.follower)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if !isCurrent {
                                    Button("切换") {
                                        vm.switchAccount(to: acc.uid)
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }

                                Button(role: .destructive) {
                                    vm.logoutAccount(uid: acc.uid)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .help("移除该账号登录凭证")
                            }
                            .padding(10)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(isCurrent ? BiliTheme.pink.opacity(0.06) : Color.primary.opacity(0.03))
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Preferences
    private var preferencesCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("偏好设置")
                    .font(.system(size: 15, weight: .semibold))

                Toggle(isOn: Binding(
                    get: { vm.config.confirmStopOnQuit },
                    set: { vm.config.confirmStopOnQuit = $0; vm.saveConfig() }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("退出软件时提醒结束直播")
                            .font(.system(size: 13, weight: .medium))
                        Text("防止在 OBS 停推后忘记关闭 B 站直播间，或误操作中断直播")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Divider().opacity(0.5)

                Toggle(isOn: Binding(
                    get: { vm.config.maskStreamKeysByDefault },
                    set: {
                        vm.config.maskStreamKeysByDefault = $0
                        vm.revealStreamKeys = !$0
                        vm.saveConfig()
                    }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("默认隐藏推流密钥（防录屏泄露）")
                            .font(.system(size: 13, weight: .medium))
                        Text("开启后推流码默认脱敏显示，仍可直接一键复制")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Divider().opacity(0.5)

                Toggle(isOn: Binding(
                    get: { vm.config.autoConnectDanmu },
                    set: { vm.config.autoConnectDanmu = $0; vm.saveConfig() }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启动及登录后自动连接弹幕服务器")
                            .font(.system(size: 13, weight: .medium))
                        Text("自动建立原生 WSS 弹幕连接，支持断线指数退避重连")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Divider().opacity(0.5)

                Toggle(isOn: Binding(
                    get: { vm.config.showEnterMessages },
                    set: { vm.config.showEnterMessages = $0; vm.saveConfig() }
                )) {
                    Text("在全部消息流中显示观众进场 / 关注 / 分享提示")
                        .font(.system(size: 13, weight: .medium))
                }
            }
        }
    }

    // MARK: - About & Support
    private var aboutCard: some View {
        StudioCard(padding: 16) {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles.tv.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(BiliTheme.pinkGradient)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("BiliLive for macOS")
                            .font(.system(size: 14, weight: .bold))
                        Text("纯原生 SwiftUI 构建的哔哩哔哩第三方推流与弹幕助手 · 零依赖 · 低内存占用")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("v1.0.0")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }

                Divider().opacity(0.45)

                HStack(spacing: 10) {
                    Text("开源免费 · 纯本地直连 B 站接口 · 零中转与遥测")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        var comps = URLComponents()
                        comps.scheme = "https"
                        comps.host = "github.com"
                        comps.path = "/Jerry-zirui/BiliLive-Mac"
                        if let url = comps.url {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        var comps = URLComponents()
                        comps.scheme = "https"
                        comps.host = "github.com"
                        comps.path = "/Jerry-zirui/BiliLive-Mac"
                        comps.fragment = "支持与赞赏"
                        if let url = comps.url {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Label("请作者喝杯咖啡", systemImage: "heart.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BiliTheme.pink)
                    .controlSize(.small)
                }
            }
        }
    }
}
