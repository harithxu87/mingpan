import AppKit
import MingPanCore
import SwiftUI

struct RecoveryModeView: View {
    @EnvironmentObject private var model: AppModel
    @StateObject private var store = RecoveryStore()
    @State private var trashConfirmation: TrashConfirmation?

    var body: some View {
        ZStack {
            background

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    hints
                    status
                    trashSection
                    timeMachineSection
                    if model.isProfessional {
                        deepRecoverySection
                    }
                }
                .padding(.horizontal, 26)
                .padding(.top, 22)
                .padding(.bottom, 28)
            }
        }
        .task {
            await store.reload()
        }
        .sheet(item: $trashConfirmation) { kind in
            RecoveryTrashConfirmSheet(
                kind: kind,
                items: kind == .deleteSelected ? store.selectedItems : store.items,
                bytes: kind == .deleteSelected ? store.selectedBytes : store.totalBytes,
                onConfirm: {
                    trashConfirmation = nil
                    Task {
                        if kind == .deleteSelected {
                            await store.permanentlyDeleteSelected()
                        } else {
                            await store.emptyTrash()
                        }
                    }
                },
                onCancel: { trashConfirmation = nil }
            )
        }
    }

    private var background: some View {
        ZStack {
            Theme.canvas
            LinearGradient(
                colors: [
                    Theme.recovery.opacity(0.08),
                    Color.clear,
                    Theme.recovery.opacity(0.025)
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
                    .fill(Theme.recovery.opacity(0.13))
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                Text("废纸篓与恢复")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text("放回、复制或清理废纸篓，也可以从时间机器和快照里找回。")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 10)

            Button {
                Task { await store.reload() }
            } label: {
                Label("刷新", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.isLoading)
        }
    }

    private var hints: some View {
        HStack(spacing: 10) {
            RecoveryHint(
                icon: "exclamationmark.triangle.fill",
                title: L10n.string("先停止写入"),
                detail: L10n.string("继续使用磁盘可能覆盖可恢复的数据。")
            )
            RecoveryHint(
                icon: "doc.on.doc",
                title: L10n.string("放回与复制"),
                detail: L10n.string("放回会移出废纸篓；复制会保留原文件。")
            )
            RecoveryHint(
                icon: "clock.badge.exclamationmark",
                title: L10n.string("永久删除不可恢复"),
                detail: L10n.string("永久删除和清空废纸篓都不再经过废纸篓。")
            )
        }
    }

    @ViewBuilder
    private var status: some View {
        if store.isRestoring {
            RecoveryStatusBanner(
                icon: "arrow.triangle.2.circlepath",
                tint: Theme.recovery,
                message: L10n.string("正在复制到所选文件夹…")
            )
        }
        if store.isMutating {
            RecoveryStatusBanner(
                icon: "arrow.triangle.2.circlepath",
                tint: Theme.recovery,
                message: L10n.string("正在处理废纸篓…")
            )
        }
        if let message = store.statusMessage {
            RecoveryStatusBanner(
                icon: "checkmark.circle.fill",
                tint: Theme.recovery,
                message: message,
                actionTitle: store.lastRestored == nil ? nil : L10n.string("在访达中显示"),
                action: store.lastRestored == nil ? nil : { store.revealRestored() }
            )
        }
        if let message = store.errorMessage {
            RecoveryStatusBanner(
                icon: "exclamationmark.triangle.fill",
                tint: Theme.caution,
                message: message
            )
        }
    }

    private var trashSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            RecoverySectionTitle(
                icon: "trash",
                title: L10n.string("废纸篓"),
                subtitle: L10n.format(
                    "%d 项 · %@",
                    store.items.count,
                    ByteText.string(store.totalBytes)
                ),
                actions: {
                    Button(L10n.string("打开废纸篓")) {
                        store.openTrash()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.recovery)
                    .help(L10n.string("在访达中打开废纸篓"))
                }
            )

            if !store.items.isEmpty {
                trashToolbar
            }

            if store.isLoading && store.items.isEmpty {
                recoveryCard {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text(L10n.string("正在检查废纸篓…"))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                }
            } else if store.items.isEmpty {
                recoveryCard {
                    VStack(alignment: .leading, spacing: 9) {
                        Label(L10n.string("废纸篓是空的"), systemImage: "trash")
                            .font(.system(size: 14, weight: .semibold))
                        Text(L10n.string("如果文件已经从废纸篓清空，请查看下方的时间机器和快照。"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Button {
                            store.openTrash()
                        } label: {
                            Label(L10n.string("打开废纸篓"), systemImage: "folder")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                    .padding(18)
                }
            } else {
                recoveryCard {
                    VStack(spacing: 0) {
                        ForEach(Array(store.items.enumerated()), id: \.element.id) { index, item in
                            TrashItemRow(
                                item: item,
                                isSelected: store.selectedIDs.contains(item.id),
                                isBusy: store.isRestoring || store.isMutating,
                                onToggle: { store.toggleSelection(item) },
                                onRestore: { chooseDestination(for: item) },
                                onReveal: { store.reveal(item) }
                            )
                            if index < store.items.count - 1 {
                                Hairline()
                            }
                        }
                    }
                }
            }

            Text(L10n.string("提示：已记录原位置的项目可用「放回原位置」移回原目录；没有原位置记录或原位置已存在同名项目时，使用「恢复到…」选择文件夹。永久删除和清空废纸篓无法恢复。"))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var trashToolbar: some View {
        HStack(spacing: 8) {
            Text(L10n.format("已选择 %d 项 · %@", store.selectedItems.count, ByteText.string(store.selectedBytes)))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button(store.isAllSelected ? L10n.string("取消全选") : L10n.string("全选")) {
                if store.isAllSelected {
                    store.clearSelection()
                } else {
                    store.selectAll()
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            Spacer(minLength: 8)
            Button {
                Task { await store.putBackSelected() }
            } label: {
                Label(L10n.string("放回原位置"), systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!store.canPutBackSelected || store.isMutating || store.isRestoring)
            .help(L10n.string("把选中的项目移回 .DS_Store 记录的原始位置；同名项目不会被覆盖。"))
            Button {
                trashConfirmation = .deleteSelected
            } label: {
                Label(L10n.string("永久删除"), systemImage: "trash")
            }
            .buttonStyle(DangerButtonStyle())
            .disabled(store.selectedItems.isEmpty || store.isMutating || store.isRestoring)
            Button {
                trashConfirmation = .empty
            } label: {
                Label(L10n.string("清空废纸篓"), systemImage: "trash.fill")
            }
            .buttonStyle(DangerButtonStyle())
            .disabled(store.items.isEmpty || store.isMutating || store.isRestoring)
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

    private var timeMachineSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            RecoverySectionTitle(
                icon: "clock.arrow.circlepath",
                title: L10n.string("时间机器与快照"),
                subtitle: store.timeMachineConfigured
                    ? L10n.string("已配置 Time Machine")
                    : L10n.string("未配置 Time Machine"),
                actions: {
                    Button(L10n.string("打开时间机器")) {
                        store.openTimeMachine()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.recovery)
                    .help(L10n.string("在时间机器中浏览旧版本"))
                }
            )

            recoveryCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(
                        model.isProfessional
                            ? L10n.string("本地快照保存自动保存的旧版本；系统更新快照不一定包含旧用户文件。")
                            : L10n.string("打开时间机器可以按时间浏览旧版本；已从废纸篓清空的文件值得先在这里找。")
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                    if model.isProfessional {
                        if store.snapshots.isEmpty {
                            Text(L10n.string("没有发现本地快照。"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(store.snapshots.prefix(8)) { snapshot in
                                    SnapshotLine(snapshot: snapshot)
                                }
                            }
                            if store.snapshots.count > 8 {
                                Text(L10n.format("还有 %d 个快照。", store.snapshots.count - 8))
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private var deepRecoverySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            RecoverySectionTitle(
                icon: "waveform.path.ecg",
                title: L10n.string("清空废纸篓之后"),
                subtitle: L10n.string("原始恢复的边界"),
                actions: { EmptyView() }
            )

            recoveryCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.string("APFS 加密和 SSD TRIM 可能已经覆盖数据块；原始恢复无法保证。"))
                        .font(.system(size: 12.5, weight: .semibold))
                    VStack(alignment: .leading, spacing: 5) {
                        RecoveryBullet(text: L10n.string("立即停止使用这块磁盘，避免继续写入。"))
                        RecoveryBullet(text: L10n.string("把磁盘连接到另一台 Mac，从独立磁盘运行恢复工具。"))
                        RecoveryBullet(text: L10n.string("APFS 加密和 SSD 上的恢复成功率通常很低。"))
                    }

                    if let path = store.photoRecPath {
                        Label(L10n.format("检测到 PhotoRec：%@", path), systemImage: "checkmark.circle")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.recovery)
                        Text(L10n.string("明盘不会自动运行 PhotoRec；它需要终端和原始设备权限。"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    } else {
                        Label(L10n.string("本机未检测到 PhotoRec"), systemImage: "exclamationmark.triangle")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Theme.caution)
                        Text(L10n.string("如需尝试原始恢复，可在另一台电脑上用独立磁盘运行 PhotoRec，或先安装 testdisk。"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        Button {
                            store.openPhotoRecGuide()
                        } label: {
                            Label(L10n.string("打开 PhotoRec 说明"), systemImage: "arrow.up.right.square")
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .help(L10n.string("打开 PhotoRec 官方说明"))
                    }
                }
                .padding(16)
            }
        }
    }

    private func recoveryCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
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

    private func chooseDestination(for item: TrashItem) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = L10n.string("恢复到这里")
        panel.message = L10n.format("选择“%@”的恢复位置", item.name)
        panel.directoryURL = store.homeURL

        guard panel.runModal() == .OK, let directory = panel.url else { return }
        Task {
            await store.restore(item, to: directory)
        }
    }
}

private struct RecoveryHint: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.recovery)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.recovery.opacity(0.11)))
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.recovery.opacity(0.14), lineWidth: 1)
        )
    }
}

private struct RecoveryStatusBanner: View {
    let icon: String
    let tint: Color
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
            Text(message)
                .font(.system(size: 12))
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tint)
            }
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(tint.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(tint.opacity(0.16), lineWidth: 1)
        )
    }
}

private struct RecoverySectionTitle<Actions: View>: View {
    let icon: String
    let title: String
    let subtitle: String
    @ViewBuilder var actions: () -> Actions

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.recovery)
            Text(title)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            actions()
        }
    }
}

