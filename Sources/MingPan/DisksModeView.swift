import AppKit
import MingPanCore
import SwiftUI

struct DisksModeView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var store = DiskStore()

    private var visibleVolumes: [DiskVolume] {
        let volumes = store.inventory?.volumes ?? []
        if model.isProfessional { return volumes }
        return volumes.filter { volume in
            !volume.isSupportVolume && (volume.mountPoint != nil || volume.isExternal)
        }
    }

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    startupDiskCard
                    if let target = store.verifyTarget {
                        DiskVerifyPanel(store: store, volume: target)
                    }
                    if let message = store.errorMessage {
                        RiskCallout(risk: .caution, text: message)
                    }
                    volumesSection
                    physicalDisksSection
                    healthNote
                }
                .padding(.horizontal, 26)
                .padding(.top, 22)
                .padding(.bottom, 28)
            }
        }
        .task {
            await store.reload()
        }
        .onDisappear {
            if store.isVerifying {
                store.cancelVerification()
            }
        }
    }

    private var background: some View {
        ZStack {
            Theme.canvas
            LinearGradient(
                colors: [
                    Theme.disk.opacity(0.08),
                    Color.clear,
                    Theme.disk.opacity(0.025)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.disk.opacity(0.13))
                Image(systemName: "internaldrive")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.disk)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                Text("磁盘")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text("查看卷容量、健康状态和只读检查。分区与修复请用磁盘工具。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 10)

            Button {
                store.openDiskUtility()
            } label: {
                Label(L10n.string("打开磁盘工具"), systemImage: "wrench.and.screwdriver")
            }
            .buttonStyle(SecondaryButtonStyle())
            .help(L10n.string("分区、修复和 First Aid 在磁盘工具中完成"))

            Button {
                Task { await store.reload() }
            } label: {
                Label(L10n.string("刷新"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.isLoading)
        }
    }

    private var startupDiskCard: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: "internaldrive.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.disk)
                .frame(width: 48, height: 48)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Theme.disk.opacity(0.1))
                )

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(L10n.string("启动磁盘"))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(L10n.string("macOS 启动卷和用户数据卷"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if let usage = model.diskUsage {
                        Text("\(ByteText.string(usage.usedBytes)) / \(ByteText.string(usage.totalBytes))")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }

                if let usage = model.diskUsage {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous)
                                .fill(Color.primary.opacity(0.08))
                            Capsule(style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Theme.disk, Theme.disk.opacity(0.6)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(4, proxy.size.width * usage.usedFraction))
                        }
                    }
                    .frame(height: 8)

                    Text(L10n.format("已用 %@ · 可用 %@", ByteText.string(usage.usedBytes), ByteText.string(usage.freeBytes)))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else {
                    Text(L10n.string("正在读取磁盘容量…"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
        .help(L10n.string("已用和可用容量按 Finder 和系统设置的口径计算，包含可清除空间。"))
    }

    private var volumesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            DiskSectionTitle(
                icon: "externaldrive",
                title: L10n.string("卷"),
                subtitle: model.isProfessional
                    ? L10n.format("显示全部 %d 个卷", store.inventory?.volumes.count ?? 0)
                    : L10n.format("显示 %d 个用户卷", visibleVolumes.count)
            )

            if store.isLoading && store.inventory == nil {
                diskCard {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L10n.string("正在读取卷信息…"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    .padding(18)
                }
            } else if visibleVolumes.isEmpty {
                diskCard {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(L10n.string("没有可显示的卷"))
                            .font(.system(size: 13, weight: .semibold))
                        Text(L10n.string("如果读取失败，请检查磁盘权限后刷新；分区和修复请使用磁盘工具。"))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }
                    .padding(18)
                }
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 310), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(visibleVolumes) { volume in
                        DiskVolumeCard(
                            volume: volume,
                            isProfessional: model.isProfessional,
                            isChecking: store.isVerifying,
                            onCheck: { store.verify(volume) },
                            onOpen: { store.openVolumeInFinder(volume) }
                        )
                    }
                }
            }

            if !model.isProfessional {
                Text(L10n.string("切换到专业模式可查看全部系统卷、设备标识和卷检查。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var physicalDisksSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            DiskSectionTitle(
                icon: "internaldrive",
                title: L10n.string("物理磁盘"),
                subtitle: model.isProfessional
                    ? L10n.string("SMART 与设备信息")
                    : L10n.string("健康概览")
            )

            if let disks = store.inventory?.physicalDisks, !disks.isEmpty {
                VStack(spacing: 12) {
                    ForEach(disks) { disk in
                        PhysicalDiskCard(disk: disk, isProfessional: model.isProfessional)
                    }
                }
            } else if !store.isLoading {
                diskCard {
                    Text(L10n.string("没有读取到物理磁盘信息。"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(16)
                }
            }
        }
    }

    private var healthNote: some View {
        diskCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.disk)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.string("坏点与健康检查"))
                        .font(.system(size: 12.5, weight: .semibold))
                    Text(
                        model.isProfessional
                            ? L10n.string("这里显示 SMART 状态、介质错误计数和卷检查入口。macOS 不提供通用的 SSD 表面坏道扫描；分区、修复和 First Aid 请在磁盘工具中完成。")
                            : L10n.string("这里显示 SMART 健康状态和卷检查入口。分区、修复和 First Aid 请在磁盘工具中完成。")
                    )
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
        }
    }

    private func diskCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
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

