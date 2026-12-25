import SwiftUI

struct MainView: View {
    @ObservedObject var vm: AppViewModel
    @State private var showAccountPopover = false

    var body: some View {
        ZStack(alignment: .bottom) {
            NavigationSplitView {
                sidebar
            } detail: {
                detailContent
            }
            .navigationSplitViewStyle(.balanced)

            if let toast = vm.toast {
                ToastOverlayView(banner: toast)
                    .padding(.bottom, 22)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(100)
            }
        }
        .frame(minWidth: 920, minHeight: 620)
        .sheet(isPresented: $vm.showLoginSheet) {
            QRLoginSheet(vm: vm)
        }
        .sheet(item: $vm.faceAuthPrompt) { prompt in
            FaceAuthSheet(
                prompt: prompt,
                onRetryStartLive: {
                    Task { await vm.startLive() }
                },
                onDismiss: {
                    vm.faceAuthPrompt = nil
                }
            )
        }
    }

    // MARK: - Sidebar
    private var sidebar: some View {
        VStack(spacing: 0) {
            accountHeaderCard
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 12)

            List(SidebarTab.allCases, selection: $vm.selectedTab) { tab in
                HStack(spacing: 10) {
                    Image(systemName: tab.icon)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(vm.selectedTab == tab ? BiliTheme.pink : .secondary)
                        .frame(width: 20)

                    Text(tab.rawValue)
                        .font(.system(size: 13.5, weight: vm.selectedTab == tab ? .semibold : .regular))

                    Spacer()

                    if tab == .studio && vm.isLive {
                        Circle()
                            .fill(BiliTheme.liveRed)
                            .frame(width: 7, height: 7)
                    } else if tab == .danmu && vm.danmuState == .connected {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                    }
                }
                .padding(.vertical, 4)
                .tag(tab)
            }
            .listStyle(.sidebar)

            Divider().opacity(0.5)

            // Bottom Quick Live Status Strip
            HStack(spacing: 8) {
                LiveStatusBadge(isLive: vm.isLive)
                Spacer()
                if vm.isLive {
                    Text(vm.liveDurationText)
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .navigationSplitViewColumnWidth(min: 215, ideal: 230, max: 260)
    }

    private var accountHeaderCard: some View {
        Group {
            if let acc = vm.currentAccount {
                Button {
                    showAccountPopover.toggle()
                } label: {
                    HStack(spacing: 10) {
                        AvatarView(urlString: acc.face, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(acc.uname)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                if acc.level > 0 {
                                    Text("LV\(acc.level)")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Capsule().fill(BiliTheme.pink.opacity(0.16)))
                                        .foregroundStyle(BiliTheme.pink)
                                }
                            }
                            Text("房间 \(acc.roomId)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showAccountPopover, arrowEdge: .bottom) {
                    accountPopoverContent(current: acc)
                }
            } else {
                Button {
                    vm.startQRLogin()
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().fill(BiliTheme.pink.opacity(0.16))
                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(BiliTheme.pink)
                        }
                        .frame(width: 36, height: 36)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("扫码登录 B 站")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.primary)
                            Text("点击开始配置直播")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(BiliTheme.pink.opacity(0.10))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func accountPopoverContent(current acc: BiliAccount) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                AvatarView(urlString: acc.face, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(acc.uname)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                    Text("UID \(acc.uid) · 粉丝 \(acc.follower)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            if vm.sortedAccounts.count > 1 {
                Divider()
                Text("切换账号")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                ForEach(vm.sortedAccounts) { user in
                    Button {
                        showAccountPopover = false
                        if user.uid != acc.uid {
                            vm.switchAccount(to: user.uid)
                        }
                    } label: {
                        HStack(spacing: 8) {
                            AvatarView(urlString: user.face, size: 22)
                            Text(user.uname)
                                .font(.system(size: 12.5))
                                .lineLimit(1)
                            Spacer()
                            if user.uid == acc.uid {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(BiliTheme.pink)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            popoverActionRow(icon: "qrcode", title: "扫码添加新账号") {
                showAccountPopover = false
                vm.startQRLogin()
            }
            popoverActionRow(icon: "arrow.clockwise", title: "刷新账号与房间") {
                showAccountPopover = false
                Task { await vm.syncRoomAndUser(silent: false) }
            }

            Divider()

            popoverActionRow(icon: "rectangle.portrait.and.arrow.right", title: "退出当前账号", isDestructive: true) {
                showAccountPopover = false
                vm.logoutAccount(uid: acc.uid)
            }
        }
        .padding(10)
        .frame(width: 230)
    }

    private func popoverActionRow(icon: String, title: String, isDestructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5))
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5))
                Spacer()
            }
            .foregroundStyle(isDestructive ? Color.red : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Detail Content
    @ViewBuilder
    private var detailContent: some View {
        if vm.currentAccount == nil && vm.selectedTab != .settings {
            welcomeOnboardingView
        } else {
            switch vm.selectedTab {
            case .studio:
                StudioView(vm: vm)
            case .streamKeys:
                StreamKeysView(vm: vm)
            case .danmu:
                DanmuView(vm: vm)
            case .settings:
                SettingsView(vm: vm)
            }
        }
    }

    private var welcomeOnboardingView: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(BiliTheme.pink.opacity(0.12))
                    .frame(width: 96, height: 96)
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(BiliTheme.pinkGradient)
            }

            VStack(spacing: 8) {
                Text("欢迎使用 BiliLive")
                    .font(.system(size: 26, weight: .bold))
                Text("专为 macOS 打造的原生哔哩哔哩第三方开播助手。\n轻松获取 RTMP / SRT 推流码、管理房间分区、实时监控与发送弹幕。")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .frame(maxWidth: 440)
            }

            HStack(spacing: 16) {
                featureBadge(icon: "bolt.horizontal.fill", title: "一键开播推流", desc: "支持 RTMP 与 SRT 线路")
                featureBadge(icon: "magnifyingglass", title: "快速搜索分区", desc: "支持常用分区一键切换")
                featureBadge(icon: "pip.enter", title: "置顶悬浮弹幕", desc: "游戏 / 写代码也能看弹幕")
            }
            .padding(.top, 4)

            Button {
                vm.startQRLogin()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 15, weight: .semibold))
                    Text("使用哔哩哔哩 App 扫码登录")
                        .font(.system(size: 14.5, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 26)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BiliTheme.pinkGradient)
                )
                .shadow(color: BiliTheme.pink.opacity(0.35), radius: 12, x: 0, y: 5)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private func featureBadge(icon: String, title: String, desc: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(BiliTheme.pink)
            Text(title)
                .font(.system(size: 12.5, weight: .semibold))
            Text(desc)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(width: 150)
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.regularMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}
