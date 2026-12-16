import AppKit
import MingPanCore
import SwiftUI

struct DockerAnalysisSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = DockerStore()
    @State private var pendingRemoval: DockerRemovalTarget?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    DockerHostImageCard(store: store)

                    if let error = store.errorMessage {
                        RiskCallout(risk: .caution, text: error)
                    }
                    if let status = store.statusMessage {
                        HStack(spacing: 7) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Theme.brand)
                            Text(status)
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.brand.opacity(0.08))
                        )
                    }

                    if store.isLoading, store.snapshot == nil,
                       !store.isCLIMissing, !store.isDaemonUnavailable {
                        loadingCard
                    } else if store.isCLIMissing {
                        cliMissingCard
                    } else if store.isDaemonUnavailable {
                        daemonUnavailableCard
                    } else if let snapshot = store.snapshot {
                        DockerSnapshotContent(
                            snapshot: snapshot,
                            store: store,
                            onRemove: { pendingRemoval = $0 }
                        )
                    }
                }
            }

            footer
        }
        .padding(24)
        .frame(width: 900, height: store.snapshot == nil ? 560 : 720)
        .background(Theme.canvas)
        .task { await store.reload() }
        .interactiveDismissDisabled(store.isRemoving)
        .sheet(item: $pendingRemoval) { target in
            DockerRemovalConfirmationView(target: target) {
                store.remove(target)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.recovery.opacity(0.12))
                Image(systemName: "shippingbox")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
            }
            .frame(width: 40, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("Docker 镜像分析")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("专业")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.recovery)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(Theme.recovery.opacity(0.11)))
                }
                Text("只读分析 Docker 镜像和容器；移除由 Docker 执行，且必须再次确认。")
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
            .disabled(store.isRemoving)
            .keyboardShortcut(.cancelAction)
            .help(L10n.string("关闭"))
            .accessibilityLabel(L10n.string("关闭"))
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 11) {
            ProgressView()
                .controlSize(.small)
            VStack(alignment: .leading, spacing: 2) {
                Text("正在读取 Docker 镜像和容器…")
                    .font(.system(size: 13, weight: .semibold))
                Text("通过本机 Docker 命令行读取，不会修改任何镜像或容器。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .cardSurface()
    }

    private var cliMissingCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("未找到 Docker 命令行工具", systemImage: "terminal")
                .font(.system(size: 15, weight: .semibold))
            Text("请安装 Docker Desktop，或确认 docker 命令可在 /usr/local/bin、/opt/homebrew/bin 等常见路径使用。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("重新检测") {
                    Task { await store.reload() }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.isLoading)
            }
        }
        .padding(16)
        .cardSurface()
    }

    private var daemonUnavailableCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("Docker 未运行", systemImage: "pause.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.caution)
            Text("启动 Docker Desktop 后重新检测，才能读取镜像、容器和可回收空间。当前仍可查看 Docker.raw 文件大小。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = store.daemonDetail, !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .textSelection(.enabled)
            }
            HStack(spacing: 10) {
                if store.dockerDesktopPath != nil {
                    Button {
                        store.openDockerDesktop()
                    } label: {
                        Label("打开 Docker Desktop", systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: Theme.recovery))
                }
                Spacer()
                Button("重新检测") {
                    Task { await store.reload() }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.isLoading)
            }
        }
        .padding(16)
        .cardSurface()
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if let cliPath = store.cliPath {
                Label(cliPath, systemImage: "terminal")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(cliPath)
            }
            Spacer(minLength: 8)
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
                HStack(spacing: 6) {
                    if store.isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(L10n.string("重新读取"))
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.isLoading || store.isRemoving)
        }
    }
}

