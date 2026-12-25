import SwiftUI
import AppKit

struct FloatingDanmuView: View {
    @ObservedObject var vm: AppViewModel
    @State private var alwaysOnTop = true

    var body: some View {
        VStack(spacing: 0) {
            // Compact Floating Header
            HStack(spacing: 8) {
                LiveStatusBadge(isLive: vm.isLive)
                Spacer()
                Slider(value: $vm.config.floatingWindowOpacity, in: 0.45...1.0)
                    .frame(width: 72)
                    .controlSize(.mini)
                    .help("调节悬浮窗不透明度")
                    .onChange(of: vm.config.floatingWindowOpacity) { _, _ in
                        vm.saveConfig()
                    }
                Button {
                    alwaysOnTop.toggle()
                    updateWindowLevel()
                } label: {
                    Image(systemName: alwaysOnTop ? "pin.fill" : "pin.slash")
                        .font(.system(size: 11.5))
                        .foregroundStyle(alwaysOnTop ? BiliTheme.pink : .secondary)
                }
                .buttonStyle(.plain)
                .help(alwaysOnTop ? "已置顶" : "取消置顶")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)

            Divider().opacity(0.4)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(vm.filteredDanmuMessages.suffix(80)) { msg in
                            DanmuRowView(message: msg, compact: true)
                                .id(msg.id)
                        }
                    }
                    .padding(10)
                }
                .onChange(of: vm.filteredDanmuMessages.last?.id) { _, newID in
                    guard let id = newID else { return }
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(id, anchor: .bottom)
                    }
                }
            }
        }
        .background(.ultraThinMaterial)
        .opacity(vm.config.floatingWindowOpacity)
        .frame(minWidth: 300, minHeight: 360)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                updateWindowLevel()
            }
        }
    }

    private func updateWindowLevel() {
        for window in NSApplication.shared.windows where window.identifier?.rawValue == "floating-danmu" || window.title == "悬浮弹幕窗" {
            window.level = alwaysOnTop ? .floating : .normal
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
    }
}
