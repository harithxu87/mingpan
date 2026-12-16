import MingPanCore
import SwiftUI

struct CleanupConfirmationSheet: View {
    let items: [CleanupItem]
    let onConfirm: (CleanupDisposition) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var mode: CleanupDisposition = .trash
    @State private var acknowledgedCaution = false
    @State private var acknowledgedPermanent = false
    @State private var acknowledgedResponsibility = false
    @State private var showsDisclaimer = false

    private var cautionItems: [CleanupItem] {
        items.filter { $0.risk == .caution }
    }

    private var safeItems: [CleanupItem] {
        items.filter { $0.risk == .safe }
    }

    private var totalBytes: Int64 {
        items.reduce(0) { $0 + $1.bytes }
    }

    private var listHeight: CGFloat {
        min(CGFloat(items.count) * 46 + 12, 172)
    }

    private var canConfirm: Bool {
        guard !items.isEmpty else { return false }
        if !cautionItems.isEmpty && !acknowledgedCaution { return false }
        if mode == .deletePermanently && !acknowledgedPermanent { return false }
        if !acknowledgedResponsibility { return false }
        return true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            modeSection
            selectedSection

            if !cautionItems.isEmpty {
                cautionSection
            }

            if mode == .deletePermanently {
                permanentSection
            }

            responsibilitySection

            Hairline()
            footer
        }
        .padding(24)
        .frame(width: 650)
        .background(Theme.canvas)
        .sheet(isPresented: $showsDisclaimer) {
            DisclaimerSheet()
        }
        .onChange(of: mode) { _, newMode in
            if newMode == .trash {
                acknowledgedPermanent = false
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.brand.opacity(0.1))
                Image(systemName: "checklist")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text("确认清理")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                Text(L10n.format("已选择 %d 项，共 %@", items.count, ByteText.string(totalBytes)))
                    .font(.system(size: 12.5))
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
            .help("关闭")
            .accessibilityLabel("关闭")
        }
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("清理方式")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ModeChoice(
                    mode: .trash,
                    isSelected: mode == .trash
                ) {
                    mode = .trash
                }
                ModeChoice(
                    mode: .deletePermanently,
                    isSelected: mode == .deletePermanently
                ) {
                    mode = .deletePermanently
                }
            }
        }
    }

    private var selectedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("将清理的项目")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(L10n.format("安全 %d · 需确认 %d", safeItems.count, cautionItems.count))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        SelectedItemRow(item: item)
                        if index < items.count - 1 {
                            Rectangle()
                                .fill(Theme.hairline)
                                .frame(height: 1)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .frame(height: listHeight)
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

    private var cautionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            RiskCallout(
                risk: .caution,
                text: L10n.format("其中 %d 项标记为「需确认」，可能涉及重新下载、构建变慢或旧归档丢失。请先确认这些影响。", cautionItems.count)
            )
            Toggle(isOn: $acknowledgedCaution) {
                Text("我已了解「需确认」项目的清理影响")
                    .font(.system(size: 12, weight: .medium))
            }
            .toggleStyle(.checkbox)
        }
    }

    private var permanentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .padding(.top, 1)
                Text("永久删除不会进入废纸篓，删除后无法恢复。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .systemRed).opacity(0.07))
            )

            Toggle(isOn: $acknowledgedPermanent) {
                Text("我确认永久删除，无法恢复")
                    .font(.system(size: 12, weight: .medium))
            }
            .toggleStyle(.checkbox)
        }
    }

    private var responsibilitySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: $acknowledgedResponsibility) {
                Text(L10n.string("我已核对以上路径，接受免责声明，并对本次清理负责。"))
                    .font(.system(size: 12, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.checkbox)

            Button {
                showsDisclaimer = true
            } label: {
                Text(L10n.string("查看完整免责声明"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .buttonStyle(.plain)
            .help(L10n.string("查看免责声明"))
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button("取消") {
                dismiss()
            }
            .buttonStyle(SecondaryButtonStyle())
            .keyboardShortcut(.cancelAction)

            Spacer(minLength: 8)

            Label("清理前会再次校验路径边界", systemImage: "lock.shield")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)

            if mode == .trash {
                Button {
                    onConfirm(.trash)
                    dismiss()
                } label: {
                    Label("移到废纸篓", systemImage: "trash")
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!canConfirm)
                .keyboardShortcut(.defaultAction)
            } else {
                Button {
                    onConfirm(.deletePermanently)
                    dismiss()
                } label: {
                    Label("永久删除", systemImage: "trash.fill")
                }
                .buttonStyle(DangerButtonStyle())
                .disabled(!canConfirm)
                .keyboardShortcut(.defaultAction)
            }
        }
    }
}

private struct ModeChoice: View {
    let mode: CleanupDisposition
    let isSelected: Bool
    let action: () -> Void

    private var color: Color {
        mode == .trash ? Theme.brand : Color(nsColor: .systemRed)
    }

    private var icon: String {
        mode == .trash ? "trash" : "trash.fill"
    }

    private var title: String {
        L10n.string(mode == .trash ? "移到废纸篓" : "永久删除")
    }

    private var subtitle: String {
        mode == .trash
            ? L10n.string("可恢复 · 清倒废纸篓后释放空间")
            : L10n.string("立即释放 · 无法恢复")
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(color)
                    Spacer()
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? color : .secondary.opacity(0.45))
                }

                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? color.opacity(0.075) : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        isSelected ? color : Theme.hairline,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SelectedItemRow: View {
    let item: CleanupItem

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: item.risk.symbolName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.riskColor(item.risk))
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.system(size: 12.5))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.displayPath)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 8)

            Text(ByteText.string(item.bytes))
                .font(.system(size: 11.5, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .padding(.top, 1)
        }
        .padding(.vertical, 6)
    }
}
