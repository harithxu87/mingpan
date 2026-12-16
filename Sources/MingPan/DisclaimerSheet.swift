import SwiftUI

struct DisclaimerSheet: View {
    @Environment(\.dismiss) private var dismiss

    private var sections: [(title: String, body: String)] {
        [
            (
                L10n.string("你对清理负责"),
                L10n.string("明盘提供扫描、清理、恢复、Docker 镜像分析和只读磁盘检查。清理哪些项目、选择移入废纸篓还是永久删除，以及是否确认执行，都由你决定。专业模式的全盘大文件扫描不受内置路径词典保护，把文件移入废纸篓前需要额外确认。专业模式的 Docker 镜像分析会调用 Docker 命令行并按你的选择移除镜像或容器；这不是移入废纸篓，明盘无法撤销。你需自行确认这些镜像或容器不再需要，并承担相应数据丢失风险。恢复只会把文件复制到你选择的文件夹，不保证能够成功恢复。你使用明盘的风险由你自行承担，并需要自行负责：核对所选路径和说明、判断清理后的影响是否可以接受、为无法承受丢失的数据做好备份、确认自己有权删除这些文件，以及你确认执行的任何清理产生的后果。不要用明盘处理无法承受丢失的数据。路径词典提到的第三方产品（如 Docker、Xcode、JetBrains 等）仍受其各自条款约束。")
            ),
            (
                L10n.string("动态壁纸与管理员操作"),
                L10n.string("专业模式的动态壁纸工具会在管理员授权后，永久删除选中的系统航拍视频（不进入废纸篓），并可禁用 com.apple.idleassetsd 自动下载服务。移除可能影响动态壁纸和连续轮播，macOS 也可能重新下载；macOS 更新可能重新启用服务。请确认保留清单，并自行承担相关后果。")
            ),
            (
                L10n.string("废纸篓与永久删除"),
                L10n.string("清理不会自动发生，也不会定时发生，只有在你明确确认后才会执行。移入废纸篓的文件在清倒废纸篓前仍然占用空间；永久删除或已从废纸篓清空的内容，明盘无法恢复。开发者不保证数据恢复，也不提供备份或支持服务。")
            ),
            (
                L10n.string("不提供保证"),
                L10n.string("本软件按“现状”和“现有”提供，不附带任何明示或默示的保证，包括适销性、特定用途适用性、所有权和不侵权保证。开发者不保证应用没有错误、不中断、安全、准确或适合你的需求，也不保证恢复能够成功，或磁盘检查能发现所有问题。部分司法辖区不允许排除某些保证，因此本节部分内容可能不适用于你。")
            ),
            (
                L10n.string("责任限制"),
                L10n.string("在适用法律允许的最大范围内，开发者不对因使用或无法使用明盘而产生的任何直接、间接、偶然、特殊、后果性、示范性或惩罚性损害负责，也不对数据、利润、收入、商誉、商业机会或业务中断的损失，以及恢复、重建或替代服务的费用负责，即使已被告知可能发生此类损害。这包括因你的选择、永久删除、清倒废纸篓，或应用故障、损坏、中断而导致的数据丢失。")
            ),
            (
                L10n.string("不能被放弃的权利"),
                L10n.string("本免责声明不排除或限制因欺诈、故意不当行为、重大过失、过失致人死亡或人身伤害，以及任何依据适用法律不能排除或限制的责任。如果某一条款被认定不可执行，其余条款继续有效。")
            ),
            (
                L10n.string("接受与适用"),
                L10n.string("使用明盘即表示你已阅读并接受本免责声明和 MIT 许可证。本免责声明是对 MIT 许可证的补充，不取代你依据适用法律享有的强制性权利，也不构成法律意见。")
            )
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(sections.indices, id: \.self) { index in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(sections[index].title)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(sections[index].body)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 470)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            HStack {
                Spacer()
                Button(L10n.string("关闭")) {
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 680)
        .background(Theme.canvas)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.caution.opacity(0.1))
                Image(systemName: "doc.text")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.caution)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string("免责声明"))
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                Text(L10n.string("最后更新：2026-12-16"))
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
}
