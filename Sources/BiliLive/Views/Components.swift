import SwiftUI

// MARK: - Brand Theme
enum BiliTheme {
    static let pink = Color(red: 0.984, green: 0.447, blue: 0.600)        // #FB7299
    static let pinkDeep = Color(red: 0.890, green: 0.302, blue: 0.482)    // #E34D7B
    static let cyan = Color(red: 0.137, green: 0.678, blue: 0.898)        // #23ADE5
    static let liveRed = Color(red: 0.96, green: 0.26, blue: 0.36)
    static let gold = Color(red: 0.96, green: 0.67, blue: 0.18)

    static let pinkGradient = LinearGradient(
        colors: [pink, pinkDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let liveGradient = LinearGradient(
        colors: [Color(red: 0.98, green: 0.25, blue: 0.42), Color(red: 0.85, green: 0.18, blue: 0.36)],
        startPoint: .leading,
        endPoint: .trailing
    )
}

// MARK: - Native Glass Card
struct StudioCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.regularMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 3)
    }
}

// MARK: - Avatar View
struct AvatarView: View {
    let urlString: String
    var size: CGFloat = 40

    private var resolvedURL: URL? {
        guard !urlString.isEmpty else { return nil }
        if urlString.hasPrefix("http://") {
            return URL(string: "https://" + urlString.dropFirst(7))
        }
        return URL(string: urlString)
    }

    var body: some View {
        ZStack {
            if let url = resolvedURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let img):
                        img
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    default:
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
        .fixedSize()
    }

    private var placeholder: some View {
        ZStack {
            Circle().fill(BiliTheme.pink.opacity(0.16))
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.44))
                .foregroundStyle(BiliTheme.pink)
        }
    }
}

// MARK: - Live Pulsing Badge
struct LiveStatusBadge: View {
    let isLive: Bool
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                if isLive {
                    Circle()
                        .fill(BiliTheme.liveRed.opacity(0.35))
                        .frame(width: 14, height: 14)
                        .scaleEffect(pulse ? 1.35 : 0.85)
                        .opacity(pulse ? 0.15 : 0.7)
                        .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                }
                Circle()
                    .fill(isLive ? BiliTheme.liveRed : Color.secondary.opacity(0.5))
                    .frame(width: 8, height: 8)
            }
            Text(isLive ? "直播中" : "未开播")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isLive ? BiliTheme.liveRed : .secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(isLive ? BiliTheme.liveRed.opacity(0.12) : Color.secondary.opacity(0.10))
        )
        .onAppear { pulse = true }
    }
}

// MARK: - Copyable Secret Field Row
struct SecretCopyRow: View {
    let title: String
    let value: String
    let masked: Bool
    let onCopy: () -> Void

    @State private var justCopied = false

    private var displayValue: String {
        guard !value.isEmpty else { return "暂未获取" }
        if !masked { return value }
        if value.count <= 10 { return String(repeating: "•", count: value.count) }
        return "\(value.prefix(6))••••••••••••\(value.suffix(4))"
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(displayValue)
                    .font(.system(size: 12.5, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 8)
            Button {
                onCopy()
                withAnimation(.spring(response: 0.25)) {
                    justCopied = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    withAnimation { justCopied = false }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: justCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                    Text(justCopied ? "已复制" : "复制")
                        .font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(justCopied ? Color.green.opacity(0.16) : BiliTheme.pink.opacity(0.14))
                )
                .foregroundStyle(justCopied ? Color.green : BiliTheme.pink)
            }
            .buttonStyle(.plain)
            .disabled(value.isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }
}

// MARK: - Toast Overlay
struct ToastOverlayView: View {
    let banner: ToastBanner

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: banner.icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(banner.isError ? Color.red : BiliTheme.pink)
            Text(banner.message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThickMaterial, in: Capsule())
        .overlay(
            Capsule().strokeBorder(
                banner.isError ? Color.red.opacity(0.35) : BiliTheme.pink.opacity(0.30),
                lineWidth: 1
            )
        )
        .shadow(color: Color.black.opacity(0.16), radius: 12, x: 0, y: 6)
    }
}
