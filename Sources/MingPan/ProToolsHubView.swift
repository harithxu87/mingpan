import AppKit
import MingPanCore
import SwiftUI

struct ProToolsHubView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = ProToolsHubStore()
    @State private var searchText = ""
    @State private var pendingApp: ProToolApp?
    @State private var folderLoading = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline()
            HStack(spacing: 0) {
                sidebar
                Hairline()
                    .frame(width: 1)
                detail
            }
        }
        .frame(width: 1040, height: 740)
        .task(id: store.tool) {
            await store.load(store.tool)
        }
        .confirmationDialog(
            L10n.string("卸载应用"),
            isPresented: Binding(
                get: { pendingApp != nil },
                set: { if !$0 { pendingApp = nil } }
            ),
            presenting: pendingApp
        ) { app in
            Button(L10n.string("移入废纸篓"), role: .destructive) {
                Task { await store.moveAppToTrash(app) }
            }
            Button(L10n.string("取消"), role: .cancel) {}
        } message: { app in
            Text(L10n.format("将把「%@」和 %d 个相关路径移入废纸篓。不会永久删除。", app.name, app.related.count))
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .padding(9)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.brand.opacity(0.12))
                )
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(L10n.string("专业工具箱"))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(L10n.string("专业"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.brand.opacity(0.12)))
                }
                Text(L10n.string("应用、文件夹、开发数据、快照和后台状态，都集中在这里查看。"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button {
                Task { await store.refreshCurrent() }
            } label: {
                Label(L10n.string("刷新"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(SecondaryButtonStyle())
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .help(L10n.string("关闭"))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(ProToolsHubStore.Tool.allCases) { tool in
                    Button {
                        store.tool = tool
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 18)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tool.title)
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(tool.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(store.tool == tool ? Theme.brand.opacity(0.12) : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(store.tool == tool ? Color.primary : Color.secondary)
                    .accessibilityLabel(tool.title)
                }
            }
            .padding(12)
        }
        .frame(width: 230)
        .background(Theme.canvas)
    }

    @ViewBuilder
    private var detail: some View {
        switch store.tool {
        case .appUninstall:
            appUninstallView
        case .folderMap:
            folderMapView
        case .developer:
            developerView
        case .snapshots:
            snapshotsView
        case .processes:
            processesView
        case .startup:
            startupView
        case .iosBackups:
            iosBackupsView
        }
    }

    private var appUninstallView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("应用与卸载"),
                L10n.string("只列出 /Applications 和 ~/Applications 中的应用。相关容器和缓存会在卸载前展示，默认移到废纸篓。")
            )
            TextField(L10n.string("搜索应用、Bundle ID 或路径"), text: $searchText)
                .textFieldStyle(.roundedBorder)
            if store.isLoadingApps {
                loadingRow(L10n.string("正在读取已安装应用…"))
            } else if let error = store.appError {
                RiskCallout(risk: .caution, text: error)
            } else if let status = store.appStatus {
                RiskCallout(risk: .safe, text: status)
            }
            let filtered = store.apps.filter { app in
                searchText.isEmpty
                    || app.name.localizedCaseInsensitiveContains(searchText)
                    || app.bundleIdentifier.localizedCaseInsensitiveContains(searchText)
                    || app.path.localizedCaseInsensitiveContains(searchText)
            }
            if filtered.isEmpty && !store.isLoadingApps {
                emptyState(L10n.string("没有找到应用"), L10n.string("可以清空搜索词，或重新刷新。"))
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(filtered) { app in
                            appRow(app)
                        }
                    }
                }
            }
            if let app = store.selectedApp {
                appDetail(app)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private func appRow(_ app: ProToolApp) -> some View {
        Button {
            store.selectedAppID = app.id
        } label: {
            HStack(spacing: 11) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                    .resizable()
                    .frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.name)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(app.bundleIdentifier)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(ByteText.string(app.totalBytes))
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                    Text(L10n.format("应用 %@ · 数据 %@", ByteText.string(app.appBytes), ByteText.string(app.relatedBytes)))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(store.selectedAppID == app.id ? Theme.brand.opacity(0.12) : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        store.selectedAppID == app.id ? Theme.brand.opacity(0.3) : Theme.hairline,
                        lineWidth: 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.format("应用 %@ · 数据 %@", app.name, ByteText.string(app.relatedBytes)))
    }

    private func appDetail(_ app: ProToolApp) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(app.name)
                    .font(.system(size: 13, weight: .semibold))
                Text(app.bundleIdentifier)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.string("在访达中显示")) { store.reveal(app.path) }
                    .buttonStyle(SecondaryButtonStyle())
                Button {
                    pendingApp = app
                } label: {
                    Label(L10n.string("移入废纸篓…"), systemImage: "trash")
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(app.related.isEmpty && app.appBytes == 0)
            }
            if app.related.isEmpty {
                Text(L10n.string("没有发现按 Bundle ID 或应用名匹配的额外数据。"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } else {
                Text(L10n.format("相关路径（%d）", app.related.count))
                    .font(.system(size: 11, weight: .semibold))
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(app.related) { related in
                            HStack(spacing: 8) {
                                Text(related.label)
                                    .font(.system(size: 10.5))
                                    .frame(width: 170, alignment: .leading)
                                Text(related.kind.title)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 130, alignment: .leading)
                                Text(related.path)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 0)
                                Text(ByteText.string(related.bytes))
                                    .font(.system(size: 10))
                                    .monospacedDigit()
                                Button {
                                    store.reveal(related.path)
                                } label: {
                                    Image(systemName: "folder")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .frame(maxHeight: 160)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private var folderMapView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("大文件夹地图"),
                L10n.string("从用户目录、应用程序或资源库开始，逐层查看文件夹占用。只读，不提供删除。")
            )
            HStack(spacing: 8) {
                Button {
                    Task {
                        folderLoading = true
                        await store.goUpFolder()
                        folderLoading = false
                    }
                } label: {
                    Label(L10n.string("上级"), systemImage: "chevron.left")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.folderHistory.count <= 1)
                Menu {
                    ForEach(store.folderRoots, id: \.1.path) { title, url in
                        Button(title) {
                            Task { await store.selectRoot(url) }
                        }
                    }
                } label: {
                    Label(L10n.string("根目录"), systemImage: "folder")
                }
                .menuStyle(.borderlessButton)
                Spacer(minLength: 0)
                if folderLoading || store.isLoadingFolders {
                    ProgressView().controlSize(.small)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(store.folderHistory, id: \.path) { url in
                        Text(url.lastPathComponent)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        if url.path != store.folderHistory.last?.path {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
            if store.isLoadingFolders {
                loadingRow(L10n.string("正在计算文件夹大小…"))
            } else if store.folderEntries.isEmpty {
                emptyState(L10n.string("这个文件夹为空或不可读"), L10n.string("可以返回上级，或换一个根目录。"))
            } else {
                let maximum = max(store.folderEntries.first?.bytes ?? 1, 1)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(store.folderEntries) { entry in
                            Button {
                                if entry.isDirectory {
                                    Task { await store.openFolder(entry) }
                                } else {
                                    store.reveal(entry.path)
                                }
                            } label: {
                                HStack(spacing: 9) {
                                    Image(systemName: entry.isDirectory ? "folder.fill" : "doc.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(entry.isDirectory ? Theme.brand : Color.secondary)
                                        .frame(width: 18)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.name)
                                            .font(.system(size: 12))
                                            .lineLimit(1)
                                        GeometryReader { geometry in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(Theme.hairline)
                                                Capsule()
                                                    .fill(Theme.brand.opacity(0.45))
                                                    .frame(width: max(4, geometry.size.width * CGFloat(entry.bytes) / CGFloat(maximum)))
                                            }
                                        }
                                        .frame(height: 3)
                                    }
                                    Spacer(minLength: 8)
                                    Text(ByteText.string(entry.bytes))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Theme.card)
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var developerView: some View {
        let results = model.results.filter {
            $0.rule.category == .developer && !$0.items.isEmpty
        }
        let total = results.reduce(Int64(0)) { $0 + $1.totalBytes }
        return VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("开发工具清理"),
                L10n.string("这里不再重复扫描，直接复用当前清理扫描结果；具体清理仍在清理页面确认。")
            )
            if results.isEmpty && model.isScanning {
                loadingRow(L10n.string("主扫描正在运行…"))
            } else if results.isEmpty {
                emptyState(L10n.string("没有找到开发工具数据"), L10n.string("先回到清理页重新扫描，再回来查看。"))
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.format("开发工具合计 %@", ByteText.string(total)))
                            .font(.system(size: 13, weight: .semibold))
                        Text(L10n.format("%d 条开发工具规则", results.count))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        model.usesGuidedCleanup = false
                        model.filter = .category(.developer)
                        model.activeSheet = nil
                    } label: {
                        Label(L10n.string("打开清理页"), systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(results) { result in
                            HStack(spacing: 9) {
                                Image(systemName: result.rule.symbolName)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.brand)
                                    .frame(width: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(result.rule.title)
                                        .font(.system(size: 12, weight: .medium))
                                    Text(result.rule.why)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 8)
                                Text(ByteText.string(result.totalBytes))
                                    .font(.system(size: 11))
                                    .monospacedDigit()
                            }
                            .padding(9)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.card)
                            )
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var snapshotsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("APFS 快照与可清除空间"),
                L10n.string("本地时间机器快照会占用空间，但由系统管理。这里只读，不直接删除快照。")
            )
            if store.isLoadingSnapshots {
                loadingRow(L10n.string("正在读取本地快照…"))
            } else {
                if let space = store.diskSpace {
                    HStack(spacing: 8) {
                        metricCard(L10n.string("已用"), ByteText.string(space.usedBytes))
                        metricCard(L10n.string("可用"), ByteText.string(space.freeBytes))
                        metricCard(L10n.string("可清除"), ByteText.string(space.purgeableBytes))
                    }
                }
                if store.snapshots.isEmpty {
                    emptyState(L10n.string("没有本地快照"), L10n.string("时间机器未配置，或当前没有本地快照。"))
                } else {
                    Text(L10n.format("本地快照（%d）", store.snapshots.count))
                        .font(.system(size: 11, weight: .semibold))
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(store.snapshots) { snapshot in
                                HStack(spacing: 8) {
                                    Image(systemName: "clock.arrow.circlepath")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.brand)
                                    Text(snapshot.name)
                                        .font(.system(size: 11))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    if snapshot.isSystemUpdate {
                                        Text(L10n.string("系统更新"))
                                            .font(.system(size: 9))
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(snapshot.date?.formatted(date: .abbreviated, time: .shortened) ?? "—")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(8)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Theme.card)
                                )
                            }
                        }
                    }
                    .frame(maxHeight: 230)
                }
                Text(L10n.string("快照由时间机器管理；可在“系统设置 → 通用 → 时间机器”中查看和删除。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var processesView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("磁盘占用进程"),
                L10n.string("列出已删除但仍被进程打开的文件（lsof +L1）。这些文件可能让“删除后空间没有回来”。只读。")
            )
            if store.isLoadingProcesses {
                loadingRow(L10n.string("正在读取进程占用…"))
            } else if store.deletedOpenFiles.isEmpty {
                emptyState(L10n.string("没有发现已删除但仍被占用的文件"), L10n.string("如果有进程大量写盘，可以重新刷新再查看。"))
            } else {
                let total = store.deletedOpenFiles.reduce(Int64(0)) { $0 + $1.bytes }
                Text(L10n.format("已删除但仍占用 %@，共 %d 个文件", ByteText.string(total), store.deletedOpenFiles.count))
                    .font(.system(size: 12, weight: .semibold))
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(store.deletedOpenFiles) { file in
                            HStack(spacing: 8) {
                                Text(file.processName)
                                    .font(.system(size: 11, weight: .medium))
                                    .frame(width: 90, alignment: .leading)
                                Text("PID \(file.pid)")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 70, alignment: .leading)
                                Text(file.fd)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 30, alignment: .leading)
                                Text(file.path)
                                    .font(.system(size: 10))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text(ByteText.string(file.bytes))
                                    .font(.system(size: 10))
                                    .monospacedDigit()
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Theme.card)
                            )
                        }
                    }
                }
                Text(L10n.string("释放空间通常需要退出对应进程，或重启。明盘不会结束进程。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var startupView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("启动项与后台代理"),
                L10n.string("列出用户和本机 LaunchAgent / LaunchDaemon。只读；禁用后台服务风险较高，建议先确认来源。")
            )
            if store.isLoadingStartup {
                loadingRow(L10n.string("正在读取启动项…"))
            } else if store.startupItems.isEmpty {
                emptyState(L10n.string("没有发现启动项"), L10n.string("用户和 /Library 下没有可读取的 LaunchAgent / LaunchDaemon。"))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(store.startupItems) { item in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: "power")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.brand)
                                    .frame(width: 16)
                                    .padding(.top, 2)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(item.label)
                                            .font(.system(size: 12, weight: .medium))
                                        Text(item.scope.title)
                                            .font(.system(size: 9))
                                            .foregroundStyle(.secondary)
                                    }
                                    if let executable = item.executable {
                                        Text(executable)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    HStack(spacing: 8) {
                                        if item.runAtLoad { Text(L10n.string("登录时运行")) }
                                        if item.keepAlive { Text(L10n.string("保持运行")) }
                                        Text(item.scope == .localDaemon
                                            ? L10n.string("root 后台服务")
                                            : L10n.string("用户后台代理"))
                                    }
                                    .font(.system(size: 9))
                                    .foregroundStyle(.tertiary)
                                }
                                Spacer(minLength: 4)
                                Button {
                                    store.reveal(item.path)
                                } label: {
                                    Image(systemName: "folder")
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(9)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.card)
                            )
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private var iosBackupsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                L10n.string("iOS 备份"),
                L10n.string("列出本机 MobileSync 里的 iPhone / iPad 备份。备份属于个人数据，这里只读并打开 Finder 位置。")
            )
            if store.isLoadingBackups {
                loadingRow(L10n.string("正在读取 iOS 备份…"))
            } else if store.iosBackups.isEmpty {
                emptyState(L10n.string("没有找到 iOS 备份"), L10n.string("~/Library/Application Support/MobileSync/Backup 下没有带 Info.plist 的备份。"))
            } else {
                let total = store.iosBackups.reduce(Int64(0)) { $0 + $1.bytes }
                Text(L10n.format("%d 个备份，共 %@", store.iosBackups.count, ByteText.string(total)))
                    .font(.system(size: 12, weight: .semibold))
                ScrollView {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(store.iosBackups) { backup in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: "iphone")
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.brand)
                                    .frame(width: 18)
                                    .padding(.top, 1)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(backup.deviceName)
                                            .font(.system(size: 12, weight: .medium))
                                        if backup.isEncrypted {
                                            Label(L10n.string("已加密"), systemImage: "lock.fill")
                                                .font(.system(size: 9))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Text([backup.productName, backup.productVersion].compactMap { $0 }.joined(separator: " · "))
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                    Text(L10n.format("最后备份：%@", backup.lastBackup?.formatted(date: .abbreviated, time: .shortened) ?? "—"))
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(ByteText.string(backup.bytes))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                    Button {
                                        store.reveal(backupPath(backup))
                                    } label: {
                                        Text(L10n.string("在访达中显示"))
                                            .font(.system(size: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(9)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.card)
                            )
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    private func backupPath(_ backup: ProToolIOSBackup) -> String {
        store.homeURL
            .appendingPathComponent("Library/Application Support/MobileSync/Backup", isDirectory: true)
            .appendingPathComponent(backup.directoryName, isDirectory: true)
            .path
    }

    // MARK: - Shared UI

    private func sectionHeader(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loadingRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    private func emptyState(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "tray")
                .font(.system(size: 13, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private func metricCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .monospacedDigit()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.card)
        )
    }
}
