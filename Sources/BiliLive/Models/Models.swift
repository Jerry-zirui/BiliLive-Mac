import Foundation

// MARK: - Navigation
enum SidebarTab: String, CaseIterable, Identifiable {
    case studio = "开播控制台"
    case streamKeys = "推流配置"
    case danmu = "实时弹幕"
    case settings = "账号与设置"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .studio: return "dot.radiowaves.left.and.right"
        case .streamKeys: return "key.horizontal.fill"
        case .danmu: return "bubble.left.and.text.bubble.right.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

// MARK: - User Account
struct BiliAccount: Codable, Identifiable, Equatable {
    var uid: String
    var uname: String
    var face: String
    var cookie: String
    var roomId: String
    var csrf: String
    var level: Int
    var money: Double
    var bcoin: Double
    var following: Int
    var follower: Int
    var lastTitle: String
    var lastAreaId: String
    var lastAreaParent: String
    var lastAreaSub: String
    var lastAnnouncement: String

    var id: String { uid }

    var cookieDict: [String: String] {
        var dict: [String: String] = [:]
        for part in cookie.split(separator: ";") {
            let trimmed = part.trimmingCharacters(in: .whitespaces)
            guard let eqIndex = trimmed.firstIndex(of: "=") else { continue }
            let key = String(trimmed[..<eqIndex]).trimmingCharacters(in: .whitespaces)
            let rawVal = String(trimmed[trimmed.index(after: eqIndex)...]).trimmingCharacters(in: .whitespaces)
            let val = rawVal.removingPercentEncoding ?? rawVal
            if !key.isEmpty {
                dict[key] = val
            }
        }
        return dict
    }

    var roomURL: URL? {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = ["live", "bilibili", "com"].joined(separator: ".")
        comps.path = "/\(roomId)"
        return comps.url
    }
}

// MARK: - Persistent Config
struct AppConfig: Codable {
    var users: [String: BiliAccount] = [:]
    var currentUid: String?
    var confirmStopOnQuit: Bool = true
    var autoConnectDanmu: Bool = true
    var showEnterMessages: Bool = true
    var showGiftMessages: Bool = true
    var maskStreamKeysByDefault: Bool = true
    var floatingWindowOpacity: Double = 0.88
    var recentPartitions: [RecentPartition] = []
}

struct RecentPartition: Codable, Identifiable, Equatable {
    var parentName: String
    var subName: String
    var areaId: String

    var id: String { areaId }
}

// MARK: - Partitions
struct PartitionSub: Identifiable, Hashable {
    let id: String
    let name: String
    let parentId: String
    let parentName: String
}

struct PartitionParent: Identifiable, Hashable {
    let id: String
    let name: String
    let list: [PartitionSub]
}

// MARK: - Stream Credentials
struct StreamEndpoint: Equatable {
    let label: String
    let badge: String
    let addr: String
    let code: String

    var isAvailable: Bool {
        !addr.isEmpty && !code.isEmpty
    }

    var fullURL: String {
        if addr.hasSuffix("/") {
            return addr + code
        }
        return addr + "/" + code
    }
}

struct LiveStreamBundle: Equatable {
    let rtmp1: StreamEndpoint
    let rtmp2: StreamEndpoint
    let srt: StreamEndpoint

    var availableEndpoints: [StreamEndpoint] {
        [rtmp1, rtmp2, srt].filter { $0.isAvailable }
    }
}

// MARK: - Danmu Messages
enum DanmuMessageKind: String, CaseIterable {
    case danmu
    case gift
    case superChat
    case interact
    case system
}

enum DanmuFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case danmu = "弹幕"
    case gift = "礼物 / SC"
    case interact = "进场 / 关注"

    var id: String { rawValue }
}

struct DanmuMessage: Identifiable, Equatable {
    let id = UUID()
    let timestamp: Date
    let kind: DanmuMessageKind
    let uid: Int64
    let uname: String
    let face: String
    let content: String
    let giftName: String?
    let giftNum: Int?
    let priceCNY: Double?
    let medalName: String?
    let medalLevel: Int?

    init(
        timestamp: Date = Date(),
        kind: DanmuMessageKind,
        uid: Int64 = 0,
        uname: String = "",
        face: String = "",
        content: String,
        giftName: String? = nil,
        giftNum: Int? = nil,
        priceCNY: Double? = nil,
        medalName: String? = nil,
        medalLevel: Int? = nil
    ) {
        self.timestamp = timestamp
        self.kind = kind
        self.uid = uid
        self.uname = uname
        self.face = face
        self.content = content
        self.giftName = giftName
        self.giftNum = giftNum
        self.priceCNY = priceCNY
        self.medalName = medalName
        self.medalLevel = medalLevel
    }
}

// MARK: - Auth & Face Verify
struct QRCodeSession: Equatable {
    let url: String
    let qrcodeKey: String
}

enum QRLoginPollState: Equatable {
    case waiting
    case scanned
    case expired
    case success
    case error(String)
}

struct FaceAuthPrompt: Identifiable, Equatable {
    let id = UUID()
    let code: Int
    let qrURL: String
}

// MARK: - Toast Notification
struct ToastBanner: Identifiable, Equatable {
    let id = UUID()
    let message: String
    let isError: Bool
    let icon: String
}

// MARK: - Connection State
enum DanmuConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case reconnecting(Int)

    var label: String {
        switch self {
        case .disconnected: return "未连接"
        case .connecting: return "连接中..."
        case .connected: return "弹幕已连接"
        case .reconnecting(let n): return "重连中 (#\(n))"
        }
    }
}
