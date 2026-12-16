import MingPanCore
import SwiftUI

private enum GuidedStep: Int, CaseIterable, Identifiable {
    case overview
    case safe
    case caution
    case reference
    case confirm
    case result

    var id: Int { rawValue }

    var number: Int? {
        switch self {
        case .overview: 1
        case .safe: 2
        case .caution: 3
        case .reference: 4
        case .confirm: 5
        case .result: nil
        }
    }

    var previous: GuidedStep {
        switch self {
        case .safe: .overview
        case .caution: .safe
        case .reference: .caution
        case .confirm: .reference
        case .overview, .result: .overview
        }
    }
}

struct GuidedCleanupView: View {
    @EnvironmentObject private var model: AppModel
    @State private var step: GuidedStep = .overview

    private var safeResults: [RuleScanResult] {
        model.results.filter { !$0.isEmptyAndClean && $0.displayedRisk == .safe }
    }

    private var cautionResults: [RuleScanResult] {
        model.results.filter { !$0.isEmptyAndClean && $0.displayedRisk == .caution }
    }

    private var referenceResults: [RuleScanResult] {
        model.results.filter { !$0.isEmptyAndClean && $0.displayedRisk == .reference }
    }

    var body: some View {
        VStack(spacing: 0) {
            if model.isInitialScanState {
                InitialScanningView(progress: model.progress)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if let banner = model.banner {
                            OutcomeBannerView(banner: banner)
                        }
                        if model.isScanning, model.hasAnyResults {
                            ScanProgressBanner(progress: model.progress)
                        }
                        if model.hasPermissionIssue {
                            PermissionBanner()
                        }
                        stepContent
                    }
                    .padding(.horizontal, 26)
                    .padding(.top, 16)
                    .padding(.bottom, 22)
                }

                Hairline()
                footer
            }
        }
        .onChange(of: model.banner?.id) { _, _ in
            if model.banner != nil, step == .confirm {
                step = .result
            }
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .overview:
            overview
        case .safe:
            itemStep(
                number: 2,
                title: L10n.string("可安全清理"),
                subtitle: L10n.string("这些项目通常可以重新生成。已默认选中可安全项，你可以逐项取消，再进入下一步。"),
                results: safeResults,
                emptyText: L10n.string("没有可安全清理的项目。"),
                showsSafeSelection: true
            )
        case .caution:
            itemStep(
                number: 3,
                title: L10n.string("需确认"),
                subtitle: L10n.string("这些项目不会被自动选中。只有你明确勾选的内容才会进入最终确认。"),
                results: cautionResults,
                emptyText: L10n.string("没有需要额外确认的项目。"),
                showsSafeSelection: false
            )
        case .reference:
            itemStep(
                number: 4,
                title: L10n.string("仅供了解"),
                subtitle: L10n.string("这些路径只提供说明，不会进入本次清理。读完可以进入最终确认。"),
                results: referenceResults,
                emptyText: L10n.string("没有仅供了解的项目。"),
                showsSafeSelection: false
            )
        case .confirm:
            confirmation
        case .result:
            result
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 14) {
            GuidedStepIndicator(current: .overview)
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.string("一步一步确认，再做一次清理"))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text(L10n.string("你不需要一次看完所有路径。接下来会分别确认可安全清理、需确认和仅供了解的项目，最后还会进入一次独立的清理确认。"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Label(L10n.string("可安全项默认选中"), systemImage: "checkmark.seal.fill")
                        .foregroundStyle(Theme.brand)
                    Label(L10n.string("需确认项默认不选"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.caution)
                }
                .font(.system(size: 10.5))
                .labelStyle(.titleAndIcon)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            HStack(spacing: 10) {
                GuidedSummaryCard(
                    icon: "checkmark.seal.fill",
                    title: L10n.string("可安全清理"),
                    bytes: model.safeBytes,
                    count: model.safeItems.count,
                    color: Theme.brand
                )
                GuidedSummaryCard(
                    icon: "exclamationmark.triangle.fill",
                    title: L10n.string("需确认"),
                    bytes: model.cautionBytes,
                    count: model.allItems.filter { $0.risk == .caution }.count,
                    color: Theme.caution
                )
                GuidedSummaryCard(
                    icon: "eye.fill",
                    title: L10n.string("仅供了解"),
                    bytes: model.referenceBytes,
                    count: model.allItems.filter { $0.risk == .reference }.count,
                    color: Theme.reference
                )
            }

            HStack(spacing: 10) {
                Button {
                    model.prepareGuidedCleanup()
                    step = .safe
                } label: {
                    Label(L10n.string("开始引导清理"), systemImage: "arrow.right.circle.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isBusy || model.results.isEmpty)
                .keyboardShortcut(.defaultAction)

                Button {
                    model.switchCleanupMode(guided: false)
                } label: {
                    Label(L10n.string("切换到高级列表"), systemImage: "list.bullet")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isBusy)
            }
        }
    }

    private func itemStep(
        number: Int,
        title: String,
        subtitle: String,
        results: [RuleScanResult],
        emptyText: String,
        showsSafeSelection: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            GuidedStepIndicator(current: step)
            GuidedStepHeader(number: number, title: title, subtitle: subtitle)

            if showsSafeSelection, !model.safeItems.isEmpty {
                HStack(spacing: 8) {
                    Button {
                        model.toggleAllSafeItems()
                    } label: {
                        Label(
                            model.areAllSafeItemsSelected
                                ? L10n.string("取消全部安全项")
                                : L10n.string("选中全部安全项"),
                            systemImage: model.areAllSafeItemsSelected
                                ? "checkmark.circle.fill"
                                : "checkmark.circle"
                        )
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.isBusy)
                    Spacer(minLength: 8)
                    Text(L10n.format("已选择 %d 项 · %@", model.selectedCount, ByteText.string(model.selectedBytes)))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }

            if results.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal")
                        .foregroundStyle(Theme.brand)
                    Text(emptyText)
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
                ForEach(results) { result in
                    RuleCardView(result: result)
                }
            }
        }
    }

    private var confirmation: some View {
        let items = model.selectedItems
        return VStack(alignment: .leading, spacing: 12) {
            GuidedStepIndicator(current: .confirm)
            GuidedStepHeader(
                number: 5,
                title: L10n.string("最终确认"),
                subtitle: L10n.string("核对本次要处理的清单。点击“清理选中项”后，还会弹出一次完整的清理确认页，选择移入废纸篓或永久删除。")
            )

            HStack(spacing: 10) {
                GuidedSummaryCard(
                    icon: "checkmark.seal.fill",
                    title: L10n.string("本次选择"),
                    bytes: model.selectedBytes,
                    count: items.count,
                    color: Theme.brand
                )
                GuidedSummaryCard(
                    icon: "checkmark.circle.fill",
                    title: L10n.string("可安全清理"),
                    bytes: items.filter { $0.risk == .safe }.reduce(0) { $0 + $1.bytes },
                    count: items.filter { $0.risk == .safe }.count,
                    color: Theme.brand
                )
                GuidedSummaryCard(
                    icon: "exclamationmark.triangle.fill",
                    title: L10n.string("需确认"),
                    bytes: items.filter { $0.risk == .caution }.reduce(0) { $0 + $1.bytes },
                    count: items.filter { $0.risk == .caution }.count,
                    color: Theme.caution
                )
            }

            if items.isEmpty {
                RiskCallout(
                    risk: .caution,
                    text: L10n.string("没有选中任何项目。返回上一步勾选，或取消本次引导。")
                )
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        HStack(alignment: .center, spacing: 9) {
                            Image(systemName: item.risk == .caution ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(item.risk == .caution ? Theme.caution : Theme.brand)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .lineLimit(1)
                                Text(item.displayPath)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer(minLength: 6)
                            Text(ByteText.string(item.bytes))
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .padding(.vertical, 6)
                        if index < items.count - 1 {
                            Hairline()
                        }
                    }
                }
                .padding(.horizontal, 12)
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
    }

    private var result: some View {
        VStack(alignment: .leading, spacing: 14) {
            GuidedStepHeader(
                number: nil,
                title: L10n.string("本次清理已完成"),
                subtitle: L10n.string("确认页已经完成清理操作。下面是处理结果；你可以返回概览，或重新扫描后开始下一次清理。")
            )
            if let banner = model.banner {
                OutcomeBannerView(banner: banner)
            } else {
                Text(L10n.string("没有可展示的清理结果。"))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if step != .overview, step != .result {
                Button {
                    step = step.previous
                } label: {
                    Label(L10n.string("上一步"), systemImage: "chevron.left")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(model.isBusy || model.isCleaning)
            }

            if step == .confirm {
                Text(L10n.format("已选择 %d 项 · %@", model.selectedCount, ByteText.string(model.selectedBytes)))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else if step != .overview, step != .result {
                Text(L10n.format("已选择 %d 项 · %@", model.selectedCount, ByteText.string(model.selectedBytes)))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            } else {
                Text(L10n.string("不会被自动清理；每一步都需要你确认。"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            switch step {
            case .overview:
                EmptyView()
            case .safe, .caution, .reference:
                Button {
                    switch step {
                    case .safe: step = .caution
                    case .caution: step = .reference
                    case .reference: step = .confirm
                    default: break
                    }
                } label: {
                    Label(L10n.string("下一步"), systemImage: "arrow.right")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isBusy || model.isCleaning)
            case .confirm:
                Button {
                    model.requestCleanup()
                } label: {
                    Label(L10n.string("清理选中项"), systemImage: "trash")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.selectedItems.isEmpty || model.isBusy)
            case .result:
                Button {
                    step = .overview
                } label: {
                    Label(L10n.string("完成"), systemImage: "checkmark")
                }
                .buttonStyle(SecondaryButtonStyle())
                Button {
                    model.startScan()
                    step = .overview
                } label: {
                    Label(L10n.string("重新扫描并再清理"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(model.isBusy)
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 13)
        .background(.ultraThinMaterial)
    }
}

private struct GuidedStepHeader: View {
    let number: Int?
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let number {
                    Text(L10n.format("第 %d 步 / 共 5 步", number))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
            }
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct GuidedStepIndicator: View {
    let current: GuidedStep

    private let labels: [(GuidedStep, String)] = [
        (.overview, "概览"),
        (.safe, "安全项"),
        (.caution, "需确认"),
        (.reference, "参考"),
        (.confirm, "确认")
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(labels.enumerated()), id: \.offset) { index, pair in
                let isCurrent = current == pair.0
                let isDone = current.number.map { $0 > index + 1 } ?? true
                HStack(spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(isCurrent || isDone ? Theme.brand : Color.primary.opacity(0.08))
                        if isDone, !isCurrent {
                            Image(systemName: "checkmark")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            Text("\(index + 1)")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(isCurrent ? .white : .secondary)
                        }
                    }
                    .frame(width: 18, height: 18)
                    Text(L10n.string(pair.1))
                        .font(.system(size: 9.5, weight: isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? Theme.brand : .secondary)
                        .lineLimit(1)
                }
                .opacity(isCurrent || isDone ? 1 : 0.55)
                if index < labels.count - 1 {
                    Rectangle()
                        .fill(isDone ? Theme.brand.opacity(0.45) : Color.primary.opacity(0.1))
                        .frame(height: 1)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct GuidedSummaryCard: View {
    let icon: String
    let title: String
    let bytes: Int64
    let count: Int
    let color: Color

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 26, height: 26)
                .background(Circle().fill(color.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(ByteText.string(bytes))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(L10n.format("%d 项", count))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(color.opacity(0.13), lineWidth: 1)
        )
    }
}
