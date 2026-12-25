import SwiftUI

struct DanmuView: View {
    @ObservedObject var vm: AppViewModel
    @Environment(\.openWindow) private var openWindow
    @State private var autoScroll = true

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider().opacity(0.6)
            messageFeed
            Divider().opacity(0.6)
            sendBar
        }
    }

    // MARK: - Top Toolbar
    private var topToolbar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(vm.danmuState.label)
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(statusColor.opacity(0.12)))
            .foregroundStyle(statusColor)

            Picker("", selection: $vm.danmuFilter) {
                ForEach(DanmuFilter.allCases) { f in
                    Text(f.rawValue).tag(f)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 300)

            Spacer()

            Toggle(isOn: $autoScroll) {
                Text("自动滚动")
                    .font(.system(size: 12))
            }
            .toggleStyle(.checkbox)

            Button {
                openWindow(id: "floating-danmu")
            } label: {
                Label("悬浮窗", systemImage: "pip.enter")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("打开置顶半透明悬浮弹幕窗")

            Button {
                vm.toggleDanmuConnection()
            } label: {
                Label(
                    vm.danmuState == .disconnected ? "连接" : "断开",
                    systemImage: vm.danmuState == .disconnected ? "bolt.fill" : "bolt.slash.fill"
                )
                .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                vm.clearDanmu()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("清空当前弹幕列表")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var statusColor: Color {
        switch vm.danmuState {
        case .connected: return .green
        case .connecting, .reconnecting: return .orange
        case .disconnected: return .secondary
        }
    }

    // MARK: - Message Feed
    private var messageFeed: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if vm.filteredDanmuMessages.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "bubble.left.and.exclamationmark.bubble.right")
                                .font(.system(size: 32))
                                .foregroundStyle(.tertiary)
                            Text("暂无弹幕消息")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text("连接弹幕服务器后，观众弹幕、礼物、醒目留言和进场提示会实时显示在这里")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 90)
                    } else {
                        ForEach(vm.filteredDanmuMessages) { msg in
                            DanmuRowView(message: msg)
                                .id(msg.id)
                        }
                    }
                }
                .padding(16)
            }
            .onChange(of: vm.filteredDanmuMessages.last?.id) { _, newID in
                guard autoScroll, let id = newID else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(id, anchor: .bottom)
                }
            }
        }
    }

    // MARK: - Send Bar
    private var sendBar: some View {
        HStack(spacing: 10) {
            TextField("发送弹幕到直播间（按 Enter 发送）...", text: $vm.danmuInput)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
                .onSubmit {
                    Task { await vm.sendDanmuMessage() }
                }

            Button {
                Task { await vm.sendDanmuMessage() }
            } label: {
                HStack(spacing: 5) {
                    if vm.isSendingDanmu {
                        ProgressView().controlSize(.small).tint(.white)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 12))
                    }
                    Text("发送")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(vm.danmuInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? AnyShapeStyle(Color.secondary.opacity(0.35)) : AnyShapeStyle(BiliTheme.pinkGradient))
                )
            }
            .buttonStyle(.plain)
            .disabled(vm.isSendingDanmu || vm.danmuInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.bar)
    }
}

// MARK: - Individual Danmu Row
struct DanmuRowView: View {
    let message: DanmuMessage
    var compact: Bool = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        switch message.kind {
        case .system:
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                Text(message.content)
                    .font(.system(size: 11.5))
            }
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.primary.opacity(0.04)))

        case .interact:
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10.5))
                    .foregroundStyle(BiliTheme.cyan)
                if !message.uname.isEmpty {
                    Text(message.uname)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(BiliTheme.cyan)
                }
                Text(message.content)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)

        case .gift:
            HStack(spacing: 10) {
                Image(systemName: "gift.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(BiliTheme.pink)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(message.uname)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(BiliTheme.pink)
                        Text(message.content)
                            .font(.system(size: 12.5, weight: .medium))
                        if let price = message.priceCNY, price >= 0.1 {
                            Text(String(format: "¥%.1f", price))
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(BiliTheme.gold.opacity(0.22)))
                                .foregroundStyle(BiliTheme.gold)
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(BiliTheme.pink.opacity(0.11))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BiliTheme.pink.opacity(0.25), lineWidth: 1)
            )

        case .superChat:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("醒目留言 SC", systemImage: "star.bubble.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(message.uname)
                        .font(.system(size: 12.5, weight: .bold))
                    Spacer()
                    if let price = message.priceCNY {
                        Text(String(format: "¥%.0f", price))
                            .font(.system(size: 12.5, weight: .heavy, design: .monospaced))
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BiliTheme.pinkGradient)

                Text(message.content)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(BiliTheme.pink.opacity(0.12))
            )
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(BiliTheme.pink.opacity(0.4), lineWidth: 1)
            )

        case .danmu:
            HStack(alignment: .top, spacing: 8) {
                if !compact {
                    AvatarView(urlString: message.face, size: 24)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        if let medal = message.medalName, let lv = message.medalLevel, !medal.isEmpty {
                            Text("\(medal) \(lv)")
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(BiliTheme.cyan.opacity(0.16)))
                                .foregroundStyle(BiliTheme.cyan)
                        }
                        Text(message.uname)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        if !compact {
                            Text(Self.timeFormatter.string(from: message.timestamp))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    Text(message.content)
                        .font(.system(size: 13.5))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(compact ? 0.06 : 0.03))
            )
        }
    }
}
