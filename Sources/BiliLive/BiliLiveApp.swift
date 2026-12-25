import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: AppViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep running in menu bar when live, or close cleanly when idle
        guard let vm = viewModel else { return false }
        return !vm.isLive
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let vm = viewModel else { return .terminateNow }
        let isLive = MainActor.assumeIsolated { vm.isLive && vm.config.confirmStopOnQuit }
        guard isLive else { return .terminateNow }

        let alert = NSAlert()
        alert.messageText = "当前正在直播中"
        alert.informativeText = "仅关闭 OBS 或退出软件不会自动结束 B 站直播。您希望如何处理当前直播？"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "结束直播并退出")
        alert.addButton(withTitle: "保持开播并退出")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            MainActor.assumeIsolated {
                vm.stopLiveSynchronouslyForQuit()
            }
            return .terminateNow
        case .alertSecondButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }
}

@main
struct BiliLiveApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var vm = AppViewModel()

    var body: some Scene {
        WindowGroup("BiliLive", id: "main") {
            MainView(vm: vm)
                .onAppear {
                    appDelegate.viewModel = vm
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1040, height: 700)

        Window("悬浮弹幕窗", id: "floating-danmu") {
            FloatingDanmuView(vm: vm)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 340, height: 460)

        MenuBarExtra {
            MenuBarContentView(vm: vm)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: vm.isLive ? "dot.radiowaves.left.and.right" : "tv")
                if vm.isLive {
                    Text(vm.liveDurationText)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                }
            }
        }
    }
}

struct MenuBarContentView: View {
    @ObservedObject var vm: AppViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let acc = vm.currentAccount {
                Text("\(acc.uname) · 房间 \(acc.roomId)")
                    .font(.headline)
                Text(vm.isLive ? "直播中 · \(vm.liveDurationText)" : "未开播")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("BiliLive · 未登录")
                    .font(.headline)
            }

            Divider()

            Button("显示主窗口") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            }

            if vm.currentAccount != nil {
                Button("打开悬浮弹幕窗") {
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "floating-danmu")
                }

                if vm.isLive, let bundle = vm.streamBundle {
                    Divider()
                    Button("复制 RTMP 服务器地址") {
                        vm.copyToClipboard(bundle.rtmp1.addr, label: "服务器地址")
                    }
                    Button("复制 RTMP 推流码") {
                        vm.copyToClipboard(bundle.rtmp1.code, label: "推流码")
                    }
                }

                Divider()

                if vm.isLive {
                    Button("结束直播") {
                        Task { await vm.stopLive() }
                    }
                } else {
                    Button("开始直播") {
                        Task { await vm.startLive() }
                    }
                }
            }

            Divider()

            Button("退出 BiliLive") {
                NSApp.terminate(nil)
            }
        }
    }
}