private enum TrashConfirmation: String, Identifiable {
    case deleteSelected
    case empty

    var id: String { rawValue }
}

private struct TrashItemRow: View {
    let item: TrashItem
    let isSelected: Bool
    let isBusy: Bool
    let onToggle: () -> Void
    let onRestore: () -> Void
    let onReveal: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            Button(action: onToggle) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(isSelected ? Theme.recovery : .secondary)
            }
            .buttonStyle(.plain)
            .help(isSelected ? L10n.string("取消选择") : L10n.string("选择"))

            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.name)
                Text(detailText)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(item.originalPath.map { L10n.format("原位置：%@", $0) } ?? L10n.string("原位置未记录"))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.originalPath ?? "")
            }

            Spacer(minLength: 8)

            Button(action: onReveal) {
                Image(systemName: "folder")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .help(L10n.string("在访达中显示"))

            Button(action: onRestore) {
                Label(L10n.string("恢复到…"), systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(PrimaryButtonStyle(tint: Theme.recovery))
            .disabled(isBusy)
            .help(L10n.string("复制到所选文件夹，原文件继续留在废纸篓"))
        }
        .padding(.vertical, 10)
    }

    private var detailText: String {
        let kind = item.isDirectory ? L10n.string("文件夹") : L10n.string("文件")
        let date = item.modifiedAt?.formatted(date: .abbreviated, time: .shortened)
            ?? L10n.string("时间未知")
        return "\(kind) · \(ByteText.string(item.bytes)) · \(date)"
    }
}

