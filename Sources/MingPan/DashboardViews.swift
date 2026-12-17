import MingPanCore
import SwiftUI

struct HeaderView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(model.pageTitle)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .lineLimit(1)
                Text(model.pageSubtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            if !model.usesGuidedCleanup {
                SearchField(text: $model.searchText)
                    .frame(width: 228)
            }

            if model.isProfessional {
                Menu {
                    Button {
                        model.activeSheet = .largestFiles
                    } label: {
                        Label(L10n.string("全盘大文件"), systemImage: "externaldrive.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    Button {
                        model.activeSheet = .systemData
                    } label: {
                        Label(L10n.string("系统数据"), systemImage: "chart.pie.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    Button {
                        model.activeSheet = .dockerAnalysis
                    } label: {
                        Label(L10n.string("Docker"), systemImage: "shippingbox.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    Button {
                        model.activeSheet = .aerialWallpapers
                    } label: {
                        Label(L10n.string("动态壁纸"), systemImage: "photo.on.rectangle.angled")
                            .labelStyle(.titleAndIcon)
                    }
                    Divider()
                    Button {
                        model.activeSheet = .proToolsHub
                    } label: {
                        Label(L10n.string("专业工具箱"), systemImage: "square.grid.2x2.fill")
                            .labelStyle(.titleAndIcon)
                    }
                    Divider()
                    Button {
                        model.openDiskUtility()
                    } label: {
                        Label(L10n.string("磁盘工具"), systemImage: "wrench.and.screwdriver.fill")
                            .labelStyle(.titleAndIcon)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "wrench.and.screwdriver.fill")
                        Text(L10n.string("专业工具"))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .semibold))
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(0.055))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Theme.hairline, lineWidth: 1)
                    )
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(model.isCleaning)
                .help(L10n.string("全盘大文件、系统数据、Docker、动态壁纸、专业工具箱和磁盘工具"))
            }

            Button {
                model.startScan()
            } label: {
                HStack(spacing: 7) {
                    if model.isScanning {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.82)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(L10n.string(model.isScanning ? "扫描中" : "重新扫描"))
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.isBusy)
            .help("重新扫描所有已收录路径（⌘R）")
        }
        .padding(.horizontal, 26)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }
}

struct SummaryStrip: View {
    @EnvironmentObject private var model: AppModel

    private var isLoading: Bool {
        model.isScanning && model.results.isEmpty
    }

    var body: some View {
        HStack(spacing: 10) {
            SummaryPill(
                icon: "checkmark.seal.fill",
                title: L10n.string("可安全清理"),
                value: isLoading ? "—" : ByteText.string(model.safeBytes),
                color: Theme.brand,
                isActive: model.riskFilter == .safe,
                action: { model.toggleRiskFilter(.safe) }
            )
            SummaryPill(
                icon: "exclamationmark.triangle.fill",
                title: L10n.string("需确认"),
                value: isLoading ? "—" : ByteText.string(model.cautionBytes),
                color: Theme.caution,
                isActive: model.riskFilter == .caution,
                action: { model.toggleRiskFilter(.caution) }
            )
            SummaryPill(
                icon: "eye.fill",
                title: L10n.string("仅供了解"),
                value: isLoading ? "—" : ByteText.string(model.referenceBytes),
                color: Theme.reference,
                isActive: model.riskFilter == .reference,
                action: { model.toggleRiskFilter(.reference) }
            )

            Spacer(minLength: 8)

            Button {
                model.toggleAllSafeItems()
            } label: {
                HStack(spacing: 6) {
                    Image(
                        systemName: model.areAllSafeItemsSelected
                            ? "checkmark.circle.fill"
                            : "checkmark.circle"
                    )
                    Text(
                        L10n.string(
                            model.areAllSafeItemsSelected
                                ? "取消安全项"
                                : "选中全部安全项"
                        )
                    )
                }
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.isBusy || model.safeItems.isEmpty)
            .help("只选择标记为可安全清理的项目，不会选中“需确认”项")
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 14)
    }
}

