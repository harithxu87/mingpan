import AppKit
import MingPanCore
import SwiftUI

struct SafetySheet: View {
    @Environment(\.dismiss) private var dismiss

    private var cleanableCount: Int {
        Catalog.current.filter(\.isCleanable).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 12) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("明盘如何保护你的文件")
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                    Text(L10n.format("内置 %d 条路径说明，其中 %d 条可以清理，其余只读。", Catalog.current.count, cleanableCount))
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

            VStack(alignment: .leading, spacing: 11) {
                SafetyPoint(
                    icon: "list.bullet.clipboard",
                    title: L10n.string("默认只清理白名单路径"),
                    detail: L10n.string("常规清理目标来自内置路径词典，清理前再次校验边界。专业模式的全盘大文件和系统数据残留是单独的高级流程，不在白名单内；前者移入废纸篓前需再次确认，后者会重新校验用户资源库根目录和已安装应用，并只移入废纸篓。")
                )
                SafetyPoint(
                    icon: "trash",
                    title: L10n.string("默认进入废纸篓"),
                    detail: L10n.string("移入废纸篓的文件可以恢复。永久删除不会经过废纸篓，需要你再次勾选确认。")
                )
                SafetyPoint(
                    icon: "eye",
                    title: L10n.string("只读路径不提供删除入口"),
                    detail: L10n.string("邮件、信息、本地备份、Docker.raw、模拟器设备等只展示并解释，不会被自动清理。专业模式的 Docker 镜像分析可以移除 Docker 管理的镜像和容器，但必须逐个确认，且不会直接删除 Docker.raw。专业模式的动态壁纸工具是另一个显式例外：可在管理员确认后移除选中的航拍视频，但当前壁纸不会被移除。")
                )
                SafetyPoint(
                    icon: "link.badge.plus",
                    title: L10n.string("不跟随符号链接"),
                    detail: L10n.string("扫描会跳过符号链接；删除目录时不会顺着链接删除目录之外的文件。")
                )
                SafetyPoint(
                    icon: "exclamationmark.triangle",
                    title: L10n.string("“可重新生成”不等于没有代价"),
                    detail: L10n.string("使用「需确认」的路径可能带来重新下载、首次加载变慢或旧归档丢失等影响，卡片里都写了。")
                )
                SafetyPoint(
                    icon: "lock.shield",
                    title: L10n.string("完全在本机完成"),
                    detail: L10n.string("应用不发起网络请求、不包含统计 SDK、不需要账号。完全磁盘访问权限只用于读取受保护目录。")
                )
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )

            HStack {
                Text("不会自动清空废纸篓；放回、复制、永久删除和清空都需要你明确确认；磁盘检查只读。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("知道了") {
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 610)
        .background(Theme.canvas)
    }
}

private struct SafetyPoint: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Theme.brand.opacity(0.1)))
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
