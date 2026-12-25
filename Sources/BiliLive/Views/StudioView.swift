import SwiftUI

struct StudioView: View {
    @ObservedObject var vm: AppViewModel
    @State private var showPartitionPicker = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroLiveBanner
                if vm.isLive, let bundle = vm.streamBundle {
                    quickStreamStrip(bundle)
                }
                roomConfigCard
                announcementCard
            }
            .padding(24)
        }
        .sheet(isPresented: $showPartitionPicker) {
            PartitionPickerSheet(vm: vm, isPresented: $showPartitionPicker)
        }
    }

    // MARK: - Hero Live Banner
    private var heroLiveBanner: some View {
        StudioCard(padding: 20) {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        LiveStatusBadge(isLive: vm.isLive)

                        if vm.isLive {
                            Label(vm.liveDurationText, systemImage: "clock.fill")
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }

                        if vm.onlineCount > 0 {
                            Label("\(vm.onlineCount) 人气", systemImage: "flame.fill")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.orange)
                        }
                    }

                    Text(vm.roomTitle.isEmpty ? "尚未设置直播标题" : vm.roomTitle)
                        .font(.system(size: 20, weight: .bold))
                        .lineLimit(1)

                    HStack(spacing: 12) {
                        if let acc = vm.currentAccount {
                            Label("房间号 \(acc.roomId)", systemImage: "tv")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }

                        if !vm.selectedParentName.isEmpty && !vm.selectedSubName.isEmpty {
                            Label("\(vm.selectedParentName) · \(vm.selectedSubName)", systemImage: "tag.fill")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(BiliTheme.cyan)
                        }
                    }
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 10) {
                    Button {
                        Task {
                            if vm.isLive {
                                await vm.stopLive()
                            } else {
                                await vm.startLive()
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if vm.isTogglingLive {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            } else {
                                Image(systemName: vm.isLive ? "stop.fill" : "play.fill")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            Text(vm.isLive ? "结束直播" : "开始直播")
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(vm.isLive ? BiliTheme.liveGradient : BiliTheme.pinkGradient)
                        )
                        .shadow(color: (vm.isLive ? BiliTheme.liveRed : BiliTheme.pink).opacity(0.32), radius: 10, x: 0, y: 4)
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.isTogglingLive)

                    HStack(spacing: 8) {
                        Button {
                            Task { await vm.syncRoomAndUser(silent: false) }
                        } label: {
                            Label(vm.isSyncingRoom ? "同步中..." : "同步房间", systemImage: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(vm.isSyncingRoom)

                        Button {
                            vm.openLiveRoomInBrowser()
                        } label: {
                            Label("打开网页", systemImage: "safari")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }
        }
    }

    // MARK: - Quick Stream Keys Strip (Visible when Live)
    private func quickStreamStrip(_ bundle: LiveStreamBundle) -> some View {
        StudioCard(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("推流已就绪 · 快速复制至 OBS", systemImage: "bolt.horizontal.circle.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(BiliTheme.pink)
                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            vm.revealStreamKeys.toggle()
                        }
                    } label: {
                        Label(vm.revealStreamKeys ? "隐藏推流码" : "显示明文", systemImage: vm.revealStreamKeys ? "eye.slash" : "eye")
                            .font(.system(size: 11.5))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if vm.isOBSInstalled {
                        Button {
                            vm.openOBS()
                        } label: {
                            Label("打开 OBS", systemImage: "video.fill")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(BiliTheme.cyan)
                        .controlSize(.small)
                    }

                    Button("更多线路") {
                        vm.selectedTab = .streamKeys
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(BiliTheme.pink)
                }

                HStack(spacing: 12) {
                    SecretCopyRow(
                        title: "服务器地址 (RTMP)",
                        value: bundle.rtmp1.addr,
                        masked: !vm.revealStreamKeys
                    ) {
                        vm.copyToClipboard(bundle.rtmp1.addr, label: "服务器地址")
                    }

                    SecretCopyRow(
                        title: "推流密钥 (Stream Key)",
                        value: bundle.rtmp1.code,
                        masked: !vm.revealStreamKeys
                    ) {
                        vm.copyToClipboard(bundle.rtmp1.code, label: "推流密钥")
                    }
                }
            }
        }
    }

    // MARK: - Room Title & Partition Card
    private var roomConfigCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("直播间设置")
                    .font(.system(size: 15, weight: .semibold))

                // Title
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("直播标题")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(vm.roomTitle.count)/40")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }

                    HStack(spacing: 10) {
                        TextField("输入吸引人的直播标题...", text: $vm.roomTitle)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13.5))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Color.primary.opacity(0.045))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(vm.hasUnsavedTitle ? BiliTheme.pink.opacity(0.55) : Color.primary.opacity(0.08), lineWidth: 1)
                            )
                            .onSubmit {
                                Task { await vm.saveTitle() }
                            }

                        Button {
                            Task { await vm.saveTitle() }
                        } label: {
                            Text("保存标题")
                                .font(.system(size: 12.5, weight: .semibold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(vm.hasUnsavedTitle ? BiliTheme.pink : .secondary)
                        .disabled(!vm.hasUnsavedTitle)
                    }
                }

                Divider().opacity(0.5)

                // Partition Picker
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("直播分区")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if !vm.selectedAreaId.isEmpty {
                            Text("ID: \(vm.selectedAreaId)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    HStack(spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "square.grid.2x2.fill")
                                .foregroundStyle(BiliTheme.cyan)
                            if vm.selectedParentName.isEmpty {
                                Text("点击选择直播分区")
                                    .foregroundStyle(.secondary)
                            } else {
                                Text(vm.selectedParentName)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.tertiary)
                                Text(vm.selectedSubName)
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        .font(.system(size: 13.5))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color.primary.opacity(0.045))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            Task { await vm.loadPartitionsIfNeeded() }
                            showPartitionPicker = true
                        }

                        Button("选择分区") {
                            Task { await vm.loadPartitionsIfNeeded() }
                            showPartitionPicker = true
                        }
                        .buttonStyle(.bordered)
                    }

                    // Recent Partitions Quick Pills
                    if !vm.config.recentPartitions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Text("最近常用")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.tertiary)
                                ForEach(vm.config.recentPartitions) { recent in
                                    let isSelected = recent.areaId == vm.selectedAreaId
                                    Button {
                                        let sub = PartitionSub(
                                            id: recent.areaId,
                                            name: recent.subName,
                                            parentId: "",
                                            parentName: recent.parentName
                                        )
                                        Task { await vm.selectPartition(sub) }
                                    } label: {
                                        Text("\(recent.parentName) · \(recent.subName)")
                                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(
                                                Capsule()
                                                    .fill(isSelected ? BiliTheme.pink.opacity(0.16) : Color.primary.opacity(0.05))
                                            )
                                            .foregroundStyle(isSelected ? BiliTheme.pink : .secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Room Announcement Card
    private var announcementCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("主播公告")
                        .font(.system(size: 15, weight: .semibold))
                    Spacer()
                    Button {
                        Task { await vm.saveAnnouncement() }
                    } label: {
                        Text("更新公告")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(vm.hasUnsavedAnnouncement ? BiliTheme.pink : .secondary)
                    .controlSize(.small)
                    .disabled(!vm.hasUnsavedAnnouncement)
                }

                TextEditor(text: $vm.roomAnnouncement)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(minHeight: 74, maxHeight: 110)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(Color.primary.opacity(0.045))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
            }
        }
    }
}