struct InitialScanningView: View {
    let progress: ScanProgress

    var body: some View {
        VStack(spacing: 15) {
            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.09))
                ProgressView()
                    .controlSize(.large)
            }
            .frame(width: 76, height: 76)

            Text("正在读取本机路径")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
            Text("只读取路径和大小，不会修改文件。")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            ProgressView(value: progress.fraction)
                .progressViewStyle(.linear)
                .tint(Theme.brand)
                .frame(width: 340)

            Text(L10n.format("已完成 %d / %d 个路径", progress.completedRules, progress.totalRules))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, minHeight: 430)
        .padding(.vertical, 24)
    }
}

struct ScanProgressBanner: View {
    let progress: ScanProgress

    private var detail: String {
        var parts = [L10n.format("已完成 %d / %d", progress.completedRules, progress.totalRules)]
        if let title = progress.currentRuleTitle {
            parts.append(L10n.format("最近完成：%@", title))
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            VStack(alignment: .leading, spacing: 2) {
                Text("正在扫描")
                    .font(.system(size: 11.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            ProgressView(value: progress.fraction)
                .progressViewStyle(.linear)
                .tint(Theme.brand)
                .frame(width: 170)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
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

struct PermissionBanner: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "lock.open.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.caution)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text("部分受保护目录未能完整读取")
                    .font(.system(size: 12.5, weight: .semibold))
                Text("若要看邮件、信息、iOS 备份等目录的大小，请把「明盘」加入“完全磁盘访问权限”，然后重新扫描。缓存清理不受影响。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button {
                model.openFullDiskAccessSettings()
            } label: {
                Text("去授权")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.brand.opacity(0.1))
                    )
            }
            .buttonStyle(.plain)
            .help("打开系统设置中的完全磁盘访问权限")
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
}

struct OutcomeBannerView: View {
    let banner: OutcomeBanner
    @EnvironmentObject private var model: AppModel

    private var color: Color {
        banner.style == .success ? Theme.brand : Theme.caution
    }

    private var icon: String {
        banner.style == .success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(banner.message)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if banner.showTrashButton {
                Button {
                    model.openTrash()
                } label: {
                    Text("打开废纸篓")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .help("在访达中查看废纸篓，确认后再清倒")
            }

            Button {
                model.dismissBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("关闭提示")
            .accessibilityLabel("关闭提示")
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(0.075))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(color.opacity(0.16), lineWidth: 1)
        )
    }
}

struct BottomBar: View {
    @EnvironmentObject private var model: AppModel

    private var selectionTitle: String {
        if model.selectedCount == 0 {
            return L10n.string("尚未选择清理项")
        }
        return L10n.format("已选择 %d 项 · %@", model.selectedCount, ByteText.string(model.selectedBytes))
    }

    private var selectionSubtitle: String {
        if model.isCleaning {
            return L10n.string("正在清理，请稍候…")
        }
        if model.isScanning {
            return L10n.string("扫描完成后才能清理。")
        }
        if model.selectedCount == 0 {
            return L10n.string("勾选项目，或使用上方的“选中全部安全项”。")
        }
        if model.selectedCautionCount > 0 {
            return L10n.format("安全 %d 项 · 需确认 %d 项；下一步会再次确认。", model.selectedSafeCount, model.selectedCautionCount)
        }
        return L10n.string("全部是可安全清理的项目；下一步可选择移入废纸篓或永久删除。")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(selectionTitle)
                    .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(selectionSubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 10)

            Button("清空选择") {
                model.clearSelection()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.selectedCount == 0 || model.isBusy)

            Button {
                model.requestCleanup()
            } label: {
                if model.isCleaning {
                    HStack(spacing: 7) {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                        Text("正在清理")
                    }
                } else {
                    Label("清理选中项", systemImage: "trash")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(model.selectedCount == 0 || model.isBusy)
            .help("检查所选路径，然后选择移入废纸篓或永久删除")
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 13)
        .background(.ultraThinMaterial)
    }
}