private struct DockerSnapshotContent: View {
    let snapshot: DockerSnapshot
    let store: DockerStore
    let onRemove: (DockerRemovalTarget) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Docker 空间使用")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                    Text(L10n.format("Docker %@", snapshot.serverVersion))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                if snapshot.usage.isEmpty {
                    Text("Docker 没有返回空间使用统计。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 190), spacing: 10)],
                        alignment: .leading,
                        spacing: 10
                    ) {
                        ForEach(snapshot.usage) { row in
                            DockerUsageCard(row: row)
                        }
                    }
                }
            }

            DockerSectionHeader(
                title: L10n.string("镜像"),
                count: snapshot.images.count,
                subtitle: L10n.string("移除镜像会删除它的所有标签；被容器使用的镜像不能在这里移除。")
            )

            if snapshot.images.isEmpty {
                DockerEmptyCard(text: L10n.string("没有本地 Docker 镜像。"))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(snapshot.images.enumerated()), id: \.element.id) { index, image in
                        DockerImageRow(
                            image: image,
                            isRemoving: store.removingTargetID == "image:\(image.id)",
                            disabled: store.isRemoving,
                            onRemove: { onRemove(.image(image)) }
                        )
                        if index < snapshot.images.count - 1 {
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

            DockerSectionHeader(
                title: L10n.string("容器"),
                count: snapshot.containers.count,
                subtitle: L10n.string("运行中的容器会先停止再移除；容器的可写层、日志和匿名卷数据会丢失。命名卷默认保留。")
            )

            if snapshot.containers.isEmpty {
                DockerEmptyCard(text: L10n.string("没有 Docker 容器。"))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(snapshot.containers.enumerated()), id: \.element.id) { index, container in
                        DockerContainerRow(
                            container: container,
                            isRemoving: store.removingTargetID == "container:\(container.id)",
                            disabled: store.isRemoving,
                            onRemove: { onRemove(.container(container)) }
                        )
                        if index < snapshot.containers.count - 1 {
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

            Text("数据卷和构建缓存的统计显示在上方，但不在本次镜像/容器移除范围内。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

private struct DockerHostImageCard: View {
    @ObservedObject var store: DockerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Label("Docker 磁盘映像", systemImage: "externaldrive")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer(minLength: 0)
                if store.hostImage != nil {
                    Button {
                        store.revealHostImage()
                    } label: {
                        Text("在访达中显示")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.brand)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let host = store.hostImage {
                Text(host.path)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                    .help(host.path)

                HStack(spacing: 18) {
                    DockerHostMetric(title: L10n.string("逻辑大小"), value: ByteText.string(host.logicalBytes))
                    DockerHostMetric(title: L10n.string("实际占用"), value: ByteText.string(host.allocatedBytes))
                    if host.allocatedBytes < host.logicalBytes {
                        Text("稀疏文件")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Theme.caution)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule(style: .continuous).fill(Theme.caution.opacity(0.1)))
                    }
                }
                Text("Docker 内部删除镜像或容器后，Docker.raw 可能不会立即缩小，这由 Docker Desktop 管理。不要手动删除这个文件。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("未找到标准路径的 Docker.raw。如果 Docker Desktop 使用自定义磁盘映像位置，请在 Docker Desktop 设置中查看。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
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

private struct DockerHostMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
    }
}

private struct DockerUsageCard: View {
    let row: DockerSystemUsage

    private var title: String {
        switch row.rawType {
        case "Images":
            return L10n.string("镜像")
        case "Containers":
            return L10n.string("容器")
        case "Local Volumes":
            return L10n.string("数据卷")
        case "Build Cache":
            return L10n.string("构建缓存")
        default:
            return row.rawType
        }
    }

    private var icon: String {
        switch row.rawType {
        case "Images":
            return "shippingbox"
        case "Containers":
            return "cube.box"
        case "Local Volumes":
            return "externaldrive"
        case "Build Cache":
            return "hammer"
        default:
            return "square.stack.3d.up"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                Spacer(minLength: 0)
            }
            Text(row.sizeText)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(L10n.format("总计 %d · 活跃 %d", row.totalCount, row.activeCount))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(L10n.format("可回收 %@", row.reclaimableText))
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Theme.caution)
                .lineLimit(1)
        }
        .padding(12)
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
}

private struct DockerSectionHeader: View {
    let title: String
    let count: Int
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text("\(count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.06)))
                Spacer(minLength: 0)
            }
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }
}

private struct DockerEmptyCard: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "tray")
                .foregroundStyle(.secondary)
            Text(text)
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
    }
}

private struct DockerImageRow: View {
    let image: DockerImageSummary
    let isRemoving: Bool
    let disabled: Bool
    let onRemove: () -> Void

    private var title: String {
        image.tags.isEmpty ? "<none>" : image.tags.joined(separator: " · ")
    }