private struct DiskSectionTitle: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.disk)
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
        }
    }
}

private struct DiskVolumeCard: View {
    let volume: DiskVolume
    let isProfessional: Bool
    let isChecking: Bool
    let onCheck: () -> Void
    let onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: volume.isExternal ? "externaldrive" : "internaldrive")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.disk)
                Text(volume.name)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(volume.name)
                Spacer(minLength: 6)
                Text(roleTitle)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(roleColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(roleColor.opacity(0.1)))
            }

            if volume.showsUsageBar {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                        Capsule(style: .continuous)
                            .fill(roleColor.opacity(0.8))
                            .frame(width: max(4, proxy.size.width * volume.usedFraction))
                    }
                }
                .frame(height: 6)
            }

            if let used = volume.usedBytes, volume.totalBytes > 0 {
                Text("\(ByteText.string(used)) / \(ByteText.string(volume.totalBytes))")
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } else if volume.totalBytes > 0 {
                Text(ByteText.string(volume.totalBytes))
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 5) {
                if let fileSystem = volume.fileSystem, !fileSystem.isEmpty {
                    Text(fileSystem)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                }
                Text(volume.mountPoint ?? L10n.string("未挂载"))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(volume.mountPoint ?? "")
            }

            if isProfessional {
                Text(L10n.format("设备：%@", volume.deviceIdentifier))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                if volume.mountPoint != nil {
                    Button {
                        onOpen()
                    } label: {
                        Label(L10n.string("打开"), systemImage: "folder")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.disk)
                    .help(L10n.string("在访达中打开卷"))
                }

                Spacer(minLength: 0)

                if isProfessional {
                    Button {
                        onCheck()
                    } label: {
                        Label(L10n.string("检查"), systemImage: "stethoscope")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.disk)
                    .disabled(isChecking || volume.mountPoint == nil)
                    .help(L10n.string("只读检查卷；可能需要几分钟"))
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private var roleTitle: String {
        if volume.isStartupSystemVolume { return L10n.string("系统卷") }
        if volume.isSupportVolume { return L10n.string("系统辅助卷") }
        if volume.mountPoint == "/System/Volumes/Data" { return L10n.string("数据卷") }
        if volume.isExternal { return L10n.string("外接卷") }
        return L10n.string("卷")
    }

    private var roleColor: Color {
        if volume.isExternal { return Theme.recovery }
        if volume.isStartupSystemVolume || volume.isSupportVolume { return Theme.reference }
        return Theme.disk
    }
}

private struct PhysicalDiskCard: View {
    let disk: PhysicalDisk
    let isProfessional: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: disk.isSolidState == true ? "internaldrive.fill" : "opticaldiscdrive")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.disk)
                .frame(width: 38, height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.disk.opacity(0.1))
                )

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(disk.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(ByteText.string(disk.totalBytes))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 6)
                    healthBadge
                }

                HStack(spacing: 6) {
                    if let internalDisk = disk.isInternal {
                        tag(internalDisk ? L10n.string("内置") : L10n.string("外接"))
                    }
                    if let solidState = disk.isSolidState {
                        tag(solidState ? L10n.string("固态") : L10n.string("机械"))
                    }
                    if let protocolName = disk.busProtocol {
                        tag(protocolName)
                    }
                }

                if isProfessional {
                    HStack(spacing: 12) {
                        metric(L10n.string("介质错误"), value: disk.mediaErrors.map { "\($0)" } ?? "—")
                        metric(L10n.string("寿命使用"), value: disk.percentageUsed.map { "\($0)%" } ?? "—")
                        metric(L10n.string("通电时间"), value: disk.powerOnHours.map { L10n.format("%d 小时", $0) } ?? "—")
                    }
                    .padding(.top, 2)

                    Text(L10n.format("设备：%@", disk.deviceIdentifier))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private var healthBadge: some View {
        HStack(spacing: 4) {
            Image(systemName: healthIcon)
            Text(healthText)
        }
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(healthColor)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule(style: .continuous).fill(healthColor.opacity(0.1)))
    }

    private var healthIcon: String {
        switch disk.smartStatus?.lowercased() {
        case "verified":
            return "checkmark.seal.fill"
        case "failing", "failed":
            return "exclamationmark.triangle.fill"
        default:
            return "questionmark.circle"
        }
    }

    private var healthText: String {
        switch disk.smartStatus?.lowercased() {
        case "verified":
            return L10n.string("SMART 已验证")
        case "failing", "failed":
            return L10n.string("SMART 异常")
        default:
            return L10n.string("SMART 不可用")
        }
    }

    private var healthColor: Color {
        switch disk.smartStatus?.lowercased() {
        case "verified":
            return Theme.brand
        case "failing", "failed":
            return Theme.caution
        default:
            return Theme.reference
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.045)))
    }

    private func metric(_ title: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .monospacedDigit()
        }
    }
}

