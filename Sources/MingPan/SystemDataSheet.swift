import AppKit
import MingPanCore
import SwiftUI

struct SystemDataSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = SystemDataStore()
    @State private var showsAllCandidates = false
    @State private var showAerialSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if store.isLoading, store.report == nil {
                loading
            } else if let report = store.report {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        overview(report)
                        systemEntries(report)
                        leftoverSection(report)
                        if let message = store.errorMessage {
                            RiskCallout(risk: .caution, text: message)
                        }
                    }
                    .padding(.bottom, 4)
                }
            } else if let message = store.errorMessage {
                RiskCallout(risk: .caution, text: message)
                Spacer(minLength: 0)
            } else {
                loading
            }

            footer
        }
        .padding(24)
        .frame(width: 900, height: 720)
        .background(Theme.canvas)
        .task { await store.scanIfNeeded() }
        .sheet(isPresented: $showAerialSheet) {
            AerialAnalysisSheet()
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
                Text("只读分析；不会删除任何文件。")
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
            Text("正在分析 System Data 和已安装应用…")
                .font(.system(size: 13, weight: .semibold))
            Text("会测量用户资源库和部分系统目录，可能需要几十秒。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 80)
        }
        .frame(maxWidth: .infinity)
    }

    private func overview(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("System Data 是系统分类，不是单个目录。以下是本机可解释的大项和卸载候选；不会删除任何文件。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let scanned = report.scannedAt as Date? {
                Text(L10n.format(
                    "已安装应用 %d 个 · 卸载候选 %d 个 · %@",
                    report.installedAppCount,
                    report.leftovers.count,
                    scanned.formatted(date: .omitted, time: .shortened)
                ))
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .monospacedDigit()
            }
        }
    }

    private func systemEntries(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline) {
                Text("System Data 主要来源")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
                Text(L10n.string("只读分析"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }

            VStack(spacing: 0) {
                ForEach(Array(report.entries.enumerated()), id: \.element.id) { index, entry in
                    SystemDataEntryRow(
                        entry: entry,
                        onReveal: { store.reveal(entry.path) },
                        onSpecial: entry.kind == .systemAssets ? { showAerialSheet = true } : nil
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
        }
    }

    private var strongCandidates: [AppLeftoverCandidate] {
        guard let report = store.report else { return [] }
        return report.leftovers.filter { candidate in
            candidate.paths.contains { path in
                path.kind == .container || path.kind == .groupContainer || path.kind == .applicationScript
            }
        }
    }

    private var shownCandidates: [AppLeftoverCandidate] {
        guard let report = store.report else { return [] }
        return showsAllCandidates ? report.leftovers : strongCandidates
    }

    private func leftoverSection(_ report: SystemDataReport) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text("卸载残留候选")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                Text(showsAllCandidates ? "\(report.leftovers.count)" : "\(strongCandidates.count) / \(report.leftovers.count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule(style: .continuous).fill(Color.primary.opacity(0.06)))
                Spacer(minLength: 0)
                Toggle(isOn: $showsAllCandidates) {
                    Text(L10n.string("显示全部候选"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                .toggleStyle(.checkbox)
                .help(L10n.string("默认只显示含应用容器、共享容器或应用脚本的候选；其他缓存、配置和状态文件可能更小或更容易误判。"))
            }

            Text("候选只表示没有匹配到当前已安装应用的 Bundle ID。helper、插件、CLI 工具或共享组件也可能被误判；请先在访达核对。本页面不提供删除。")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if shownCandidates.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .foregroundStyle(Theme.brand)
                    Text("没有发现明显未匹配的卸载残留。")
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
                    ForEach(Array(shownCandidates.enumerated()), id: \.element.id) { index, candidate in
                        SystemDataLeftoverRow(
                            candidate: candidate,
                            onReveal: { store.reveal($0) }
                        )
                        if index < shownCandidates.count - 1 {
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
            .disabled(store.isLoading)
        }
    }
}

private struct SystemDataEntryRow: View {
    let entry: SystemDataEntry
    let onReveal: () -> Void
    var onSpecial: (() -> Void)? = nil

    private var presentation: (title: String, icon: String, note: String) {
        switch entry.kind {
        case .appCaches:
            return (
                L10n.string("应用缓存"),
                "shippingbox",
                L10n.string("可重建；应用清理可覆盖大部分。")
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
                L10n.string("日志可以重新生成。")
            )
        case .systemAssets:
            return (
                L10n.string("动态壁纸/屏保资源"),
                "photo.on.rectangle.angled",
                L10n.string("Apple 动态壁纸和屏保资源，系统所有；应用不会删除。不用这些效果时可手动处理，但可能重新下载。")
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
                L10n.string("由 Docker 管理；不要手动删除 Docker.raw。")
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
                if let onSpecial {
                    Button {
                        onSpecial()
                    } label: {
                        Text(L10n.string("动态壁纸专项"))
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
    let onReveal: (String) -> Void
    @State private var expanded = false

    private var kindTitle: String {
        switch candidate.strongestKind {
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
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Theme.caution.opacity(0.1))
                    Image(systemName: "shippingbox")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.caution)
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
