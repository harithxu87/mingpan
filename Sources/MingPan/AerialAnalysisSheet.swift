import AppKit
import MingPanCore
import SwiftUI

struct AerialAnalysisSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = AerialStore()
    @State private var onlyDownloaded = true
    @State private var showRemovalConfirmation = false
    @State private var showDisableConfirmation = false
    @State private var showEnableConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if store.isLoading, store.report == nil {
                loading
            } else if let report = store.report {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        summary(report)
                        if report.isShuffle {
                            RiskCallout(
                                risk: .caution,
                                text: L10n.string("检测到当前壁纸开启了动态航拍连续轮播。系统可能轮换到其他视频；移除后只会保留你选择的内容，但也可能触发重新下载。")
                            )
                        }
                        if let message = store.successMessage {
                            successBanner(message)
                        }
                        if let message = store.errorMessage {
                            RiskCallout(risk: .caution, text: message)
                        }
                        autoDownloadCard(report)
                        selectionCard(report)
                        assetsSection(report)
                    }
                    .padding(.bottom, 4)
                }
            } else {
                loading
            }

            footer
        }
        .padding(24)
        .frame(width: 1040, height: 780)
        .background(Theme.canvas)
        .task { await store.scanIfNeeded() }
        .sheet(isPresented: $showRemovalConfirmation) {
            AerialRemovalSheet(
                assets: store.removalAssets,
                bytes: store.removalBytes,
                onConfirm: {
                    showRemovalConfirmation = false
                    Task { await store.removeSelected() }
                },
                onCancel: { showRemovalConfirmation = false }
            )
        }
        .confirmationDialog(
            L10n.string("禁用动态壁纸自动更新？"),
            isPresented: $showDisableConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.string("禁用自动更新"), role: .destructive) {
                Task { await store.setAutoDownload(disabled: true) }
            }
            Button(L10n.string("取消"), role: .cancel) {}
        } message: {
            Text(L10n.string("需要管理员权限。禁用后会安装一个本机 LaunchDaemon 守护项并立即停止 idleassetsd；现有视频仍可播放，但系统设置中无法下载新的动态航拍素材。可在应用里点「恢复自动更新」移除守护项。"))
        }
        .confirmationDialog(
            L10n.string("恢复动态壁纸自动更新？"),
            isPresented: $showEnableConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.string("恢复自动更新")) {
                Task { await store.setAutoDownload(disabled: false) }
            }
            Button(L10n.string("取消"), role: .cancel) {}
        } message: {
            Text(L10n.string("会重新启用 idleassetsd 下载服务，macOS 可能再次下载新的动态航拍素材。"))
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.brand.opacity(0.1))
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 40, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("动态壁纸与屏保")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                    Text("专业")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(Theme.brand.opacity(0.1)))
                }
                Text("预览航拍素材，选择保留或移除；移除视频和禁用自动下载需要管理员权限。")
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
        VStack(spacing: 12) {
            Spacer(minLength: 80)
            ProgressView()
                .controlSize(.large)
            Text("正在分析动态壁纸素材…")
                .font(.system(size: 13, weight: .semibold))
            Text("读取本地视频、预览图和当前壁纸配置。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 80)
        }
        .frame(maxWidth: .infinity)
    }

    private func summary(_ report: AerialReport) -> some View {
        HStack(spacing: 10) {
            summaryCard(
                title: L10n.string("已下载"),
                value: L10n.format("%d 个", report.downloadedCount),
                detail: ByteText.string(report.downloadedBytes),
                icon: "arrow.down.circle"
            )
            summaryCard(
                title: L10n.string("当前壁纸"),
                value: report.currentName ?? L10n.string("未知"),
                detail: report.isShuffle ? L10n.string("连续轮播") : L10n.string("单个播放"),
                icon: "photo"
            )
            summaryCard(
                title: L10n.string("自动下载"),
                value: report.autoDownloadDisabled ? L10n.string("已禁用") : L10n.string("已开启"),
                detail: "idleassetsd",
                icon: report.autoDownloadDisabled ? "pause.circle" : "arrow.triangle.2.circlepath"
            )
        }
    }

    private func summaryCard(title: String, value: String, detail: String, icon: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.brand.opacity(0.08))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private func autoDownloadCard(_ report: AerialReport) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill((report.autoDownloadDisabled ? Theme.caution : Theme.brand).opacity(0.1))
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(report.autoDownloadDisabled ? Theme.caution : Theme.brand)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("自动下载与刷新服务")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Text(report.autoDownloadDisabled ? L10n.string("已禁用") : L10n.string("已开启"))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(report.autoDownloadDisabled ? Theme.caution : Theme.brand)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(
                            Capsule(style: .continuous)
                                .fill((report.autoDownloadDisabled ? Theme.caution : Theme.brand).opacity(0.1))
                        )
                }
                Text("由 launchd 服务 idleassetsd 管理。禁用时会安装一个随系统启动的本机守护项，重启后仍保持禁用；建议先禁用自动下载，再移除视频。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                if report.autoDownloadDisabled {
                    showEnableConfirmation = true
                } else {
                    showDisableConfirmation = true
                }
            } label: {
                Text(report.autoDownloadDisabled ? L10n.string("恢复自动更新") : L10n.string("禁用自动更新"))
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(store.isBusy)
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

    private func selectionCard(_ report: AerialReport) -> some View {
        let removal = store.removalAssets
        let kept = report.assets.filter { $0.isDownloaded && store.isKept($0) }.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("保留与移除")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
            }

            Text("推荐保留当前壁纸，其余已下载素材可移除。当前壁纸不会被删除；你仍可手动勾选要保留的视频。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button {
                    store.applyRecommended()
                } label: {
                    Label(L10n.string("采用推荐（只保留当前）"), systemImage: "checkmark.circle")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    store.keepAll()
                } label: {
                    Label(L10n.string("全部保留"), systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(SecondaryButtonStyle())
                Spacer(minLength: 8)
                Text(L10n.format("保留 %d 个 · 移除 %d 个 · %@", kept, removal.count, ByteText.string(store.removalBytes)))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Button {
                    showRemovalConfirmation = true
                } label: {
                    Label(L10n.string("移除未保留…"), systemImage: "trash")
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(removal.isEmpty || store.isBusy)
            }

            HStack(spacing: 5) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 10))
                Text("移除会永久删除系统文件，不进入废纸篓；需要管理员权限。当前壁纸已从移除范围中排除。")
                    .font(.system(size: 10.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.secondary)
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

    private func assetsSection(_ report: AerialReport) -> some View {
        let assets = report.assets.filter { !onlyDownloaded || $0.isDownloaded }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("航拍素材")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(L10n.format("%d 个", assets.count))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.06)))
                Spacer(minLength: 8)
                Toggle(isOn: $onlyDownloaded) {
                    Text(L10n.string("只看已下载"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.checkbox)
            }

            if assets.isEmpty {
                Text("没有可显示的动态壁纸素材。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.card)
                    )
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 230, maximum: 305), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(assets) { asset in
                        AerialAssetCard(
                            asset: asset,
                            isKept: store.isKept(asset),
                            onToggle: { store.toggleKeep(asset) },
                            onReveal: {
                                if let path = asset.videoPath ?? asset.previewPath {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
                                }
                            }
                        )
                    }
                }
            }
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

    private var footer: some View {
        HStack(spacing: 10) {
            Text("视频属于系统动态航拍资源；移除前请确认保留清单。")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button {
                Task { await store.scan() }
            } label: {
                HStack(spacing: 6) {
                    if store.isLoading || store.isBusy {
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
            .disabled(store.isLoading || store.isBusy)
        }
    }
}

private struct AerialAssetCard: View {
    let asset: AerialAsset
    let isKept: Bool
    let onToggle: () -> Void
    let onReveal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AerialPreviewImage(path: asset.previewPath)
                .frame(height: 128)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(alignment: .topLeading) {
                    if asset.isCurrent {
                        Text(L10n.string("当前"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule(style: .continuous).fill(Theme.brand))
                            .padding(8)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if !asset.isDownloaded {
                        Text(L10n.string("未下载"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule(style: .continuous).fill(.regularMaterial))
                            .padding(8)
                    } else if !asset.isCurrent {
                        Text(L10n.string("可移除"))
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(Theme.caution)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule(style: .continuous).fill(.regularMaterial))
                            .padding(8)
                    }
                }

            VStack(alignment: .leading, spacing: 7) {
                Text(asset.name)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .help(asset.englishName)
                Text(asset.subcategory ?? asset.category)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(asset.isDownloaded ? ByteText.string(asset.bytes) : L10n.string("未下载"))
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Spacer(minLength: 4)
                    Toggle(isOn: Binding(
                        get: { isKept },
                        set: { _ in onToggle() }
                    )) {
                        Text(L10n.string("保留"))
                            .font(.system(size: 10.5))
                    }
                    .toggleStyle(.checkbox)
                    .disabled(!asset.isDownloaded || asset.isCurrent)
                }

                HStack {
                    Button {
                        onReveal()
                    } label: {
                        Text(L10n.string("在访达中显示"))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.brand)
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 0)
                    if asset.isCurrent {
                        Text(L10n.string("正在使用"))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(11)
        }
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Theme.card)
        )
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(asset.isCurrent ? Theme.brand.opacity(0.45) : Theme.hairline, lineWidth: 1)
        )
    }
}