    private var usedText: String? {
        if !image.containerNames.isEmpty {
            let shown = image.containerNames.prefix(2).joined(separator: ", ")
            if image.containerNames.count > 2 {
                return L10n.format("使用中：%@ 等 %d 个容器", shown, image.containerNames.count)
            }
            return L10n.format("使用中：%@", shown)
        }
        if image.reportedContainerCount > 0 {
            return L10n.format("被 %d 个容器使用", image.reportedContainerCount)
        }
        return nil
    }

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.recovery.opacity(0.1))
                Image(systemName: "shippingbox")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .lineLimit(2)
                    .textSelection(.enabled)
                HStack(spacing: 8) {
                    Text(image.shortID)
                    Text("·")
                    Text(image.createdSince)
                }
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)

                if let usedText {
                    Label(usedText, systemImage: "link")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(Theme.caution)
                        .lineLimit(1)
                        .help(usedText)
                } else {
                    Text("未被容器使用")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 7) {
                Text(image.sizeText)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                Button {
                    onRemove()
                } label: {
                    HStack(spacing: 5) {
                        if isRemoving {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.7)
                            Text("移除中")
                        } else if image.isUsed {
                            Image(systemName: "lock.fill")
                            Text("使用中")
                        } else {
                            Image(systemName: "trash")
                            Text("移除")
                        }
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(image.isUsed ? Color.secondary : Color(nsColor: .systemRed))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(
                                image.isUsed
                                    ? Color.primary.opacity(0.04)
                                    : Color(nsColor: .systemRed).opacity(0.08)
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(image.isUsed || disabled)
                .help(
                    image.isUsed
                        ? L10n.string("先移除使用这个镜像的容器，再移除此镜像")
                        : L10n.string("打开移除确认")
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct DockerContainerRow: View {
    let container: DockerContainerSummary
    let isRemoving: Bool
    let disabled: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.recovery.opacity(0.1))
                Image(systemName: "cube.box")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(container.name)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .textSelection(.enabled)
                    DockerStateBadge(state: container.state)
                }
                Text(container.image)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(container.image)
                HStack(spacing: 8) {
                    Text(container.shortID)
                    Text("·")
                    Text(container.createdSince)
                }
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 7) {
                Text(container.sizeText)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button {
                    onRemove()
                } label: {
                    HStack(spacing: 5) {
                        if isRemoving {
                            ProgressView()
                                .controlSize(.mini)
                                .scaleEffect(0.7)
                            Text("移除中")
                        } else {
                            Image(systemName: container.needsStop ? "stop.fill" : "trash")
                            Text(container.needsStop ? "停止并移除" : "移除")
                        }
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(nsColor: .systemRed).opacity(0.08))
                    )
                }
                .buttonStyle(.plain)
                .disabled(disabled)
                .help(container.needsStop ? L10n.string("打开停止并移除确认") : L10n.string("打开移除确认"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}

private struct DockerStateBadge: View {
    let state: String

    private var label: String {
        switch state.lowercased() {
        case "running":
            return L10n.string("运行中")
        case "paused":
            return L10n.string("已暂停")
        case "restarting":
            return L10n.string("重启中")
        case "exited":
            return L10n.string("已停止")
        case "created":
            return L10n.string("已创建")
        case "dead":
            return L10n.string("已终止")
        default:
            return state
        }
    }

    private var color: Color {
        switch state.lowercased() {
        case "running":
            return Theme.brand
        case "paused", "restarting":
            return Theme.caution
        default:
            return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule(style: .continuous).fill(color.opacity(0.1)))
    }
}

struct DockerRemovalConfirmationView: View {
    let target: DockerRemovalTarget
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var acknowledged = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color(nsColor: .systemRed).opacity(0.1))
                    Image(systemName: target.isImage ? "shippingbox" : "cube.box")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(nsColor: .systemRed))
                }
                .frame(width: 40, height: 40)

                VStack(alignment: .leading, spacing: 3) {
                    Text(target.title)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(target.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(2)
                    Text(target.subtitle)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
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

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(target.warningPoints.enumerated()), id: \.offset) { _, point in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.caution)
                            .padding(.top, 2)
                        Text(point)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.primary.opacity(0.86))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.caution.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.caution.opacity(0.12), lineWidth: 1)
            )

            Toggle(isOn: $acknowledged) {
                Text(target.acknowledgement)
                    .font(.system(size: 12.5, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.checkbox)

            Hairline()

            HStack {
                Text(L10n.string("此操作由 Docker 执行，不进入废纸篓。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.string("取消")) {
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())

                Button(target.actionTitle) {
                    dismiss()
                    onConfirm()
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(!acknowledged)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 600)
        .background(Theme.canvas)
    }
}
