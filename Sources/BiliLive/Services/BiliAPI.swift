import Foundation

enum BiliAPIError: LocalizedError {
    case invalidURL
    case network(Error)
    case invalidResponse
    case apiError(code: Int, message: String)
    case faceAuthRequired(code: Int, qrURL: String)
    case noLiveRoom

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "无效的请求地址"
        case .network(let err):
            return "网络请求失败：\(err.localizedDescription)"
        case .invalidResponse:
            return "B站接口返回格式异常"
        case .apiError(_, let msg):
            return msg.isEmpty ? "操作失败" : msg
        case .faceAuthRequired:
            return "开播需要完成人脸认证"
        case .noLiveRoom:
            return "该账号尚未开通 B 站直播间，请先前往 B 站开通"
        }
    }
}

struct RoomProfile {
    let title: String
    let areaId: String
    let parentAreaName: String
    let areaName: String
    let liveStatus: Int
    let liveTime: String
    let online: Int
    let announcement: String
}

struct DanmuServerInfo {
    let token: String
    let host: String
    let wssPort: Int
}

final class BiliAPI {
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    private let session: URLSession
    private var cookies: [String: String] = [:]
    private var cachedWbiKeys: (imgKey: String, subKey: String, fetchedAt: Date)?

    init() {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 12
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        self.session = URLSession(configuration: cfg)
    }

    func updateCookies(_ newCookies: [String: String]) {
        self.cookies = newCookies
    }

    func currentCookies() -> [String: String] {
        cookies
    }

    func setCookie(key: String, value: String) {
        cookies[key] = value
    }

    // MARK: - URL Construction Helper
    private func makeURL(host: String, path: String, rawQuery: String? = nil) throws -> URL {
        var comps = URLComponents()
        comps.scheme = "https"
        comps.host = host
        comps.path = path
        if let rawQuery, !rawQuery.isEmpty {
            comps.percentEncodedQuery = rawQuery
        }
        guard let url = comps.url else { throw BiliAPIError.invalidURL }
        return url
    }

    private func makeRequest(
        method: String,
        host: String,
        path: String,
        rawQuery: String? = nil,
        formBody: String? = nil,
        includeCookies: Bool = true
    ) throws -> URLRequest {
        let url = try makeURL(host: host, path: path, rawQuery: rawQuery)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        req.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        var refComps = URLComponents()
        refComps.scheme = "https"
        refComps.host = "www.bilibili.com"
        refComps.path = "/"
        if let ref = refComps.url?.absoluteString {
            req.setValue(ref, forHTTPHeaderField: "Referer")
        }

        if includeCookies && !cookies.isEmpty {
            let cookieHeader = cookies.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
            req.setValue(cookieHeader, forHTTPHeaderField: "Cookie")
        }

        if let formBody {
            req.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            req.httpBody = Data(formBody.utf8)
        }
        return req
    }

    private func sendJSON(_ request: URLRequest) async throws -> ([String: Any], HTTPURLResponse) {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw BiliAPIError.network(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw BiliAPIError.invalidResponse
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw BiliAPIError.invalidResponse
        }
        return (json, http)
    }

    // MARK: - QR Login
    func generateQRCode() async throws -> QRCodeSession {
        let req = try makeRequest(
            method: "GET",
            host: "passport.bilibili.com",
            path: "/x/passport-login/web/qrcode/generate",
            includeCookies: false
        )
        let (json, _) = try await sendJSON(req)
        guard (json["code"] as? Int) == 0,
              let data = json["data"] as? [String: Any],
              let url = data["url"] as? String,
              let key = data["qrcode_key"] as? String else {
            let msg = (json["message"] as? String) ?? "获取登录二维码失败"
            throw BiliAPIError.apiError(code: (json["code"] as? Int) ?? -1, message: msg)
        }
        return QRCodeSession(url: url, qrcodeKey: key)
    }

