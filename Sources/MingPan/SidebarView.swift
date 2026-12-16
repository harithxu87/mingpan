import AppKit
import MingPanCore
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var pendingLanguage: LanguagePreference?
    @State private var showsLanguageConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            brandHeader
            DiskUsageCard(usage: model.diskUsage)
            modeSwitcher
            userLevelSwitcher
            if model.mode == .clean {
                cleanupStyleSwitcher
            }

            if model.mode == .clean {
                if model.usesGuidedCleanup {
                    guidedInfoSection
                } else {
                    browseSection
                }
            } else {
                modeInfoSection
            }

            Spacer(minLength: 4)
            permissionBanner
            footer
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
                Text("看得懂的磁盘工具")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 4)
    }

    private var modeSwitcher: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("模式")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)

            HStack(spacing: 3) {
                ForEach(AppMode.allCases) { mode in
                    SidebarModeButton(mode: mode)
                }
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
        .padding(.horizontal, 2)
    }

    private var userLevelSwitcher: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text("操作风格")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Image(systemName: model.userLevel.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .help(model.userLevel.detail)
            }
            .padding(.horizontal, 8)

            HStack(spacing: 0) {
                ForEach(UserLevel.allCases) { level in
                    SidebarLevelButton(level: level)
                }
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
        }
        .padding(.horizontal, 2)
    }

    private var cleanupStyleSwitcher: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.string("清理方式"))
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 3) {
                cleanupStyleButton(
                    title: L10n.string("引导式"),
                    symbol: "list.number",
                    selected: model.usesGuidedCleanup,
                    action: { model.switchCleanupMode(guided: true) }
                )
                cleanupStyleButton(
                    title: L10n.string("高级列表"),
                    symbol: "list.bullet",
                    selected: !model.usesGuidedCleanup,
                    action: { model.switchCleanupMode(guided: false) }
                )
            }
            .padding(3)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
    }

    private func cleanupStyleButton(
        title: String,
        symbol: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .foregroundStyle(selected ? Theme.brand : .secondary)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Theme.brand.opacity(0.14) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
    }

    private var guidedInfoSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(L10n.string("逐步确认"), systemImage: "list.number")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Theme.brand)
            Text(L10n.string("先看扫描结果，再分别确认可安全项、需确认项和仅供了解项；最后还会进入一次清理确认。"))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(L10n.string("引导模式不会自动清理，任何文件在最终确认前都不会被移动。"))
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.brand.opacity(0.055))
        )
    }

    private var browseSection: some View {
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
    }

    private var modeInfoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(model.mode.title, systemImage: model.mode.symbolName)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(model.mode.accent)

            Text(
                model.mode == .recover
                    ? L10n.string("管理废纸篓、放回或复制文件，也可以查看 Time Machine 和本地快照。")
                    : L10n.string("只读查看卷和健康状态。分区、修复请用磁盘工具。")
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            if !model.isProfessional {
                Text(L10n.string("新手模式隐藏高级选项；可在上方切换。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(model.mode.accent.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(model.mode.accent.opacity(0.14), lineWidth: 1)
        )
    }

    @ViewBuilder
    private var permissionBanner: some View {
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
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Label("扫描只在本机进行，不上传", systemImage: "lock.shield")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                languageMenu
            }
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
        .alert(L10n.string("切换语言"), isPresented: $showsLanguageConfirmation) {
            Button(L10n.string("取消"), role: .cancel) {
                pendingLanguage = nil
            }
            Button(L10n.string("重启并切换")) {
                if let pendingLanguage {
                    LanguageManager.apply(pendingLanguage)
                }
                self.pendingLanguage = nil
            }
            .keyboardShortcut(.defaultAction)
        } message: {
            Text(L10n.string("切换语言会重新启动应用。正在进行的扫描、恢复或清理会中断，请等待操作完成后再切换。"))
        }
    }

    private var languageMenu: some View {
        Menu {
            Button {
                requestLanguageChange(.system)
            } label: {
                Text(menuTitle(for: .system))
            }

            Divider()

            Button {
                requestLanguageChange(.chinese)
            } label: {
                Text(menuTitle(for: .chinese))
            }

            Button {
                requestLanguageChange(.english)
            } label: {
                Text(menuTitle(for: .english))
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "globe")
                    .font(.system(size: 11, weight: .semibold))
                Text(LanguageManager.currentLanguage == .english ? "EN" : L10n.string("中文"))
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Theme.brand)
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.brand.opacity(0.08))
            )
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(L10n.string("语言"))
        .accessibilityLabel(L10n.string("语言"))
    }

    private func menuTitle(for preference: LanguagePreference) -> String {
        let selected = LanguageManager.preference == preference
        return selected ? "✓ \(preference.title)" : preference.title
    }

    private func requestLanguageChange(_ preference: LanguagePreference) {
        guard preference != LanguageManager.preference else { return }
        pendingLanguage = preference
        showsLanguageConfirmation = true
    }
}

private struct SidebarModeButton: View {
    @EnvironmentObject private var model: AppModel
    let mode: AppMode

    private var isSelected: Bool { model.mode == mode }

    var body: some View {
        Button {
            model.mode = mode
        } label: {
            VStack(spacing: 3) {
                Image(systemName: mode.symbolName)
                    .font(.system(size: 12, weight: .semibold))
                Text(mode.title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .foregroundStyle(isSelected ? mode.accent : Color.secondary)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? mode.accent.opacity(0.16) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(mode.subtitle)
        .accessibilityLabel(mode.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SidebarLevelButton: View {
    @EnvironmentObject private var model: AppModel
    let level: UserLevel

    private var isSelected: Bool { model.userLevel == level }

    var body: some View {
        Button {
            model.userLevel = level
        } label: {
            Text(level.title)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Theme.brand : Color.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Theme.brand.opacity(0.14) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(level.detail)
        .accessibilityLabel(level.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
        .help(L10n.string("可用容量按 Finder 和系统设置的口径计算，包含可清除空间。"))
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