private struct AerialPreviewImage: View {
    let path: String?

    var body: some View {
        if let path, let image = NSImage(contentsOfFile: path) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                LinearGradient(
                    colors: [Theme.brand.opacity(0.14), Theme.brand.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Image(systemName: "photo")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Theme.brand.opacity(0.4))
            }
        }
    }
}

private struct AerialRemovalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let assets: [AerialAsset]
    let bytes: Int64
    let onConfirm: () -> Void
    let onCancel: () -> Void
    @State private var acknowledged = false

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
                    Text("移除未保留的动态壁纸")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                    Text("需要管理员权限")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            Text(L10n.format("将永久删除 %d 个视频，释放约 %@。", assets.count, ByteText.string(bytes)))
                .font(.system(size: 13, weight: .semibold))
            Text("这些文件位于系统动态壁纸目录，不会进入废纸篓。当前正在使用的壁纸不在移除范围内。如果自动下载未禁用，系统可能重新下载。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(assets.prefix(8)) { asset in
                    Text("• \(asset.name)")
                        .font(.system(size: 11))
                        .lineLimit(1)
                }
                if assets.count > 8 {
                    Text(L10n.format("…以及另外 %d 个视频", assets.count - 8))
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
                Text("我理解这些视频会被永久删除，并且可能需要重新下载。")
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
                Button(L10n.string("以管理员身份移除")) {
                    onConfirm()
                    dismiss()
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(!acknowledged)
            }
        }
        .padding(24)
        .frame(width: 560, height: 470)
        .background(Theme.canvas)
    }
}