    func pollQRCode(key: String) async throws -> (status: QRLoginPollState, cookies: [String: String]) {
        let query = BiliSigner.encodeQuery([("qrcode_key", key)])
        let req = try makeRequest(
            method: "GET",
            host: "passport.bilibili.com",
            path: "/x/passport-login/web/qrcode/poll",
            rawQuery: query,
            includeCookies: false
        )
        let (json, http) = try await sendJSON(req)
        guard let data = json["data"] as? [String: Any],
              let code = data["code"] as? Int else {
            throw BiliAPIError.invalidResponse
        }

        switch code {
        case 0:
            var parsedCookies: [String: String] = [:]
            if let url = http.url,
               let headerFields = http.allHeaderFields as? [String: String] {
                let httpCookies = HTTPCookie.cookies(withResponseHeaderFields: headerFields, for: url)
                for c in httpCookies {
                    parsedCookies[c.name] = c.value
                }
            }
            // Fallback: extract query params from data.url if Set-Cookie was stripped
            if parsedCookies["SESSDATA"] == nil,
               let redirectURLStr = data["url"] as? String,
               let comps = URLComponents(string: redirectURLStr),
               let items = comps.queryItems {
                for item in items {
                    if let val = item.value,
                       ["DedeUserID", "DedeUserID__ckMd5", "SESSDATA", "bili_jct", "sid"].contains(item.name) {
                        parsedCookies[item.name] = val
                    }
                }
            }
            return (.success, parsedCookies)
        case 86101:
            return (.waiting, [:])
        case 86090:
            return (.scanned, [:])
        case 86038:
            return (.expired, [:])
        default:
            let msg = (data["message"] as? String) ?? "登录状态异常 (\(code))"
            return (.error(msg), [:])
        }
    }

    // MARK: - User & WBI
    func fetchUserNav() async throws -> [String: Any] {
        let req = try makeRequest(method: "GET", host: "api.bilibili.com", path: "/x/web-interface/nav")
        let (json, _) = try await sendJSON(req)
        guard (json["code"] as? Int) == 0,
              let data = json["data"] as? [String: Any] else {
            let msg = (json["message"] as? String) ?? "获取用户信息失败"
            throw BiliAPIError.apiError(code: (json["code"] as? Int) ?? -1, message: msg)
        }
        if let wbiImg = data["wbi_img"] as? [String: Any],
           let imgURL = wbiImg["img_url"] as? String,
           let subURL = wbiImg["sub_url"] as? String {
            let imgKey = BiliSigner.extractKey(from: imgURL)
            let subKey = BiliSigner.extractKey(from: subURL)
            if !imgKey.isEmpty && !subKey.isEmpty {
                cachedWbiKeys = (imgKey, subKey, Date())
            }
        }
        return data
    }

    func fetchUserStat() async throws -> (following: Int, follower: Int) {
        let req = try makeRequest(method: "GET", host: "api.bilibili.com", path: "/x/web-interface/nav/stat")
        let (json, _) = try await sendJSON(req)
        guard (json["code"] as? Int) == 0,
              let data = json["data"] as? [String: Any] else {
            return (0, 0)
        }
        return (data["following"] as? Int ?? 0, data["follower"] as? Int ?? 0)
    }

    func fetchRoomId(uid: String) async throws -> String {
        let query = BiliSigner.encodeQuery([("uid", uid)])
        let req = try makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/room/v2/Room/room_id_by_uid",
            rawQuery: query
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code == 0, let data = json["data"] as? [String: Any], let rid = data["room_id"] {
            let str = "\(rid)"
            if !str.isEmpty && str != "0" {
                return str
            }
        }
        if code == 404 {
            throw BiliAPIError.noLiveRoom
        }
        throw BiliAPIError.noLiveRoom
    }

    func getWbiKeys() async throws -> (imgKey: String, subKey: String) {
        if let cached = cachedWbiKeys, Date().timeIntervalSince(cached.fetchedAt) < 1800 {
            return (cached.imgKey, cached.subKey)
        }
        _ = try await fetchUserNav()
        if let cached = cachedWbiKeys {
            return (cached.imgKey, cached.subKey)
        }
        throw BiliAPIError.invalidResponse
    }

