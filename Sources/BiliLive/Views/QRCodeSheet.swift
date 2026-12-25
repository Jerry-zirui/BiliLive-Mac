import SwiftUI
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - Native CoreImage QR Code Renderer
struct NativeQRCodeView: View {
    let content: String
    var size: CGFloat = 210

    private let context = CIContext()

    var body: some View {
        Group {
            if let nsImage = generateQR(from: content) {
                Image(nsImage: nsImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                ProgressView()
            }
        }
        .frame(width: size, height: size)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white)
        )
        .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 4)
    }

    private func generateQR(from string: String) -> NSImage? {
        guard !string.isEmpty else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: size, height: size))
    }
}

// MARK: - Login QR Sheet
struct QRLoginSheet: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("扫码登录哔哩哔哩")
                        .font(.system(size: 18, weight: .bold))
                    Text("使用手机哔哩哔哩 App 扫一扫即可安全登录")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    vm.cancelQRLogin()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            ZStack {
                if vm.isLoadingQR {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                        .frame(width: 238, height: 238)
                        .overlay(ProgressView("生成二维码中..."))
                } else if let session = vm.qrSession {
                    NativeQRCodeView(content: session.url, size: 210)
                        .overlay {
                            if vm.qrPollState == .expired {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        VStack(spacing: 10) {
                                            Image(systemName: "arrow.clockwise.circle.fill")
                                                .font(.system(size: 32))
                                                .foregroundStyle(BiliTheme.pink)
                                            Text("二维码已过期")
                                                .font(.system(size: 13, weight: .semibold))
                                            Button("点击刷新") {
                                                vm.refreshQRCode()
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(BiliTheme.pink)
                                        }
                                    )
                            }
                        }
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                        .frame(width: 238, height: 238)
                        .overlay(
                            VStack(spacing: 8) {
                                Image(systemName: "wifi.exclamationmark")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.secondary)
                                Button("重新获取") {
                                    vm.refreshQRCode()
                                }
                                .buttonStyle(.bordered)
                            }
                        )
                }
            }

            statusPill

            HStack {
                Button("刷新二维码") {
                    vm.refreshQRCode()
                }
                .buttonStyle(.bordered)
                .disabled(vm.isLoadingQR)

                Spacer()

                Button("取消") {
                    vm.cancelQRLogin()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(width: 360)
    }

    @ViewBuilder
    private var statusPill: some View {
        switch vm.qrPollState {
        case .waiting:
            Label("等待扫码...", systemImage: "qrcode.viewfinder")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        case .scanned:
            Label("已扫码，请在手机上点击确认登录", systemImage: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(BiliTheme.cyan)
        case .expired:
            Label("二维码已失效，请刷新", systemImage: "clock.badge.exclamationmark")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.orange)
        case .success:
            Label("登录成功，正在同步直播间...", systemImage: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.green)
        case .error(let msg):
            Text(msg)
                .font(.system(size: 12.5))
                .foregroundStyle(.red)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Face Auth Verification Sheet (60024 / 60043)
struct FaceAuthSheet: View {
    let prompt: FaceAuthPrompt
    let onRetryStartLive: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Label("开播安全验证", systemImage: "faceid")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(BiliTheme.pink)
                Spacer()
                Button(action: onDismiss) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 19))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Text("B站要求进行人脸认证后才能开启直播（错误码 \(prompt.code)）。请使用手机哔哩哔哩 App 扫描下方二维码完成验证。")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            NativeQRCodeView(content: prompt.qrURL, size: 200)

            HStack(spacing: 12) {
                Button("取消", action: onDismiss)
                    .buttonStyle(.bordered)
                Button {
                    onDismiss()
                    onRetryStartLive()
                } label: {
                    Text("已完成验证，立即开播")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(BiliTheme.pink)
            }
        }
        .padding(24)
        .frame(width: 370)
    }
}
