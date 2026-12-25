import Foundation
import SwiftUI
import AppKit

@MainActor
final class AppViewModel: ObservableObject {
    // MARK: - Navigation & Sheets
    @Published var selectedTab: SidebarTab = .studio
    @Published var showLoginSheet: Bool = false
    @Published var faceAuthPrompt: FaceAuthPrompt?
    @Published var toast: ToastBanner?

    // MARK: - Config & Account
    @Published var config: AppConfig
    @Published var currentAccount: BiliAccount?
    @Published var isSyncingRoom: Bool = false

    // MARK: - Room Editing State
    @Published var roomTitle: String = ""
    @Published var roomAnnouncement: String = ""
    @Published var partitions: [PartitionParent] = []
    @Published var selectedParentName: String = ""
    @Published var selectedSubName: String = ""
    @Published var selectedAreaId: String = ""

    // MARK: - Live State
    @Published var isLive: Bool = false
    @Published var isTogglingLive: Bool = false
    @Published var liveStartDate: Date?
    @Published var liveDurationText: String = "00:00:00"
    @Published var onlineCount: Int = 0
    @Published var streamBundle: LiveStreamBundle?
    @Published var revealStreamKeys: Bool = false

    // MARK: - QR Login State
    @Published var qrSession: QRCodeSession?
    @Published var qrPollState: QRLoginPollState = .waiting
    @Published var isLoadingQR: Bool = false

    // MARK: - Danmu State
    @Published var danmuMessages: [DanmuMessage] = []
    @Published var danmuState: DanmuConnectionState = .disconnected
    @Published var danmuFilter: DanmuFilter = .all
    @Published var danmuInput: String = ""
    @Published var isSendingDanmu: Bool = false

    // MARK: - Services
    let api = BiliAPI()
    private lazy var danmuClient = DanmuClient(api: api)
    private var qrPollTask: Task<Void, Never>?
    private var liveTimer: Timer?
    private var toastTask: Task<Void, Never>?

    var sortedAccounts: [BiliAccount] {
        config.users.values.sorted { $0.uname.localizedCompare($1.uname) == .orderedAscending }
    }

    var filteredDanmuMessages: [DanmuMessage] {
        danmuMessages.filter { msg in
            switch danmuFilter {
            case .all:
                if msg.kind == .interact && !config.showEnterMessages { return false }
                if msg.kind == .gift && !config.showGiftMessages { return false }
                return true
            case .danmu:
                return msg.kind == .danmu || msg.kind == .system
            case .gift:
                return msg.kind == .gift || msg.kind == .superChat
            case .interact:
                return msg.kind == .interact
            }
        }
    }

    var isOBSInstalled: Bool {
        FileManager.default.fileExists(atPath: "/Applications/OBS.app")
    }

    var hasUnsavedTitle: Bool {
        guard let acc = currentAccount else { return false }
        return !roomTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && roomTitle != acc.lastTitle
    }

    var hasUnsavedAnnouncement: Bool {
        guard let acc = currentAccount else { return false }
        return roomAnnouncement != acc.lastAnnouncement
    }

    init() {
        let loaded = StorageManager.shared.load()
        self.config = loaded
        self.revealStreamKeys = !loaded.maskStreamKeysByDefault
        setupDanmuCallbacks()

        if let uid = loaded.currentUid, let account = loaded.users[uid] {
            applyAccountLocally(account)
            Task {
                await bootstrapLoggedInSession()
            }
        }
    }

