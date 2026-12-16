import AppKit
import MingPanCore
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            brandHeader
            DiskUsageCard(usage: model.diskUsage)

            VStack(alignment: .leading, spacing: 4) {
                Text("浏览")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 2)

                SidebarRow(
                    filter: .all,
                    count: model.totalRuleCount
                )
                ForEach(CleanupCategory.allCases) { category in
                    SidebarRow(
                        filter: .category(category),
                        count: model.ruleCount(for: category)
                    )
                }
            }

            Spacer(minLength: 8)

            if model.hasPermissionIssue {
                Button {
                    model.openFullDiskAccessSettings()
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.caution)
                            .padding(.top, 1)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("部分目录不可读")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("点此授权完全磁盘访问")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.caution.opacity(0.09))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(Theme.caution.opacity(0.18), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("打开系统设置中的完全磁盘访问权限")
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("扫描只在本机进行，不上传", systemImage: "lock.shield")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Button {
                    model.activeSheet = .safety
                } label: {
                    Label("安全说明", systemImage: "shield.lefthalf.filled")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
                .help("查看清理边界与安全设计")

                Button {
                    model.activeSheet = .disclaimer
                } label: {
                    Label(L10n.string("免责声明"), systemImage: "doc.text")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
                .help(L10n.string("查看免责声明"))
            }
            .padding(.horizontal, 8)
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(width: Theme.sidebarWidth, alignment: .leading)
        .background(.ultraThinMaterial)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Theme.hairline)
                .frame(width: 1)
        }
    }

    private var brandHeader: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 42, height: 42)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("明盘")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                Text("看得懂的磁盘清理")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

private struct SidebarRow: View {
    @EnvironmentObject private var model: AppModel

    let filter: SidebarFilter
    let count: Int

    @State private var isHovering = false

    private var isSelected: Bool {
        model.filter == filter
    }

    var body: some View {
        Button {
            model.filter = filter
        } label: {
            HStack(spacing: 10) {
                Image(systemName: filter.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(isSelected ? Theme.brand : .secondary)

                Text(filter.title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Theme.brand : .primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Theme.brand : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(
                                    isSelected
                                        ? Theme.brand.opacity(0.14)
                                        : Color.primary.opacity(0.055)
                                )
                        )
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? Theme.brand.opacity(0.11)
                            : (isHovering ? Color.primary.opacity(0.045) : Color.clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .accessibilityLabel(L10n.format("%@，%d 个路径", filter.title, count))
    }
}

private struct DiskUsageCard: View {
    let usage: DiskUsage?

    var body: some View {
        HStack(spacing: 12) {
            ring

            VStack(alignment: .leading, spacing: 3) {
                Text("本机磁盘")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                if let usage {
                    Text(L10n.format("已用 %@", ByteText.string(usage.usedBytes)))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(L10n.format("可用 %@", ByteText.string(usage.freeBytes)))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("读取中…")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("稍后重试")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.08), lineWidth: 7)
            Circle()
                .trim(from: 0, to: usage?.usedFraction ?? 0)
                .stroke(
                    LinearGradient(
                        colors: [Theme.brand, Theme.caution],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text(percentText)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .frame(width: 58, height: 58)
        .accessibilityLabel(L10n.format("磁盘已用 %@", percentText))
    }

    private var percentText: String {
        guard let usage else { return "—" }
        return "\(Int((usage.usedFraction * 100).rounded()))%"
    }
}
