import AppKit
import MingPanCore
import SwiftUI

struct ProfileSheet: View {
    let profile: ResolvedAppProfile

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    InfoRow(label: L10n.string("开发者"), text: profile.developer)
                    InfoRow(label: L10n.string("作用"), text: profile.summary)
                    InfoRow(label: L10n.string("这个目录"), text: profile.folderNote)
                    installedAppsSection
                    InfoRow(label: L10n.string("路径"), text: profile.cachePath)

                    if let website = profile.website {
                        websiteRow(website)
                    }

                    if model.isProfessional {
                        InfoRow(label: L10n.string("资料"), text: sourceNote)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 430)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            HStack {
                Text(L10n.string("应用名称和图标归各自权利人所有。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L10n.string("关闭")) {
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 690)
        .background(Theme.canvas)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 13) {
            profileIcon

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(profile.name)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !profile.isVerified {
                        Text(L10n.string("未验证"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.caution)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule(style: .continuous).fill(Theme.caution.opacity(0.11)))
                    }
                }

                HStack(spacing: 5) {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Text(L10n.format("目录：%@", profile.cacheName))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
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

    @ViewBuilder
    private var profileIcon: some View {
        if let app = profile.installedApps.first {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.brand.opacity(0.11))
                Image(systemName: profile.symbolName)
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)
        }
    }

    private var installedAppsSection: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(L10n.string("已安装应用"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 102, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 9) {
                if profile.installedApps.isEmpty {
                    Text(L10n.string("未检测到已安装的应用。"))
                        .font(.system(size: 13))
                        .foregroundStyle(.primary.opacity(0.9))
                } else {
                    ForEach(profile.installedApps) { app in
                        InstalledApplicationRow(
                            app: app,
                            showsBundleIdentifier: model.isProfessional
                        )
                    }
                }

                Text(L10n.string("版本来自已安装的应用；这个目录本身不记录统一的版本号。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func websiteRow(_ website: URL) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(L10n.string("官网"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 102, alignment: .leading)

            Button {
                NSWorkspace.shared.open(website)
            } label: {
                HStack(spacing: 5) {
                    Text(website.absoluteString)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .underline()
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 10, weight: .semibold))
                }
                .font(.system(size: 13))
                .foregroundStyle(Theme.brand)
            }
            .buttonStyle(.plain)
            .help(L10n.string("打开官网"))
            .accessibilityLabel(L10n.format("打开 %@ 的官网", profile.name))
        }
    }

    private var sourceNote: String {
        if profile.isVerified {
            if profile.installedApps.isEmpty {
                return L10n.string("这份资料来自内置应用信息；这台 Mac 上没有检测到匹配的已安装应用。")
            }
            return L10n.string("这份资料来自内置应用信息，并用本机已安装应用的元数据补充版本；应用更新后可能变化。")
        }
        if profile.installedApps.isEmpty {
            return L10n.string("明盘没有这个目录的已验证来源；名称、开发者和版本都未确认。")
        }
        return L10n.string("这份资料来自本机已安装应用的元数据，明盘还没有为它收录经过审核的应用简介；应用更新后可能变化。")
    }
}

private struct InstalledApplicationRow: View {
    let app: InstalledApplication
    let showsBundleIdentifier: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                .resizable()
                .interpolation(.high)
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(versionText)
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                if showsBundleIdentifier {
                    Text("Bundle ID: \(app.bundleIdentifier)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(app.bundleIdentifier)
                }
            }

            Spacer(minLength: 8)

            Button {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: app.path)])
            } label: {
                Text(L10n.string("在访达中显示"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.brand)
            }
            .buttonStyle(.plain)
            .help(L10n.format("在访达中显示 %@", app.name))
        }
    }

    private var versionText: String {
        guard let version = app.version, !version.isEmpty else {
            return L10n.string("版本未检测到")
        }
        return L10n.format("版本 %@", version)
    }
}