    private func setupDanmuCallbacks() {
        danmuClient.onMessage = { [weak self] message in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.danmuMessages.append(message)
                if self.danmuMessages.count > 400 {
                    self.danmuMessages.removeFirst(self.danmuMessages.count - 400)
                }
            }
        }
        danmuClient.onStateChange = { [weak self] state in
            Task { @MainActor [weak self] in
                self?.danmuState = state
            }
        }
        danmuClient.onPopularityChange = { [weak self] count in
            Task { @MainActor [weak self] in
                if count > 0 {
                    self?.onlineCount = count
                }
            }
        }
    }

    // MARK: - Toast
    func showToast(_ message: String, isError: Bool = false, icon: String? = nil) {
        toastTask?.cancel()
        let resolvedIcon = icon ?? (isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            toast = ToastBanner(message: message, isError: isError, icon: resolvedIcon)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toast = nil
            }
        }
    }

    func copyToClipboard(_ text: String, label: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        showToast("已复制\(label)", icon: "doc.on.doc.fill")
    }

    func openOBS() {
        let url = URL(fileURLWithPath: "/Applications/OBS.app")
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
    }

    func openLiveRoomInBrowser() {
        guard let url = currentAccount?.roomURL else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: - Persistence
    func saveConfig() {
        StorageManager.shared.save(config)
    }

    private func applyAccountLocally(_ account: BiliAccount) {
        currentAccount = account
        api.updateCookies(account.cookieDict)
        roomTitle = account.lastTitle
        roomAnnouncement = account.lastAnnouncement
        selectedAreaId = account.lastAreaId
        selectedParentName = account.lastAreaParent
        selectedSubName = account.lastAreaSub
    }

    private func bootstrapLoggedInSession() async {
        await loadPartitionsIfNeeded()
        await syncRoomAndUser(silent: true)
        if config.autoConnectDanmu, let acc = currentAccount {
            danmuClient.connect(roomId: acc.roomId, uid: Int64(acc.uid) ?? 0)
        }
    }

    // MARK: - QR Login Flow
    func startQRLogin() {
        showLoginSheet = true
        refreshQRCode()
    }

    func cancelQRLogin() {
        qrPollTask?.cancel()
        qrPollTask = nil
        showLoginSheet = false
    }

    func refreshQRCode() {
        qrPollTask?.cancel()
        qrPollTask = nil
        isLoadingQR = true
        qrPollState = .waiting
        qrSession = nil

        Task {
            do {
                let session = try await api.generateQRCode()
                qrSession = session
                isLoadingQR = false
                beginPollingQR(key: session.qrcodeKey)
            } catch {
                isLoadingQR = false
                qrPollState = .error(error.localizedDescription)
            }
        }
    }

    private func beginPollingQR(key: String) {
        qrPollTask?.cancel()
        qrPollTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                guard !Task.isCancelled else { return }
                do {
                    let (state, cookies) = try await self.api.pollQRCode(key: key)
                    self.qrPollState = state
                    switch state {
                    case .success:
                        await self.completeLogin(cookies: cookies)
                        return
                    case .expired, .error:
                        return
                    case .waiting, .scanned:
                        continue
                    }
                } catch {
                    self.qrPollState = .error(error.localizedDescription)
                    return
                }
            }
        }
    }

    private func completeLogin(cookies: [String: String]) async {
        api.updateCookies(cookies)
        let csrf = cookies["bili_jct"] ?? ""
        let uid = cookies["DedeUserID"] ?? ""
        let cookieStr = cookies.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")

        do {
            let roomId = try await api.fetchRoomId(uid: uid)
            let nav = try await api.fetchUserNav()
            let stat: (following: Int, follower: Int) = (try? await api.fetchUserStat()) ?? (0, 0)

            let levelInfo = nav["level_info"] as? [String: Any] ?? [:]
            let wallet = nav["wallet"] as? [String: Any] ?? [:]
            let existing = config.users[uid]

            let account = BiliAccount(
                uid: uid,
                uname: (nav["uname"] as? String) ?? "B站主播",
                face: (nav["face"] as? String) ?? "",
                cookie: cookieStr,
                roomId: roomId,
                csrf: csrf,
                level: levelInfo["current_level"] as? Int ?? 0,
                money: (nav["money"] as? NSNumber)?.doubleValue ?? 0,
                bcoin: (wallet["bcoin_balance"] as? NSNumber)?.doubleValue ?? 0,
                following: stat.following,
                follower: stat.follower,
                lastTitle: existing?.lastTitle ?? "",
                lastAreaId: existing?.lastAreaId ?? "",
                lastAreaParent: existing?.lastAreaParent ?? "",
                lastAreaSub: existing?.lastAreaSub ?? "",
                lastAnnouncement: existing?.lastAnnouncement ?? ""
            )

            config.users[uid] = account
            config.currentUid = uid
            saveConfig()
            applyAccountLocally(account)

            showLoginSheet = false
            showToast("欢迎回来，\(account.uname)！")

            await loadPartitionsIfNeeded()
            await syncRoomAndUser(silent: true)
            if config.autoConnectDanmu {
                danmuClient.connect(roomId: account.roomId, uid: Int64(account.uid) ?? 0)
            }
        } catch {
            qrPollState = .error(error.localizedDescription)
        }
    }

    // MARK: - Multi-Account Management
    func switchAccount(to uid: String) {
        guard let target = config.users[uid] else { return }
        danmuClient.stop()
        danmuMessages.removeAll()
        streamBundle = nil
        stopLiveTimer()
        isLive = false

        config.currentUid = uid
        saveConfig()
        applyAccountLocally(target)
        showToast("已切换账号：\(target.uname)")

        Task {
            await bootstrapLoggedInSession()
        }
    }

    func logoutAccount(uid: String) {
        config.users.removeValue(forKey: uid)
        if config.currentUid == uid {
            danmuClient.stop()
            danmuMessages.removeAll()
            streamBundle = nil
            stopLiveTimer()
            isLive = false

            if let next = config.users.values.first {
                config.currentUid = next.uid
                applyAccountLocally(next)
                Task { await bootstrapLoggedInSession() }
            } else {
                config.currentUid = nil
                currentAccount = nil
                api.updateCookies([:])
                roomTitle = ""
                roomAnnouncement = ""
                selectedAreaId = ""
                selectedParentName = ""
                selectedSubName = ""
            }
        }
        saveConfig()
        showToast("已移除账号")
    }

    // MARK: - Sync & Partitions
    func loadPartitionsIfNeeded(force: Bool = false) async {
        if !force && !partitions.isEmpty { return }
        do {
            let list = try await api.fetchPartitions()
            partitions = list
            if selectedAreaId.isEmpty, let firstParent = list.first, let firstSub = firstParent.list.first {
                selectedParentName = firstParent.name
                selectedSubName = firstSub.name
                selectedAreaId = firstSub.id
            }
        } catch {
            // Keep existing list
        }
    }

    func syncRoomAndUser(silent: Bool = false) async {
        guard var acc = currentAccount else { return }
        let roomId = acc.roomId
        let uid = acc.uid
        isSyncingRoom = true
        defer { isSyncingRoom = false }

        do {
            async let profileTask = api.fetchRoomProfile(roomId: roomId, uid: uid)
            async let navTask = api.fetchUserNav()
            async let statTask = api.fetchUserStat()

            let profile = try await profileTask
            if let nav = try? await navTask {
                acc.uname = (nav["uname"] as? String) ?? acc.uname
                acc.face = (nav["face"] as? String) ?? acc.face
                let levelInfo = nav["level_info"] as? [String: Any] ?? [:]
                acc.level = levelInfo["current_level"] as? Int ?? acc.level
                acc.money = (nav["money"] as? NSNumber)?.doubleValue ?? acc.money
            }
            if let stat = try? await statTask {
                acc.following = stat.following
                acc.follower = stat.follower
            }

            acc.lastTitle = profile.title
            acc.lastAnnouncement = profile.announcement
            if !profile.areaId.isEmpty {
                acc.lastAreaId = profile.areaId
                selectedAreaId = profile.areaId
            }
            if !profile.parentAreaName.isEmpty && !profile.areaName.isEmpty {
                acc.lastAreaParent = profile.parentAreaName
                acc.lastAreaSub = profile.areaName
                selectedParentName = profile.parentAreaName
                selectedSubName = profile.areaName
            }

            roomTitle = acc.lastTitle
            roomAnnouncement = acc.lastAnnouncement
            onlineCount = profile.online

            let liveNow = profile.liveStatus == 1
            if liveNow != isLive {
                isLive = liveNow
                if liveNow {
                    startLiveTimer(fromString: profile.liveTime)
                } else {
                    stopLiveTimer()
                }
            }

            currentAccount = acc
            config.users[acc.uid] = acc
            saveConfig()

            if !silent {
                showToast("已同步直播间信息")
            }
        } catch {
            if !silent {
                showToast(error.localizedDescription, isError: true)
            }
        }
    }

    // MARK: - Room Metadata Updates
    func saveTitle() async {
        guard var acc = currentAccount else { return }
        let trimmed = roomTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            showToast("直播标题不能为空", isError: true)
            return
        }
        do {
            try await api.updateTitle(roomId: acc.roomId, title: trimmed, csrf: acc.csrf)
            acc.lastTitle = trimmed
            roomTitle = trimmed
            currentAccount = acc
            config.users[acc.uid] = acc
            saveConfig()
            showToast("直播标题已更新")
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func saveAnnouncement() async {
        guard var acc = currentAccount else { return }
        do {
            try await api.updateAnnouncement(roomId: acc.roomId, uid: acc.uid, content: roomAnnouncement, csrf: acc.csrf)
            acc.lastAnnouncement = roomAnnouncement
            currentAccount = acc
            config.users[acc.uid] = acc
            saveConfig()
            showToast("主播公告已更新")
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func selectPartition(_ sub: PartitionSub) async {
        selectedParentName = sub.parentName
        selectedSubName = sub.name
        selectedAreaId = sub.id

        // Track recent partitions (max 6)
        let rec = RecentPartition(parentName: sub.parentName, subName: sub.name, areaId: sub.id)
        config.recentPartitions.removeAll { $0.areaId == sub.id }
        config.recentPartitions.insert(rec, at: 0)
        if config.recentPartitions.count > 6 {
            config.recentPartitions = Array(config.recentPartitions.prefix(6))
        }

        guard var acc = currentAccount else { return }
        do {
            try await api.updateArea(roomId: acc.roomId, areaId: sub.id, csrf: acc.csrf)
            acc.lastAreaId = sub.id
            acc.lastAreaParent = sub.parentName
            acc.lastAreaSub = sub.name
            currentAccount = acc
            config.users[acc.uid] = acc
            saveConfig()
            showToast("分区已切换为「\(sub.parentName) · \(sub.name)」")
        } catch {
            saveConfig()
            showToast(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Start / Stop Live
    func startLive() async {
        guard let acc = currentAccount else {
            startQRLogin()
            return
        }
        let areaId = selectedAreaId.isEmpty ? "235" : selectedAreaId
        isTogglingLive = true
        defer { isTogglingLive = false }

        // Save unsaved title automatically before going live
        if hasUnsavedTitle {
            try? await api.updateTitle(roomId: acc.roomId, title: roomTitle.trimmingCharacters(in: .whitespacesAndNewlines), csrf: acc.csrf)
        }

        do {
            let bundle = try await api.startLive(roomId: acc.roomId, areaId: areaId, csrf: acc.csrf, uid: acc.uid)
            streamBundle = bundle
            isLive = true
            startLiveTimer(fromString: nil)
            showToast("开播成功！推流码已就绪", icon: "dot.radiowaves.left.and.right")

            if danmuState == .disconnected {
                danmuClient.connect(roomId: acc.roomId, uid: Int64(acc.uid) ?? 0)
            }
        } catch let BiliAPIError.faceAuthRequired(code, qrURL) {
            faceAuthPrompt = FaceAuthPrompt(code: code, qrURL: qrURL)
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func stopLive() async {
        guard let acc = currentAccount else { return }
        isTogglingLive = true
        defer { isTogglingLive = false }

        do {
            try await api.stopLive(roomId: acc.roomId, csrf: acc.csrf)
            isLive = false
            streamBundle = nil
            stopLiveTimer()
            showToast("直播已结束", icon: "stop.circle.fill")
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    func stopLiveSynchronouslyForQuit() {
        guard isLive, let acc = currentAccount else { return }
        let sem = DispatchSemaphore(value: 0)
        Task.detached { [api] in
            try? await api.stopLive(roomId: acc.roomId, csrf: acc.csrf)
            sem.signal()
        }
        _ = sem.wait(timeout: .now() + 4.0)
    }

    // MARK: - Live Timer
    private func startLiveTimer(fromString liveTimeStr: String?) {
        stopLiveTimer()
        var start = Date()
        if let str = liveTimeStr, !str.isEmpty, str != "0000-00-00 00:00:00" {
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyy-MM-dd HH:mm:ss"
            fmt.timeZone = TimeZone(identifier: "Asia/Shanghai")
            if let parsed = fmt.date(from: str) {
                start = parsed
            }
        }
        liveStartDate = start
        updateDurationText()
        liveTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateDurationText()
            }
        }
    }

    private func stopLiveTimer() {
        liveTimer?.invalidate()
        liveTimer = nil
        liveStartDate = nil
        liveDurationText = "00:00:00"
    }

    private func updateDurationText() {
        guard let start = liveStartDate else {
            liveDurationText = "00:00:00"
            return
        }
        let elapsed = max(0, Int(Date().timeIntervalSince(start)))
        let h = elapsed / 3600
        let m = (elapsed % 3600) / 60
        let s = elapsed % 60
        liveDurationText = String(format: "%02d:%02d:%02d", h, m, s)
    }

    // MARK: - Danmu Control
    func toggleDanmuConnection() {
        guard let acc = currentAccount else { return }
        if danmuState == .disconnected {
            danmuClient.connect(roomId: acc.roomId, uid: Int64(acc.uid) ?? 0)
        } else {
            danmuClient.stop()
        }
    }

    func clearDanmu() {
        danmuMessages.removeAll()
    }

    func sendDanmuMessage() async {
        guard let acc = currentAccount else { return }
        let msg = danmuInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !msg.isEmpty else { return }

        isSendingDanmu = true
        defer { isSendingDanmu = false }

        do {
            try await api.sendDanmu(roomId: acc.roomId, message: msg, csrf: acc.csrf)
            danmuInput = ""
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }
}