    func fetchBuvid3() async throws -> String? {
        let req = try makeRequest(method: "GET", host: "api.bilibili.com", path: "/x/frontend/finger/spi")
        let (json, _) = try await sendJSON(req)
        if (json["code"] as? Int) == 0,
           let data = json["data"] as? [String: Any],
           let b3 = data["b_3"] as? String {
            cookies["buvid3"] = b3
            return b3
        }
        return nil
    }

    // MARK: - Partitions & Room Info
    func fetchPartitions() async throws -> [PartitionParent] {
        let req = try makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/room/v1/Area/getList",
            rawQuery: "show_pinyin=1"
        )
        let (json, _) = try await sendJSON(req)
        guard (json["code"] as? Int) == 0,
              let list = json["data"] as? [[String: Any]] else {
            throw BiliAPIError.apiError(code: (json["code"] as? Int) ?? -1, message: "获取直播分区失败")
        }

        return list.compactMap { item -> PartitionParent? in
            guard let name = item["name"] as? String else { return nil }
            let pid = "\(item["id"] ?? "")"
            let rawSubs = item["list"] as? [[String: Any]] ?? []
            let subs = rawSubs.compactMap { s -> PartitionSub? in
                guard let sName = s["name"] as? String else { return nil }
                let sid = "\(s["id"] ?? "")"
                return PartitionSub(id: sid, name: sName, parentId: pid, parentName: name)
            }
            return PartitionParent(id: pid, name: name, list: subs)
        }
    }

    func fetchRoomProfile(roomId: String, uid: String) async throws -> RoomProfile {
        let infoReq = try makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/room/v1/Room/get_info",
            rawQuery: BiliSigner.encodeQuery([("room_id", roomId)])
        )
        let (infoJSON, _) = try await sendJSON(infoReq)
        guard (infoJSON["code"] as? Int) == 0,
              let room = infoJSON["data"] as? [String: Any] else {
            throw BiliAPIError.apiError(code: (infoJSON["code"] as? Int) ?? -1, message: "获取直播间信息失败")
        }

        let title = room["title"] as? String ?? ""
        let areaId = "\(room["area_id"] ?? room["area_v2_id"] ?? "")"
        let parentName = (room["parent_area_name"] as? String) ?? (room["parent_area_v2_name"] as? String) ?? ""
        let areaName = (room["area_name"] as? String) ?? (room["area_v2_name"] as? String) ?? ""
        let liveStatus = room["live_status"] as? Int ?? 0
        let liveTime = room["live_time"] as? String ?? ""
        let online = room["online"] as? Int ?? 0

        var announcement = ""
        if let newsReq = try? makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/xlive/app-blink/v1/index/getRoomNews",
            rawQuery: BiliSigner.encodeQuery([("room_id", roomId), ("uid", uid)])
        ),
           let (newsJSON, _) = try? await sendJSON(newsReq),
           (newsJSON["code"] as? Int) == 0,
           let newsData = newsJSON["data"] as? [String: Any] {
            announcement = newsData["content"] as? String ?? ""
        }

        return RoomProfile(
            title: title,
            areaId: areaId,
            parentAreaName: parentName,
            areaName: areaName,
            liveStatus: liveStatus,
            liveTime: liveTime,
            online: online,
            announcement: announcement
        )
    }

    func updateTitle(roomId: String, title: String, csrf: String) async throws {
        let body = BiliSigner.encodeQuery([
            ("room_id", roomId),
            ("platform", "pc_link"),
            ("title", title),
            ("csrf_token", csrf),
            ("csrf", csrf)
        ])
        let req = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/room/v1/Room/update",
            formBody: body
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code != 0 {
            let msg = (json["msg"] as? String) ?? (json["message"] as? String) ?? "修改标题失败"
            throw BiliAPIError.apiError(code: code, message: msg)
        }
    }

    func updateArea(roomId: String, areaId: String, csrf: String) async throws {
        let body = BiliSigner.encodeQuery([
            ("room_id", roomId),
            ("area_id", areaId),
            ("platform", "pc_link"),
            ("csrf_token", csrf),
            ("csrf", csrf)
        ])
        let req = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/room/v1/Room/update",
            formBody: body
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code != 0 {
            let msg = (json["msg"] as? String) ?? (json["message"] as? String) ?? "修改分区失败"
            throw BiliAPIError.apiError(code: code, message: msg)
        }
    }

    func updateAnnouncement(roomId: String, uid: String, content: String, csrf: String) async throws {
        let body = BiliSigner.encodeQuery([
            ("room_id", roomId),
            ("uid", uid),
            ("content", content),
            ("csrf_token", csrf),
            ("csrf", csrf)
        ])
        let req = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/xlive/app-blink/v1/index/updateRoomNews",
            formBody: body
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code != 0 {
            let msg = (json["msg"] as? String) ?? (json["message"] as? String) ?? "更新公告失败"
            throw BiliAPIError.apiError(code: code, message: msg)
        }
    }

    // MARK: - Start / Stop Live
    func startLive(roomId: String, areaId: String, csrf: String, uid: String) async throws -> LiveStreamBundle {
        // 1. Server timestamp
        let tsReq = try makeRequest(method: "GET", host: "api.bilibili.com", path: "/x/report/click/now")
        let (tsJSON, _) = try await sendJSON(tsReq)
        guard (tsJSON["code"] as? Int) == 0,
              let tsData = tsJSON["data"] as? [String: Any],
              let now = tsData["now"] else {
            throw BiliAPIError.apiError(code: -1, message: "获取服务器时间失败")
        }
        let tsStr = "\(now)"

        // 2. Live姬 version info
        let (_, verQuery) = BiliSigner.appSign([
            "system_version": "2",
            "ts": tsStr
        ])
        let verReq = try makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/xlive/app-blink/v1/liveVersionInfo/getHomePageLiveVersion",
            rawQuery: verQuery
        )
        let (verJSON, _) = try await sendJSON(verReq)
        guard (verJSON["code"] as? Int) == 0,
              let verData = verJSON["data"] as? [String: Any],
              let build = verData["build"],
              let currVersion = verData["curr_version"] as? String else {
            throw BiliAPIError.apiError(code: -1, message: "获取直播姬版本信息失败")
        }

        // 3. startLive
        let (_, startBody) = BiliSigner.appSign([
            "room_id": roomId,
            "platform": "pc_link",
            "area_v2": areaId,
            "backup_stream": "0",
            "csrf_token": csrf,
            "csrf": csrf,
            "build": "\(build)",
            "version": currVersion,
            "ts": tsStr
        ])
        let startReq = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/room/v1/Room/startLive",
            formBody: startBody
        )
        let (startJSON, _) = try await sendJSON(startReq)
        let code = startJSON["code"] as? Int ?? -1

        if code == 60024 {
            let qr = (startJSON["data"] as? [String: Any])?["qr"] as? String ?? ""
            throw BiliAPIError.faceAuthRequired(code: 60024, qrURL: qr)
        }
        if code == 60043 {
            var comps = URLComponents()
            comps.scheme = "https"
            comps.host = "www.bilibili.com"
            comps.path = "/blackboard/live/face-auth-middle.html"
            comps.queryItems = [
                URLQueryItem(name: "source_event", value: "400"),
                URLQueryItem(name: "mid", value: uid)
            ]
            throw BiliAPIError.faceAuthRequired(code: 60043, qrURL: comps.url?.absoluteString ?? "")
        }

        guard code == 0, let data = startJSON["data"] as? [String: Any] else {
            let msg = (startJSON["msg"] as? String) ?? (startJSON["message"] as? String) ?? "开播失败 (\(code))"
            throw BiliAPIError.apiError(code: code, message: msg)
        }

        let rtmpDict = data["rtmp"] as? [String: Any] ?? [:]
        let rtmp1Addr = rtmpDict["addr"] as? String ?? ""
        let rtmp1Code = rtmpDict["code"] as? String ?? ""

        let protocols = data["protocols"] as? [[String: Any]] ?? []
        var rtmp2Addr = ""
        var rtmp2Code = ""
        var srtAddr = ""
        var srtCode = ""

        for proto in protocols {
            let type = proto["protocol"] as? String ?? ""
            let addr = proto["addr"] as? String ?? ""
            let streamCode = proto["code"] as? String ?? ""
            guard !addr.isEmpty && !streamCode.isEmpty else { continue }
            if type == "rtmp" && rtmp2Addr.isEmpty {
                rtmp2Addr = addr
                rtmp2Code = streamCode
            } else if type == "srt" && srtAddr.isEmpty {
                srtAddr = addr
                srtCode = streamCode
            }
        }

        return LiveStreamBundle(
            rtmp1: StreamEndpoint(label: "RTMP 主线路", badge: "推荐 · OBS", addr: rtmp1Addr, code: rtmp1Code),
            rtmp2: StreamEndpoint(label: "RTMP 备用线路", badge: "备用", addr: rtmp2Addr, code: rtmp2Code),
            srt: StreamEndpoint(label: "SRT 低延迟线路", badge: "SRT", addr: srtAddr, code: srtCode)
        )
    }

    func stopLive(roomId: String, csrf: String) async throws {
        let body = BiliSigner.encodeQuery([
            ("room_id", roomId),
            ("platform", "pc_link"),
            ("csrf_token", csrf),
            ("csrf", csrf)
        ])
        let req = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/room/v1/Room/stopLive",
            formBody: body
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code != 0 {
            let msg = (json["msg"] as? String) ?? (json["message"] as? String) ?? "停播失败"
            throw BiliAPIError.apiError(code: code, message: msg)
        }
    }

    // MARK: - Danmu Info & Sending
    func fetchDanmuInfo(roomId: String) async throws -> DanmuServerInfo {
        if cookies["buvid3"] == nil {
            _ = try? await fetchBuvid3()
        }
        let keys = try await getWbiKeys()
        let (_, query) = BiliSigner.wbiSign(
            ["id": roomId, "type": "0"],
            imgKey: keys.imgKey,
            subKey: keys.subKey
        )
        let req = try makeRequest(
            method: "GET",
            host: "api.live.bilibili.com",
            path: "/xlive/web-room/v1/index/getDanmuInfo",
            rawQuery: query
        )
        let (json, _) = try await sendJSON(req)
        guard (json["code"] as? Int) == 0,
              let data = json["data"] as? [String: Any],
              let token = data["token"] as? String,
              let hostList = data["host_list"] as? [[String: Any]],
              let first = hostList.first,
              let host = first["host"] as? String else {
            throw BiliAPIError.apiError(code: (json["code"] as? Int) ?? -1, message: "获取弹幕服务器失败")
        }
        let port = first["wss_port"] as? Int ?? 443
        return DanmuServerInfo(token: token, host: host, wssPort: port)
    }

    func sendDanmu(roomId: String, message: String, csrf: String) async throws {
        let keys = try await getWbiKeys()
        let (_, query) = BiliSigner.wbiSign(
            ["web_location": "444.8"],
            imgKey: keys.imgKey,
            subKey: keys.subKey
        )
        let body = BiliSigner.encodeQuery([
            ("color", "16777215"),
            ("fontsize", "25"),
            ("mode", "1"),
            ("bubble", "0"),
            ("msg", message),
            ("csrf_token", csrf),
            ("csrf", csrf),
            ("roomid", roomId),
            ("rnd", String(Int(Date().timeIntervalSince1970)))
        ])
        let req = try makeRequest(
            method: "POST",
            host: "api.live.bilibili.com",
            path: "/msg/send",
            rawQuery: query,
            formBody: body
        )
        let (json, _) = try await sendJSON(req)
        let code = json["code"] as? Int ?? -1
        if code != 0 {
            let friendly: String
            switch code {
            case 1003212: friendly = "弹幕超出字数限制"
            case -101: friendly = "登录已失效，请重新扫码登录"
            case 10031: friendly = "发送频率过快，请稍后再试"
            case -400: friendly = "弹幕参数错误"
            default: friendly = (json["msg"] as? String) ?? (json["message"] as? String) ?? "发送失败 (\(code))"
            }
            throw BiliAPIError.apiError(code: code, message: friendly)
        }
    }
}