// MARK: - Searchable Two-Column Partition Picker Sheet
struct PartitionPickerSheet: View {
    @ObservedObject var vm: AppViewModel
    @Binding var isPresented: Bool

    @State private var searchText = ""
    @State private var activeParentId: String = ""

    private var allSubs: [PartitionSub] {
        vm.partitions.flatMap { $0.list }
    }

    private var filteredSubs: [PartitionSub] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            return allSubs.filter {
                $0.name.lowercased().contains(q) || $0.parentName.lowercased().contains(q)
            }
        }
        if let parent = vm.partitions.first(where: { $0.id == activeParentId }) ?? vm.partitions.first {
            return parent.list
        }
        return []
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header + Search
            VStack(spacing: 12) {
                HStack {
                    Text("选择直播分区")
                        .font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button {
                        Task { await vm.loadPartitionsIfNeeded(force: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 13))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("刷新全部分区列表")

                    Button {
                        isPresented = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 19))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜索分区名称（如：单机游戏、学习、编程、闲聊）...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
            }
            .padding(18)

            Divider()

            if vm.partitions.isEmpty {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在加载 B 站直播分区...")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                // Flat search results
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        ForEach(filteredSubs) { sub in
                            partitionChip(sub, showParent: true)
                        }
                    }
                    .padding(18)
                }
            } else {
                // Two-pane category browser
                HStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(vm.partitions) { parent in
                                let isActive = (activeParentId.isEmpty ? vm.partitions.first?.id : activeParentId) == parent.id
                                Button {
                                    activeParentId = parent.id
                                } label: {
                                    HStack {
                                        Text(parent.name)
                                            .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                                            .lineLimit(1)
                                        Spacer()
                                        Text("\(parent.list.count)")
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(isActive ? BiliTheme.pink.opacity(0.16) : Color.clear)
                                    )
                                    .foregroundStyle(isActive ? BiliTheme.pink : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(10)
                    }
                    .frame(width: 170)
                    .background(Color.primary.opacity(0.025))

                    Divider()

                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                            ForEach(filteredSubs) { sub in
                                partitionChip(sub, showParent: false)
                            }
                        }
                        .padding(16)
                    }
                }
            }
        }
        .frame(width: 620, height: 470)
        .onAppear {
            if let matched = vm.partitions.first(where: { $0.name == vm.selectedParentName }) {
                activeParentId = matched.id
            } else if let first = vm.partitions.first {
                activeParentId = first.id
            }
        }
    }

    private func partitionChip(_ sub: PartitionSub, showParent: Bool) -> some View {
        let isSelected = sub.id == vm.selectedAreaId
        return Button {
            isPresented = false
            Task { await vm.selectPartition(sub) }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(sub.name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                if showParent {
                    Text(sub.parentName)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? BiliTheme.pink.opacity(0.16) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(isSelected ? BiliTheme.pink.opacity(0.55) : Color.primary.opacity(0.07), lineWidth: 1)
            )
            .foregroundStyle(isSelected ? BiliTheme.pink : .primary)
        }
        .buttonStyle(.plain)
    }
}