private struct RecoveryTrashConfirmSheet: View {
    @Environment(\.dismiss) private var dismiss
    let kind: TrashConfirmation
    let items: [TrashItem]
    let bytes: Int64
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @State private var acknowledged = false

    private var title: String {
        kind == .empty ? L10n.string("清空废纸篓") : L10n.string("永久删除选中的项目")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Theme.caution.opacity(0.12))
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.caution)
                }
                .frame(width: 40, height: 42)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("不会进入废纸篓，无法恢复")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Text(L10n.format("将删除 %d 项，释放约 %@。", items.count, ByteText.string(bytes)))
                .font(.system(size: 13, weight: .semibold))
            Text(kind == .empty
                ? L10n.string("这是清空整个废纸篓；其中可能还有你尚未核对的文件。")
                : L10n.string("只删除当前勾选的废纸篓项目。"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(items.prefix(8)) { item in
                    Text("• \(item.name)")
                        .font(.system(size: 11))
                        .lineLimit(1)
                }
                if items.count > 8 {
                    Text(L10n.format("…以及另外 %d 项", items.count - 8))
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

            Toggle(isOn: $acknowledged) {
                Text(kind == .empty
                    ? L10n.string("我确认清空废纸篓，里面的项目将无法恢复。")
                    : L10n.string("我确认永久删除选中项目，这些项目将无法恢复。"))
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
                    Label(title, systemImage: "trash.fill")
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(!acknowledged)
            }
        }
        .padding(24)
        .frame(width: 560, height: 490)
        .background(Theme.canvas)
    }
}

private struct SnapshotLine: View {
    let snapshot: LocalSnapshot

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: snapshot.isSystemUpdate ? "shippingbox" : "clock")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.tertiary)
            Text(snapshot.isSystemUpdate ? L10n.string("系统更新快照") : L10n.string("本地快照"))
                .font(.system(size: 11, weight: .medium))
            Text(snapshot.date?.formatted(date: .abbreviated, time: .shortened) ?? snapshot.name)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(snapshot.name)
        }
    }
}

private struct RecoveryBullet: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Circle()
                .fill(Theme.recovery.opacity(0.55))
                .frame(width: 4, height: 4)
                .padding(.top, 5)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
