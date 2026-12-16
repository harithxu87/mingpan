import AppKit
import MingPanCore
import SwiftUI

struct LargestFilesSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = LargestFilesStore()

    @State private var acknowledged = false
    @State private var showsTrashConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            switch store.phase {
            case .warning:
                warningContent
            case .scanning:
                scanningContent
            case .results:
                resultsContent
            }
        }
        .padding(24)
        .frame(width: 780)
        .background(Theme.canvas)
        .onDisappear {
            store.cancelScan()
        }
        .sheet(isPresented: $showsTrashConfirmation) {
            LargestFilesTrashConfirmation(store: store)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.caution.opacity(0.12))
                Image(systemName: "externaldrive")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.caution)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("全盘大文件")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("专业")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.caution)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(Theme.caution.opacity(0.11)))
                }
                Text(headerSubtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                store.cancelScan()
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

    private var headerSubtitle: String {
        switch store.phase {
        case .warning:
            return L10n.string("只读扫描启动磁盘的可写数据卷，不受内置白名单保护")
        case .scanning:
            return L10n.string("正在读取文件元数据，不会修改文件")
        case .results:
            if store.isRestoredFromCache {
                return store.isVerifyingCache
                    ? L10n.string("上次扫描结果 · 正在核对文件是否仍存在")
                    : L10n.string("上次扫描结果 · 已核对文件是否仍存在")
            }
            return L10n.string("扫描结果只供核对；移动前还需要单独确认")
        }
    }

    private var warningContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            RiskCallout(
                risk: .caution,
                text: L10n.string("这是不受内置路径词典保护的高级功能。扫描本身只读，但结果可能包含应用组件、系统数据和个人文件；移入废纸篓前会再次确认。")
            )

            VStack(alignment: .leading, spacing: 8) {
                LargeFilesBullet(text: L10n.string("扫描启动磁盘的可写数据卷，可能耗时数分钟。"))
                LargeFilesBullet(text: L10n.string("结果按文件大小排序，不判断文件是否适合删除。"))
                LargeFilesBullet(text: L10n.string("只读取名称、大小和修改时间，不读取文件内容。"))
                LargeFilesBullet(text: L10n.string("不可读目录会被跳过；可能需要完全磁盘访问权限。"))
                LargeFilesBullet(text: L10n.string("明盘不会永久删除这些文件；移动只使用系统废纸篓。"))
            }

            Toggle(isOn: $acknowledged) {
                Text("我明白这是不受白名单保护的高级扫描，并会逐项核对结果。")
                    .font(.system(size: 12.5))
            }
            .toggleStyle(.checkbox)

            HStack {
                Text(L10n.string("扫描只读，不会自动删除任何文件。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.string("取消")) {
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    store.startScan()
                } label: {
                    Label("开始扫描", systemImage: "magnifyingglass")
                }
                .buttonStyle(PrimaryButtonStyle(tint: Theme.caution))
                .disabled(!acknowledged)
            }
        }
    }

    private var scanningContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text(L10n.string("正在扫描启动磁盘…"))
                    .font(.system(size: 13.5, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.format("已检查 %d 个文件", store.progress.scannedFiles))
                    .font(.system(size: 12.5))
                    .monospacedDigit()
                Text(store.progress.currentPath.isEmpty
                    ? L10n.string("正在建立文件列表…")
                    : store.progress.currentPath)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    // Reserve both lines even while the current path is one
                    // line long; otherwise the sheet height changes as long
                    // paths are added and removed.
                    .lineLimit(2, reservesSpace: true)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            Text(L10n.string("全盘扫描可能需要较长时间；扫描期间可以继续使用电脑，也可以随时取消。"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()
                Button(L10n.string("取消扫描")) {
                    store.cancelScan()
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var resultsContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            let report = store.report

            HStack(spacing: 12) {
                Label(
                    L10n.format("已检查 %d 个文件", report?.scannedFiles ?? 0),
                    systemImage: "doc.on.doc"
                )
                Label(
                    L10n.format("跳过 %d 个不可读目录", report?.skippedDirectories ?? 0),
                    systemImage: "exclamationmark.triangle"
                )
                Label(
                    L10n.format("%d 秒", Int((report?.duration ?? 0).rounded())),
                    systemImage: "clock"
                )
                Spacer(minLength: 0)
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)

            if store.isRestoredFromCache, let scannedAt = store.lastScanAt {
                LargeFilesCacheBanner(
                    scannedAt: scannedAt,
                    isVerifying: store.isVerifyingCache,
                    missingCount: store.missingFromCacheCount,
                    sizeUpdatedCount: store.sizeUpdatedFromCacheCount,
                    verifiedAt: store.verifiedAt
                )
            }

            if report?.wasCancelled == true {
                RiskCallout(
                    risk: .caution,
                    text: L10n.string("扫描已取消；下面是取消前已经找到的结果。")
                )
            }

            if let message = store.statusMessage {
                LargeFilesStatusBanner(
                    icon: "checkmark.circle.fill",
                    tint: Theme.brand,
                    message: message
                )
            }
            if let message = store.errorMessage {
                RiskCallout(risk: .caution, text: message)
            }

            RiskCallout(
                risk: .caution,
                text: L10n.string("这些文件不在内置路径词典中。移入废纸篓前必须再次确认，明盘不会永久删除它们。")
            )

            if let report, report.items.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Label("没有找到可访问的大文件", systemImage: "tray")
                        .font(.system(size: 14, weight: .semibold))
                    Text("不可读目录可能仍有内容。可以再扫描一次，或检查完全磁盘访问权限。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 1)
                )
            } else if let report {
                LargeFilesList(
                    items: report.items,
                    selectedIDs: store.selectedIDs,
                    onToggle: { id, selected in store.setSelected(id, selected) },
                    onReveal: { item in store.reveal(item) }
                )
            }

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.format("已选择 %d 项", store.selectedIDs.count))
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                    Text(ByteText.string(store.selectedBytes))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Button(L10n.string("重新扫描")) {
                    store.startScan()
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.isMoving)

                Button(L10n.string("清除选择")) {
                    store.clearSelection()
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(store.selectedIDs.isEmpty || store.isMoving || store.isVerifyingCache)

                Button {
                    showsTrashConfirmation = true
                } label: {
                    if store.isMoving {
                        Label("正在移动…", systemImage: "arrow.triangle.2.circlepath")
                    } else {
                        Label(L10n.string("移入废纸篓…"), systemImage: "trash")
                    }
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(store.selectedIDs.isEmpty || store.isMoving || store.isVerifyingCache)
            }
        }
    }
}

