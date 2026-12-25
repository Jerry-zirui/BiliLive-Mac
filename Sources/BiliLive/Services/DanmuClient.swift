import Foundation

final class DanmuClient: NSObject {
    var onMessage: ((DanmuMessage) -> Void)?
    var onStateChange: ((DanmuConnectionState) -> Void)?
    var onPopularityChange: ((Int) -> Void)?

    private let api: BiliAPI
    private var session: URLSession?
    private var webSocketTask: URLSessionWebSocketTask?
    private var heartbeatTask: Task<Void, Never>?
    private var receiveTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?

    private var isRunning = false
    private var currentRoomId: String = ""
    private var currentUid: Int64 = 0
    private var reconnectAttempts = 0

    init(api: BiliAPI) {
        self.api = api
        super.init()
    }

    func connect(roomId: String, uid: Int64) {
        stop()
        self.currentRoomId = roomId
        self.currentUid = uid
        self.isRunning = true
        self.reconnectAttempts = 0
        Task {
            await connectInternal()
        }
    }

    func stop() {
        isRunning = false
        cleanupTasks()
        onStateChange?(.disconnected)
    }

    private func cleanupTasks() {
        heartbeatTask?.cancel()
        heartbeatTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        session?.invalidateAndCancel()
        session = nil
    }

    private func connectInternal() async {
        guard isRunning else { return }
        cleanupTasks()

        if reconnectAttempts == 0 {
            onStateChange?(.connecting)
        } else {
            onStateChange?(.reconnecting(reconnectAttempts))
        }

        do {
            let info = try await api.fetchDanmuInfo(roomId: currentRoomId)
            var comps = URLComponents()
            comps.scheme = "wss"
            comps.host = info.host
            comps.port = info.wssPort
            comps.path = "/sub"
            guard let wsURL = comps.url else {
                scheduleReconnect()
                return
            }

            let cfg = URLSessionConfiguration.ephemeral
            let wsSession = URLSession(configuration: cfg)
            self.session = wsSession

            var req = URLRequest(url: wsURL)
            req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")

            let task = wsSession.webSocketTask(with: req)
            self.webSocketTask = task
            task.resume()

            // Send auth packet (operation = 7, protover = 3)
            let authPayload: [String: Any] = [
                "uid": currentUid,
                "roomid": Int64(currentRoomId) ?? 0,
                "protover": 3,
                "platform": "web",
                "type": 2,
                "key": info.token
            ]
            let authData = try JSONSerialization.data(withJSONObject: authPayload)
            try await sendPacket(operation: 7, body: authData)

            reconnectAttempts = 0
            onStateChange?(.connected)
            onMessage?(DanmuMessage(kind: .system, content: "弹幕服务器已连接"))

            startHeartbeat()
            startReceiveLoop()
        } catch {
            scheduleReconnect()
        }
    }

