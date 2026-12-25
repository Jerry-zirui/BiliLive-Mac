import SwiftUI

struct StreamKeysView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerBar

                if let bundle = vm.streamBundle, !bundle.availableEndpoints.isEmpty {
                    ForEach(bundle.availableEndpoints, id: \.label) { endpoint in
                        endpointCard(endpoint)
                    }

                    obsGuideCard
                } else {
                    emptyStateCard
                }
            }
            .padding(24)
        }
    }

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("推流配置")
                    .font(.system(size: 22, weight: .bold))
                Text("开播后将自动生成 RTMP 与 SRT 推流地址，可直接填入 OBS Studio 或其他推流软件")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()

            if vm.streamBundle != nil {
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        vm.revealStreamKeys.toggle()
                    }
                } label: {
                    Label(vm.revealStreamKeys ? "隐藏密钥" : "显示明文", systemImage: vm.revealStreamKeys ? "eye.slash" : "eye")
                }
                .buttonStyle(.bordered)
            }

            if vm.isOBSInstalled {
                Button {
                    vm.openOBS()
                } label: {
                    Label("启动 OBS", systemImage: "video.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(BiliTheme.cyan)
            }
        }
    }

    private func endpointCard(_ endpoint: StreamEndpoint) -> some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(endpoint.label)
                        .font(.system(size: 15, weight: .semibold))
                    Text(endpoint.badge)
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(BiliTheme.pink.opacity(0.14)))
                        .foregroundStyle(BiliTheme.pink)
                    Spacer()

                    Button {
                        vm.copyToClipboard(endpoint.fullURL, label: "完整推流地址")
                    } label: {
                        Label("复制完整 URL", systemImage: "link")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                SecretCopyRow(
                    title: "服务器 (Server)",
                    value: endpoint.addr,
                    masked: !vm.revealStreamKeys
                ) {
                    vm.copyToClipboard(endpoint.addr, label: "\(endpoint.label) 服务器")
                }

                SecretCopyRow(
                    title: "推流码 (Stream Key)",
                    value: endpoint.code,
                    masked: !vm.revealStreamKeys
                ) {
                    vm.copyToClipboard(endpoint.code, label: "\(endpoint.label) 推流码")
                }
            }
        }
    }

    private var emptyStateCard: some View {
        StudioCard(padding: 36) {
            VStack(spacing: 14) {
                Image(systemName: "key.radiowaves.forward.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(BiliTheme.pink.opacity(0.75))
                Text(vm.isLive ? "当前直播由外部开启，暂无本地推流码缓存" : "尚未开始直播")
                    .font(.system(size: 16, weight: .semibold))
                Text(vm.isLive ? "如需重新获取推流码，请先在本软件结束直播后再重新开播。" : "点击下方按钮立即开播并获取最新的 RTMP / SRT 推流地址。")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)

                if !vm.isLive {
                    Button {
                        Task { await vm.startLive() }
                    } label: {
                        Label("开始直播并获取推流码", systemImage: "play.fill")
                            .font(.system(size: 13.5, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BiliTheme.pink)
                    .disabled(vm.isTogglingLive)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var obsGuideCard: some View {
        StudioCard(padding: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(BiliTheme.cyan)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text("OBS Studio 配置提示")
                        .font(.system(size: 13, weight: .semibold))
                    Text("在 OBS 中打开「设置 → 直播 → 服务选择“自定义”」，分别粘贴上方的“服务器”与“推流码”即可。下播时请务必在本软件中点击「结束直播」，仅在 OBS 中停止推流不会关闭 B 站直播间。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