private struct DiskVerifyPanel: View {
    @ObservedObject var store: DiskStore
    let volume: DiskVolume

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                if store.isVerifying {
                    ProgressView()
                        .controlSize(.small)
                } else if let output = store.verifyOutput {
                    Image(systemName: output.terminationStatus == 0 && !output.wasCancelled
                        ? "checkmark.circle.fill"
                        : "exclamationmark.triangle.fill")
                        .foregroundStyle(output.terminationStatus == 0 && !output.wasCancelled ? Theme.brand : Theme.caution)
                }
                Text(
                    store.isVerifying
                        ? L10n.format("正在检查 %@…", volume.name)
                        : L10n.format("检查 %@", volume.name)
                )
                .font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 8)

                if store.isVerifying {
                    Button(L10n.string("取消检查")) {
                        store.cancelVerification()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                } else {
                    Button(L10n.string("关闭")) {
                        store.clearVerification()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
            }

            if let output = store.verifyOutput {
                ScrollView {
                    Text(output.output.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.85))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )

                if output.wasCancelled {
                    Text(L10n.string("检查已取消。"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } else if output.terminationStatus == 0 {
                    Text(L10n.string("检查命令以状态 0 结束。系统输出见上方。"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(L10n.string("正在读取卷并在活动模式下检查文件系统，可能需要几分钟。"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.disk.opacity(0.24), lineWidth: 1)
        )
    }
}

private extension DiskVolume {
    var showsUsageBar: Bool {
        !isStartupSystemVolume && !isSupportVolume && usedBytes != nil
    }
}