    private func scheduleReconnect() {
        guard isRunning else { return }
        cleanupTasks()
        reconnectAttempts += 1
        let delay = min(5 * (1 << min(reconnectAttempts - 1, 4)), 60)
        onStateChange?(.reconnecting(reconnectAttempts))
        onMessage?(DanmuMessage(kind: .system, content: "弹幕连接断开，\(delay) 秒后尝试第 \(reconnectAttempts) 次重连..."))

        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.connectInternal()
        }
    }

    private func sendPacket(operation: UInt32, body: Data) async throws {
        guard let ws = webSocketTask else { return }
        let totalLen = UInt32(16 + body.count)
        var header = Data(capacity: 16 + body.count)
        header.appendBigEndian(totalLen)
        header.appendBigEndian(UInt16(16))
        header.appendBigEndian(UInt16(1))
        header.appendBigEndian(operation)
        header.appendBigEndian(UInt32(1))
        header.append(body)
        try await ws.send(.data(header))
    }

    private func startHeartbeat() {
        heartbeatTask = Task { [weak self] in
            while let self, !Task.isCancelled && self.isRunning {
                do {
                    try await self.sendPacket(operation: 2, body: Data())
                    try await Task.sleep(nanoseconds: 30_000_000_000)
                } catch {
                    if !Task.isCancelled {
                        self.scheduleReconnect()
                    }
                    return
                }
            }
        }
    }

    private func startReceiveLoop() {
        receiveTask = Task { [weak self] in
            while let self, !Task.isCancelled && self.isRunning {
                guard let ws = self.webSocketTask else { return }
                do {
                    let message = try await ws.receive()
                    switch message {
                    case .data(let data):
                        self.decodePacket(data)
                    case .string(let text):
                        if let data = text.data(using: .utf8) {
                            self.decodePacket(data)
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    if !Task.isCancelled && self.isRunning {
                        self.scheduleReconnect()
                    }
                    return
                }
            }
        }
    }

    // MARK: - Binary Packet Unpacking
    private func decodePacket(_ data: Data) {
        var offset = 0
        while offset + 16 <= data.count {
            let packetLen = Int(data.readUInt32BE(at: offset))
            let headerLen = Int(data.readUInt16BE(at: offset + 4))
            let protoVer = data.readUInt16BE(at: offset + 6)
            let operation = data.readUInt32BE(at: offset + 8)

            guard packetLen >= headerLen, offset + packetLen <= data.count else { break }
            let body = data.subdata(in: (offset + headerLen)..<(offset + packetLen))

            if protoVer == 2 {
                if let inflated = PacketDecompressor.decompressZlib(body) {
                    decodePacket(inflated)
                }
            } else if protoVer == 3 {
                if let inflated = PacketDecompressor.decompressBrotli(body) {
                    decodePacket(inflated)
                }
            } else {
                switch operation {
                case 3:
                    if body.count >= 4 {
                        let pop = Int(body.readUInt32BE(at: 0))
                        onPopularityChange?(pop)
                    }
                case 5:
                    if let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                        handleCommand(json)
                    }
                default:
                    break
                }
            }

            offset += packetLen
        }
    }

    private func handleCommand(_ json: [String: Any]) {
        let cmd = json["cmd"] as? String ?? ""

        if cmd.hasPrefix("DANMU_MSG") {
            guard let info = json["info"] as? [Any], info.count > 2 else { return }
            let text = info[1] as? String ?? ""
            let userArr = info[2] as? [Any] ?? []
            let uid = (userArr.first as? NSNumber)?.int64Value ?? 0
            let uname = (userArr.count > 1 ? userArr[1] as? String : nil) ?? "观众"

            var face = ""
            if let metaArr = info[0] as? [Any], metaArr.count > 15,
               let extra = metaArr[15] as? [String: Any],
               let userObj = extra["user"] as? [String: Any],
               let baseObj = userObj["base"] as? [String: Any],
               let faceStr = baseObj["face"] as? String {
                face = faceStr
            }

            var medalName: String?
            var medalLevel: Int?
            if info.count > 3, let medalArr = info[3] as? [Any], medalArr.count >= 2 {
                medalLevel = (medalArr[0] as? NSNumber)?.intValue
                medalName = medalArr[1] as? String
            }

            onMessage?(DanmuMessage(
                kind: .danmu,
                uid: uid,
                uname: uname,
                face: face,
                content: text,
                medalName: medalName,
                medalLevel: medalLevel
            ))
        } else if cmd.hasPrefix("SEND_GIFT") {
            guard let data = json["data"] as? [String: Any] else { return }
            let uname = data["uname"] as? String ?? "观众"
            let uid = (data["uid"] as? NSNumber)?.int64Value ?? 0
            let face = data["face"] as? String ?? ""
            let giftName = (data["giftName"] as? String) ?? (data["gift_name"] as? String) ?? "礼物"
            let num = (data["num"] as? NSNumber)?.intValue ?? 1
            let action = data["action"] as? String ?? "投喂"
            let totalCoin = (data["total_coin"] as? NSNumber)?.doubleValue ?? 0
            let coinType = data["coin_type"] as? String ?? ""
            let price = coinType == "gold" ? (totalCoin / 1000.0) : nil

            onMessage?(DanmuMessage(
                kind: .gift,
                uid: uid,
                uname: uname,
                face: face,
                content: "\(action) \(giftName) × \(num)",
                giftName: giftName,
                giftNum: num,
                priceCNY: price
            ))
        } else if cmd.hasPrefix("COMBO_SEND") {
            guard let data = json["data"] as? [String: Any] else { return }
            let uname = data["uname"] as? String ?? "观众"
            let uid = (data["uid"] as? NSNumber)?.int64Value ?? 0
            let giftName = (data["gift_name"] as? String) ?? (data["giftName"] as? String) ?? "礼物"
            let num = (data["combo_num"] as? NSNumber)?.intValue ?? 1
            let action = data["action"] as? String ?? "投喂"

            onMessage?(DanmuMessage(
                kind: .gift,
                uid: uid,
                uname: uname,
                content: "\(action) \(giftName) × \(num) (连击)",
                giftName: giftName,
                giftNum: num
            ))
        } else if cmd.hasPrefix("SUPER_CHAT_MESSAGE") {
            guard let data = json["data"] as? [String: Any] else { return }
            let userInfo = data["user_info"] as? [String: Any] ?? [:]
            let uname = userInfo["uname"] as? String ?? "观众"
            let face = userInfo["face"] as? String ?? ""
            let uid = (data["uid"] as? NSNumber)?.int64Value ?? 0
            let msg = data["message"] as? String ?? ""
            let price = (data["price"] as? NSNumber)?.doubleValue ?? 0

            onMessage?(DanmuMessage(
                kind: .superChat,
                uid: uid,
                uname: uname,
                face: face,
                content: msg,
                priceCNY: price
            ))
        } else if cmd == "INTERACT_WORD" {
            guard let data = json["data"] as? [String: Any] else { return }
            let msgType = (data["msg_type"] as? NSNumber)?.intValue ?? 0
            let uname = data["uname"] as? String ?? ""
            let uid = (data["uid"] as? NSNumber)?.int64Value ?? 0
            if let text = interactText(for: msgType) {
                onMessage?(DanmuMessage(kind: .interact, uid: uid, uname: uname, content: text))
            }
        } else if cmd.hasPrefix("INTERACT_WORD_V2") {
            guard let data = json["data"] as? [String: Any],
                  let pbStr = data["pb"] as? String,
                  let pbData = Data(base64Encoded: pbStr) else { return }
            let decoded = InteractWordV2.decode(from: pbData)
            if let text = interactText(for: Int(decoded.msgType)), !decoded.uname.isEmpty {
                onMessage?(DanmuMessage(kind: .interact, uid: Int64(decoded.uid), uname: decoded.uname, content: text))
            }
        } else if cmd.hasPrefix("ENTRY_EFFECT") {
            guard let data = json["data"] as? [String: Any],
                  let copy = data["copy_writing"] as? String else { return }
            let cleaned = copy.replacingOccurrences(of: "<%", with: "").replacingOccurrences(of: "%>", with: "")
            let uid = (data["uid"] as? NSNumber)?.int64Value ?? 0
            onMessage?(DanmuMessage(kind: .interact, uid: uid, uname: "", content: cleaned))
        } else if cmd == "ONLINE_RANK_COUNT" {
            if let data = json["data"] as? [String: Any],
               let count = (data["count"] as? NSNumber)?.intValue {
                onPopularityChange?(count)
            }
        }
    }

    private func interactText(for msgType: Int) -> String? {
        switch msgType {
        case 1: return "进入直播间"
        case 2: return "关注了直播间"
        case 3: return "分享了直播间"
        default: return nil
        }
    }
}

// MARK: - Big-Endian Data Helpers
private extension Data {
    mutating func appendBigEndian<T: FixedWidthInteger>(_ value: T) {
        var be = value.bigEndian
        Swift.withUnsafeBytes(of: &be) { append(contentsOf: $0) }
    }

    func readUInt32BE(at offset: Int) -> UInt32 {
        let b0 = UInt32(self[self.startIndex + offset]) << 24
        let b1 = UInt32(self[self.startIndex + offset + 1]) << 16
        let b2 = UInt32(self[self.startIndex + offset + 2]) << 8
        let b3 = UInt32(self[self.startIndex + offset + 3])
        return b0 | b1 | b2 | b3
    }

    func readUInt16BE(at offset: Int) -> UInt16 {
        let b0 = UInt16(self[self.startIndex + offset]) << 8
        let b1 = UInt16(self[self.startIndex + offset + 1])
        return b0 | b1
    }
}