private struct LargeFilesCacheBanner: View {
    let scannedAt: Date
    let isVerifying: Bool
    let missingCount: Int
    let sizeUpdatedCount: Int
    let verifiedAt: Date?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string("上次扫描结果"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(L10n.format("扫描时间：%@", scannedAt.formatted(date: .abbreviated, time: .shortened)))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                if isVerifying {
                    HStack(spacing: 5) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.7)
                        Text(L10n.string("正在核对文件是否仍存在…"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(L10n.format("已核对：%d 项已不存在，%d 项大小发生变化。", missingCount, sizeUpdatedCount))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    if let verifiedAt {
                        Text(L10n.format("核对时间：%@", verifiedAt.formatted(date: .abbreviated, time: .shortened)))
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }
                Text(L10n.string("点击「重新扫描」可以重新扫描全盘。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.brand.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.brand.opacity(0.14), lineWidth: 1)
        )
    }
}

private struct LargeFilesBullet: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.caution)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct LargeFilesStatusBanner: View {
    let icon: String
    let tint: Color
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
            Text(message)
                .font(.system(size: 12))
            Spacer(minLength: 0)
        }
        .padding(10)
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

private struct LargeFilesList: View {
    let items: [LargeFileItem]
    let selectedIDs: Set<String>
    let onToggle: (String, Bool) -> Void
    let onReveal: (LargeFileItem) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(items) { item in
                    LargeFileRow(
                        item: item,
                        isSelected: selectedIDs.contains(item.id),
                        onToggle: { selected in onToggle(item.id, selected) },
                        onReveal: { onReveal(item) }
                    )
                    if item.id != items.last?.id {
                        Hairline()
                    }
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 400)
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

private struct LargeFileRow: View {
    let item: LargeFileItem
    let isSelected: Bool
    let onToggle: (Bool) -> Void
    let onReveal: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 9) {
            Toggle("", isOn: Binding(get: { isSelected }, set: onToggle))
                .labelsHidden()
                .toggleStyle(.checkbox)
                .accessibilityLabel(item.name)

            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.name)
                Text(item.displayPath)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.displayPath)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(ByteText.string(item.bytes))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(item.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? L10n.string("时间未知"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Button(action: onReveal) {
                Image(systemName: "folder")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .help(L10n.string("在访达中显示"))
        }
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Theme.caution.opacity(0.055) : Color.clear)
        )
    }
}

private struct LargestFilesTrashConfirmation: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: LargestFilesStore
    @State private var acknowledged = false

    private var items: [LargeFileItem] {
        store.selectedItems
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.caution)
                VStack(alignment: .leading, spacing: 2) {
                    Text("移入废纸篓")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Text(L10n.format("已选择 %d 项 · %@", items.count, ByteText.string(store.selectedBytes)))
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
                .help(L10n.string("取消"))
            }

            RiskCallout(
                risk: .caution,
                text: L10n.string("这些文件不在内置路径词典中。删除应用组件、系统数据或个人文件可能让软件或系统无法正常工作。")
            )

            VStack(alignment: .leading, spacing: 6) {
                LargeFilesBullet(text: L10n.string("明盘只会移入系统废纸篓，不会永久删除。"))
                LargeFilesBullet(text: L10n.string("清倒废纸篓后无法恢复；请确认你有权删除这些文件并已备份重要数据。"))
                LargeFilesBullet(text: L10n.string("请逐项核对路径，不要删除不认识的系统文件。"))
            }

            if !items.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(items.prefix(20)) { item in
                            HStack(alignment: .firstTextBaseline, spacing: 7) {
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(item.displayPath)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        if items.count > 20 {
                            Text(L10n.format("还有 %d 项。", items.count - 20))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 110)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.04))
                )
            }

            Toggle(isOn: $acknowledged) {
                Text("我已核对以上路径，确认它们不在白名单中，并接受本次移入废纸篓的后果。")
                    .font(.system(size: 12))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.checkbox)

            HStack {
                Spacer()
                Button(L10n.string("取消")) {
                    dismiss()
                }
                .buttonStyle(SecondaryButtonStyle())

                Button {
                    Task {
                        await store.moveSelectedToTrash()
                        dismiss()
                    }
                } label: {
                    if store.isMoving {
                        Label("正在移动…", systemImage: "arrow.triangle.2.circlepath")
                    } else {
                        Label(L10n.string("移至废纸篓"), systemImage: "trash")
                    }
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(!acknowledged || store.isMoving || items.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 650)
        .background(Theme.canvas)
    }
}
