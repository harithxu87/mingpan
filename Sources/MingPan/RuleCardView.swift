import MingPanCore
import SwiftUI

struct RuleCardView: View {
    let result: RuleScanResult

    @EnvironmentObject private var model: AppModel
    @State private var showsAllItems = false

    private let visibleItemLimit = 10

    private var rule: CatalogRule { result.rule }
    private var items: [CleanupItem] { result.items }
    private var risk: RiskLevel { result.displayedRisk }
    private var riskColor: Color { Theme.riskColor(risk) }

    private var shownItems: [CleanupItem] {
        showsAllItems ? items : Array(items.prefix(visibleItemLimit))
    }

    private var hiddenItems: [CleanupItem] {
        Array(items.dropFirst(visibleItemLimit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            explanations

            if !result.issues.isEmpty || result.hasIncompleteItems {
                readingIssues
            }

            if !rule.isCleanable {
                RiskCallout(
                    risk: .reference,
                    text: L10n.string("这条路径只提供说明，明盘不会清理它。")
                )
            } else if result.displayedRisk == .caution {
                RiskCallout(
                    risk: .caution,
                    text: L10n.string("标记为「需确认」：不会被一键选中，清理前需要再次确认。")
                )
            }

            if rule.id == "docker-disk-image", model.isProfessional {
                dockerAnalysisPrompt
            }

            if rule.isCleanable, !items.isEmpty {
                Hairline()
                selectionArea
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .animation(.easeInOut(duration: 0.18), value: showsAllItems)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(riskColor.opacity(0.11))
                Image(systemName: rule.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(riskColor)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(rule.title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .lineLimit(2)
                    RiskBadge(risk: risk)
                    if AppProfileResolver.definition(forRuleID: rule.id) != nil {
                        ProfileInfoButton(
                            action: { model.showProfile(for: rule) },
                            help: L10n.format("关于 %@", rule.title)
                        )
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Text(rule.pathTemplate)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .help(rule.pathTemplate)
                        .layoutPriority(1)
                    Button {
                        model.reveal(rule)
                    } label: {
                        Text("在访达中显示")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Theme.brand)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .help(L10n.format("在访达中显示 %@", rule.pathTemplate))
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(sizeText)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(detailText)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var sizeText: String {
        guard !items.isEmpty else { return "—" }
        return ByteText.string(result.totalBytes)
    }

    private var detailText: String {
        guard rule.isCleanable else { return L10n.string("只读") }
        if rule.expandsChildren {
            return items.isEmpty ? "—" : L10n.format("%d 项", items.count)
        }
        if let item = items.first {
            return L10n.format("%d 个文件", item.fileCount)
        }
        return "—"
    }

    private var explanations: some View {
        VStack(alignment: .leading, spacing: 7) {
            InfoRow(label: L10n.string("作用"), text: rule.purpose)
            InfoRow(
                label: L10n.string(rule.isCleanable ? "为什么可以删" : "为什么不要直接删"),
                text: rule.why,
                labelColor: rule.isCleanable ? Theme.brand : Theme.caution
            )
            InfoRow(
                label: L10n.string(rule.isCleanable ? "清理后" : "如果直接删除"),
                text: rule.impact,
                labelColor: rule.isCleanable ? .secondary : Theme.caution
            )
            if let advice = rule.advice {
                InfoRow(
                    label: L10n.string(rule.isCleanable ? "提示" : "建议"),
                    text: advice,
                    labelColor: rule.isCleanable ? .secondary : Theme.brand
                )
            }
        }
    }

    private var readingIssues: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(Array(result.issues.prefix(2))) { issue in
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.caution)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(issue.path)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(issue.message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if result.issues.count > 2 {
                Text(L10n.format("还有 %d 条读取问题。", result.issues.count - 2))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            if result.hasIncompleteItems {
                Text("部分子项无法完整读取，显示的大小可能偏小。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.caution.opacity(0.07))
        )
    }

    private var dockerAnalysisPrompt: some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Theme.recovery.opacity(0.1))
                Image(systemName: "shippingbox")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.recovery)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("查看 Docker 内部镜像和容器")
                    .font(.system(size: 12, weight: .semibold))
                Text("需要移除时由 Docker 执行，并再次确认。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button(L10n.string("打开 Docker 分析")) {
                model.activeSheet = .dockerAnalysis
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.recovery.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Theme.recovery.opacity(0.12), lineWidth: 1)
        )
    }

    private var selectionArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            if rule.expandsChildren {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("选择具体项目")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    if result.safeItems.count > 1 {
                        Button {
                            model.toggleSafeItems(in: result)
                        } label: {
                            Text(
                                L10n.string(
                                    model.allSafeItemsSelected(in: result)
                                        ? "取消安全项"
                                        : "选中安全项"
                                )
                            )
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.brand)
                        }
                        .buttonStyle(.plain)
                        .disabled(model.isBusy)
                        .help("只选择标记为可安全清理的项目，不会选中“需确认”项")
                    }
                }

                ForEach(shownItems) { item in
                    ChildSelectionRow(item: item)
                }

                if items.count > visibleItemLimit {
                    HStack(spacing: 8) {
                        if !showsAllItems {
                            Text(L10n.format("还有 %d 项，共 %@", hiddenItems.count, ByteText.string(hiddenItems.reduce(0) { $0 + $1.bytes })))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Button {
                            showsAllItems.toggle()
                        } label: {
                            Text(showsAllItems ? L10n.string("收起") : L10n.format("显示全部 %d 项", items.count))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Theme.brand)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else if let item = items.first {
                DirectSelectionRow(item: item)
            }
        }
    }
}

private struct ChildSelectionRow: View {
    let item: CleanupItem
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Toggle("", isOn: selectionBinding)
                .labelsHidden()
                .toggleStyle(.checkbox)
                .disabled(model.isBusy)
                .accessibilityLabel(item.name)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(item.name)
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.name)
                    ProfileInfoButton(
                        action: { model.showProfile(for: item) },
                        help: L10n.format("关于 %@", item.name)
                    )
                    if item.risk == .caution {
                        RiskBadge(risk: .caution, compact: true)
                    }
                    if item.isIncomplete {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Theme.caution)
                            .help("部分内容无法完整读取")
                    }
                }
                Text(item.displayPath)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.displayPath)
            }

            Spacer(minLength: 8)

            Text(ByteText.string(item.bytes))
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(item.isIncomplete ? .secondary : .primary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var selectionBinding: Binding<Bool> {
        Binding(
            get: { model.isSelected(item) },
            set: { model.setSelected(item, $0) }
        )
    }
}

private struct DirectSelectionRow: View {
    let item: CleanupItem
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Toggle(isOn: selectionBinding) {
                HStack(spacing: 6) {
                    Text("选择清理此路径")
                        .font(.system(size: 13))
                    if item.isIncomplete {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(Theme.caution)
                            .help("部分内容无法完整读取")
                    }
                }
            }
            .toggleStyle(.checkbox)
            .disabled(model.isBusy)

            Spacer(minLength: 8)

            Text(L10n.format("%d 个文件", item.fileCount))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private var selectionBinding: Binding<Bool> {
        Binding(
            get: { model.isSelected(item) },
            set: { model.setSelected(item, $0) }
        )
    }
}
