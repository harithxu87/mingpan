import AppKit
import MingPanCore
import SwiftUI

struct SystemDataSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    @StateObject private var store = SystemDataStore()
    @State private var leftoverFilter: SystemDataRecommendation?
    @State private var showAerialSheet = false
    @State private var showDockerSheet = false
    @State private var showCleanupSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if store.isLoading, store.report == nil {
                loading
            } else if let report = store.report {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        overview(report)
                        if let message = store.successMessage {
                            successBanner(message)
                        }
                        if let message = store.errorMessage {
                            RiskCallout(risk: .caution, text: message)
                        }
                        if !store.isLoading,
                           report.entries.contains(where: { $0.permissionDenied || $0.isIncomplete }) {
                            permissionReadBanner
                        }
                        leftoverSummary(report)
                        leftoverCleanupBar
                        leftoverSections(report)
                        systemEntries(report)
                    }
                    .padding(.bottom, 4)
                }
            } else if let message = store.errorMessage {
                RiskCallout(risk: .caution, text: message)
                Spacer(minLength: 0)
            } else {
                loading
            }

            if store.canAdminTrash {
                adminFallbackBanner
            }

            footer
        }
        .padding(24)
        .frame(width: 900, height: 740)
        .background(Theme.canvas)
        .task { await store.scanIfNeeded() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard store.permissionRefreshPending else { return }
            store.permissionRefreshPending = false
            Task { await store.scan() }
        }
        .sheet(isPresented: $showAerialSheet) {
            AerialAnalysisSheet()
        }
        .sheet(isPresented: $showDockerSheet) {
            DockerAnalysisSheet()
        }
        .sheet(isPresented: $showCleanupSheet) {
            SystemDataCleanupSheet(
                candidates: store.selectedCandidates,
                bytes: store.selectedBytes,
                onConfirm: {
                    showCleanupSheet = false
                    Task { await store.trashSelected() }
                },
                onCancel: { showCleanupSheet = false }
            )
        }
        .alert(L10n.string("需要管理员权限"), isPresented: $store.showsAdminFallbackPrompt) {
            Button(L10n.string("以管理员身份移到废纸篓")) {
                Task { await store.adminTrashFailed() }
            }
            Button(L10n.string("去授权")) {
                showCleanupSheet = false
                openFullDiskAccess()
            }
            Button(L10n.string("取消"), role: .cancel) {}
        } message: {
            Text(L10n.format("有 %d 项受 macOS 应用数据权限保护，未能正常移到废纸篓。可以以管理员身份移动，或授权完全磁盘访问权限后重试。", store.adminFallbackPaths.count))
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.brand.opacity(0.1))
                Image(systemName: "chart.pie")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 40, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("系统数据与卸载残留")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("专业")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(Theme.brand.opacity(0.1)))
                }
                Text("分析已卸载应用残留，按可安全清理和需确认勾选后移到废纸篓；System Data 大项链接到对应清理入口。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(L10n.string("关闭"))
            .accessibilityLabel(L10n.string("关闭"))
        }
    }

    private var loading: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 70)
            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.1))
                Image(systemName: "chart.pie.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 56, height: 56)

            VStack(spacing: 4) {
                Text("正在分析 System Data 和已安装应用…")
                    .font(.system(size: 13.5, weight: .semibold))
                Text("会测量用户资源库和部分系统目录，可能需要几十秒。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.string("预估分析进度"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    Text("\(Int(store.scanProgress * 100))%")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.brand)
                }
                ProgressView(value: store.scanProgress)
                    .progressViewStyle(.linear)
                    .tint(Theme.brand)
                Text(L10n.string("进度为基于耗时的估算；大目录可能需要更久。"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .padding(16)
            .frame(width: 380)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            Spacer(minLength: 70)
        }
        .frame(maxWidth: .infinity)
    }

    private func overview(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("System Data 是系统分类，不是单个目录。大项在下方只读列出并链接到清理页或专项工具；卸载残留可在这里直接勾选并移到废纸篓。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(L10n.format(
                "已安装应用 %d 个 · 卸载候选 %d 个 · %@",
                report.installedAppCount,
                report.leftovers.count,
                report.scannedAt.formatted(date: .omitted, time: .shortened)
            ))
            .font(.system(size: 10.5))
            .foregroundStyle(.tertiary)
            .monospacedDigit()
        }
    }

    private func leftoverSummary(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("卸载残留清理")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(L10n.string("推荐先处理可安全项"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(L10n.string("点击卡片筛选"))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            HStack(spacing: 10) {
                SystemDataStatCard(
                    icon: "checkmark.seal.fill",
                    title: L10n.string("可安全清理"),
                    count: report.safeLeftovers.count,
                    bytes: report.safeLeftoverBytes,
                    color: Theme.brand,
                    isActive: leftoverFilter == .safe,
                    action: {
                        leftoverFilter = leftoverFilter == .safe ? nil : .safe
                    }
                )
                SystemDataStatCard(
                    icon: "exclamationmark.triangle.fill",
                    title: L10n.string("需确认"),
                    count: report.confirmLeftovers.count,
                    bytes: report.confirmLeftoverBytes,
                    color: Theme.caution,
                    isActive: leftoverFilter == .confirm,
                    action: {
                        leftoverFilter = leftoverFilter == .confirm ? nil : .confirm
                    }
                )
                SystemDataStatCard(
                    icon: "checkmark.square.fill",
                    title: L10n.string("已选择"),
                    count: store.selectedCandidates.count,
                    bytes: store.selectedBytes,
                    color: .secondary,
                    isActive: false,
                    action: {}
                )
            }

            Text("可安全清理 = 未安装应用的缓存、窗口状态、HTTP/WebKit 数据，可重新生成；需确认 = 容器、共享容器、应用支持、偏好设置、应用脚本，可能含离线视频、文档或账号数据。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("候选只表示没有匹配到当前已安装应用的 Bundle ID；helper、插件、CLI 或共享组件可能误判。没有匹配已安装应用的残留才可以移到废纸篓。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var leftoverCleanupBar: some View {
        HStack(spacing: 8) {
            Text(L10n.format("已选择 %d 个 · %@", store.selectedCandidates.count, ByteText.string(store.selectedBytes)))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer(minLength: 8)
            Button {
                store.selectAllSafe()
            } label: {
                Text(L10n.string("选中全部可安全项"))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.safeCandidates.isEmpty)
            Button {
                store.clearSelection()
            } label: {
                Text(L10n.string("清除选择"))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.selectedCandidateIDs.isEmpty)
            Button {
                showCleanupSheet = true
            } label: {
                HStack(spacing: 6) {
                    if store.isCleaning {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "trash")
                    }
                    Text(L10n.string("移到废纸篓"))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(store.selectedCandidates.isEmpty || store.isCleaning || store.isLoading)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private func leftoverSections(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if leftoverFilter != .confirm {
                leftoverSection(
                    title: L10n.string("可安全清理"),
                    note: L10n.string("未安装应用的缓存、窗口状态、HTTP/WebKit 数据；默认已选中，可重新生成。"),
                    candidates: report.safeLeftovers,
                    color: Theme.brand
                )
            }
            if leftoverFilter != .safe {
                leftoverSection(
                    title: L10n.string("需确认"),
                    note: L10n.string("容器、共享容器、应用支持、偏好设置和应用脚本；可能包含离线视频、文档或账号数据，默认不勾选。"),
                    candidates: report.confirmLeftovers,
                    color: Theme.caution
                )
            }
        }
    }

    private func leftoverSection(
        title: String,
        note: String,
        candidates: [AppLeftoverCandidate],
        color: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Circle()
                    .fill(color)
                    .frame(width: 7, height: 7)
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                Text("\(candidates.count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.06)))
                Spacer(minLength: 0)
            }
            Text(note)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if candidates.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .foregroundStyle(color)
                    Text(L10n.string("这一组没有发现候选。"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(candidates.enumerated()), id: \.element.id) { index, candidate in
                        SystemDataLeftoverRow(
                            candidate: candidate,
                            isSelected: store.isSelected(candidate),
                            color: color,
                            onToggle: { store.toggleSelection(candidate) },
                            onReveal: { store.reveal($0) }
                        )
                        if index < candidates.count - 1 {
                            Hairline()
                                .padding(.horizontal, 14)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
            }
        }
    }

    private var adminFallbackBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.caution)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string("部分项目受 macOS 应用数据权限保护"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(L10n.format("有 %d 个路径未能正常移到废纸篓。选择已保留；可以授权完全磁盘访问权限后重试，或以管理员身份移动。", store.adminFallbackPaths.count))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                openFullDiskAccess()
            } label: {
                Text(L10n.string("去授权"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .buttonStyle(.plain)
            Button {
                Task { await store.adminTrashFailed() }
            } label: {
                HStack(spacing: 5) {
                    if store.isCleaning {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.7)
                    } else {
                        Image(systemName: "lock.open")
                    }
                    Text(L10n.string("以管理员身份移到废纸篓"))
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.caution)
            }
            .buttonStyle(.plain)
            .disabled(store.isCleaning)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.caution.opacity(0.075))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.caution.opacity(0.16), lineWidth: 1)
        )
    }

    private var permissionReadBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.open.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.caution)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string("部分受保护目录未能完整读取"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(L10n.string("如需查看或清理其他应用容器，请把「明盘」加入完全磁盘访问权限，或使用管理员方式移动选中的残留。"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button {
                openFullDiskAccess()
            } label: {
                Text(L10n.string("去授权"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.caution.opacity(0.075))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.caution.opacity(0.16), lineWidth: 1)
        )
    }

    private func action(for entry: SystemDataEntry) -> (title: String, run: () -> Void)? {
        switch entry.kind {
        case .appCaches, .logs:
            return (L10n.string("打开清理页"), openCleanup)
        case .dockerImage:
            return (L10n.string("Docker 分析"), { showDockerSheet = true })
        case .systemAssets:
            return (L10n.string("动态壁纸专项"), { showAerialSheet = true })
        default:
            return nil
        }
    }

    private func openCleanup() {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            model.activeSheet = nil
            model.mode = .clean
        }
    }

    private func systemEntries(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("System Data 主要来源")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
                Text(L10n.string("参考"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }

            VStack(spacing: 0) {
                ForEach(Array(report.entries.enumerated()), id: \.element.id) { index, entry in
                    let entryAction = action(for: entry)
                    SystemDataEntryRow(
                        entry: entry,
                        onReveal: { store.reveal(entry.path) },
                        actionTitle: entryAction?.title,
                        onAction: entryAction?.run
                    )
                    if index < report.entries.count - 1 {
                        Hairline()
                            .padding(.horizontal, 14)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            Text("应用缓存和日志会打开主清理页；Docker.raw 由 Docker 分析处理；动态壁纸/屏保由专项工具处理。其余大项为只读参考，避免把已安装应用的数据整目录删除。")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func successBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.brand)
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.brand.opacity(0.07))
        )
    }

    private func openFullDiskAccess() {
        store.permissionRefreshPending = true
        model.openFullDiskAccessSettings()
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Text("分析结果可能与系统分类不完全对齐；以系统和 Finder 为准。")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button {
                Task { await store.scan() }
            } label: {
                HStack(spacing: 6) {
                    if store.isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(L10n.string("重新分析"))
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.isLoading || store.isCleaning)
        }
    }
}

private struct SystemDataStatCard: View {
    let icon: String
    let title: String
    let count: Int
    let bytes: Int64
    let color: Color
    let isActive: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(color.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(count)")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text(ByteText.string(bytes))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(isActive ? 0.12 : 0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        color.opacity(isActive ? 0.55 : 0.12),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct SystemDataEntryRow: View {
    let entry: SystemDataEntry
    let onReveal: () -> Void
    var actionTitle: String? = nil
    var onAction: (() -> Void)? = nil

    private var presentation: (title: String, icon: String, note: String) {
        switch entry.kind {
        case .appCaches:
            return (
                L10n.string("应用缓存"),
                "shippingbox",
                L10n.string("可重建；可在主清理页处理大部分缓存。")
            )
        case .appSupport:
            return (
                L10n.string("应用支持数据"),
                "folder",
                L10n.string("可能包含配置、账号和本地数据，不能整目录删除。")
            )
        case .containers:
            return (
                L10n.string("应用容器"),
                "cube.box",
                L10n.string("沙盒应用的数据；聊天记录、文档和缓存可能混在一起。")
            )
        case .groupContainers:
            return (
                L10n.string("共享容器"),
                "square.stack.3d.up",
                L10n.string("应用共享的数据；通常不是纯缓存。")
            )
        case .developer:
            return (
                L10n.string("开发工具数据"),
                "hammer",
                L10n.string("Xcode、模拟器等开发数据；交给对应工具处理。")
            )
        case .logs:
            return (
                L10n.string("应用日志"),
                "doc.text",
                L10n.string("日志可以重新生成；可在主清理页处理。")
            )
        case .systemAssets:
            return (
                L10n.string("动态壁纸/屏保资源"),
                "photo.on.rectangle.angled",
                L10n.string("Apple 动态壁纸和屏保资源；由动态壁纸专项管理，当前壁纸会保留。")
            )
        case .systemCaches:
            return (
                L10n.string("系统缓存"),
                "gearshape.2",
                L10n.string("系统缓存；不要手动删除。")
            )
        case .systemLogs:
            return (
                L10n.string("系统日志"),
                "doc.text.magnifyingglass",
                L10n.string("系统日志；不要手动删除。")
            )
        case .dockerImage:
            return (
                L10n.string("Docker 磁盘映像"),
                "shippingbox",
                L10n.string("由 Docker 管理；使用 Docker 分析处理，不要手动删除 Docker.raw。")
            )
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.brand.opacity(0.08))
                Image(systemName: presentation.icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 3) {
                Text(presentation.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Text(entry.path)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .help(entry.path)
                Text(presentation.note)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if entry.permissionDenied || entry.isIncomplete {
                    Label("读取不完整，大小可能偏小", systemImage: "exclamationmark.triangle")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.caution)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 5) {
                Text(ByteText.string(entry.bytes))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Button {
                    onReveal()
                } label: {
                    Text(L10n.string("在访达中显示"))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
                if let actionTitle, let onAction {
                    Button {
                        onAction()
                    } label: {
                        Text(actionTitle)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Theme.brand)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private struct SystemDataLeftoverRow: View {
    let candidate: AppLeftoverCandidate
    let isSelected: Bool
    let color: Color
    let onToggle: () -> Void
    let onReveal: (String) -> Void
    @State private var expanded = false

    private var kindTitle: String {
        self.displayKind(candidate.strongestKind)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(spacing: 0) {
                ForEach(candidate.paths) { path in
                    HStack(alignment: .top, spacing: 9) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(displayKind(path.kind))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(path.path)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                        }
                        Spacer(minLength: 6)
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(ByteText.string(path.bytes))
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .monospacedDigit()
                            Button {
                                onReveal(path.path)
                            } label: {
                                Text(L10n.string("在访达中显示"))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(Theme.brand)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .padding(.leading, 4)
            .padding(.top, 4)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                Button {
                    onToggle()
                } label: {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(isSelected ? color : .secondary)
                }
                .buttonStyle(.plain)
                .help(isSelected ? L10n.string("取消选择") : L10n.string("选择"))

                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(color.opacity(0.1))
                    Image(systemName: "shippingbox")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(color)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 3) {
                    Text(candidate.displayName)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    Text(candidate.bundleIdentifier)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(L10n.format("%@ · %d 个位置", kindTitle, candidate.paths.count))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    if let strongest = candidate.paths.first, strongest.isIncomplete || strongest.permissionDenied {
                        Label("部分路径读取不完整", systemImage: "exclamationmark.triangle")
                            .font(.system(size: 10))
                            .foregroundStyle(Theme.caution)
                    }
                }

                Spacer(minLength: 8)

                Text(ByteText.string(candidate.totalBytes))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .disclosureGroupStyle(.automatic)
        .padding(.horizontal, 14)
        .padding(.vertical, 2)
    }

    private func displayKind(_ kind: AppLeftoverKind) -> String {
        switch kind {
        case .container:
            return L10n.string("应用容器")
        case .groupContainer:
            return L10n.string("共享容器")
        case .applicationScript:
            return L10n.string("应用脚本")
        case .cache:
            return L10n.string("缓存")
        case .appSupport:
            return L10n.string("应用支持")
        case .preference:
            return L10n.string("偏好设置")
        case .savedState:
            return L10n.string("窗口状态")
        case .httpStorage:
            return L10n.string("HTTP 存储")
        case .webKit:
            return L10n.string("WebKit 数据")
        }
    }
}

private struct SystemDataCleanupSheet: View {
    @Environment(\.dismiss) private var dismiss
    let candidates: [AppLeftoverCandidate]
    let bytes: Int64
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @State private var acknowledged = false

    private var safeCount: Int {
        candidates.filter { $0.recommendation == .safe }.count
    }

    private var confirmCount: Int {
        candidates.count - safeCount
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.brand.opacity(0.1))
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }
                .frame(width: 40, height: 42)

                VStack(alignment: .leading, spacing: 3) {
                    Text("把卸载残留移到废纸篓")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("不会永久删除，可从废纸篓恢复")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Text(L10n.format("将移动 %d 个残留，预计释放约 %@。", candidates.count, ByteText.string(bytes)))
                .font(.system(size: 13, weight: .semibold))
            Text(L10n.format("其中 %d 个可安全清理，%d 个需确认。", safeCount, confirmCount))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(candidates.prefix(8)) { candidate in
                    Text("• \(candidate.displayName)")
                        .font(.system(size: 11))
                        .lineLimit(1)
                }
                if candidates.count > 8 {
                    Text(L10n.format("…以及另外 %d 个残留", candidates.count - 8))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.card)
            )

            Text("候选只表示没有匹配到当前已安装应用的 Bundle ID。helper、插件或共享组件可能误判；请确认这些目录确实属于已卸载的应用。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle(isOn: $acknowledged) {
                Text("我确认这些是已卸载应用的残留，并愿意把它们移到废纸篓。")
                    .font(.system(size: 11.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.checkbox)

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Button(L10n.string("取消")) {
                    onCancel()
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    onConfirm()
                    dismiss()
                } label: {
                    Label(L10n.string("移到废纸篓"), systemImage: "trash")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!acknowledged)
            }
        }
        .padding(24)
        .frame(width: 580, height: 500)
        .background(Theme.canvas)
    }
}
