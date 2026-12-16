import SwiftUI

enum AppMode: String, CaseIterable, Identifiable {
    case clean
    case recover
    case disks

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clean:
            return L10n.string("清理")
        case .recover:
            return L10n.string("恢复")
        case .disks:
            return L10n.string("磁盘")
        }
    }

    var subtitle: String {
        switch self {
        case .clean:
            return L10n.string("缓存与日志")
        case .recover:
            return L10n.string("废纸篓与误删")
        case .disks:
            return L10n.string("卷与健康")
        }
    }

    var symbolName: String {
        switch self {
        case .clean:
            return "sparkles"
        case .recover:
            return "clock.arrow.circlepath"
        case .disks:
            return "internaldrive"
        }
    }

    var accent: Color {
        switch self {
        case .clean:
            return Theme.brand
        case .recover:
            return Theme.recovery
        case .disks:
            return Theme.disk
        }
    }
}

enum UserLevel: String, CaseIterable, Identifiable {
    case novice
    case professional

    var id: String { rawValue }

    var title: String {
        switch self {
        case .novice:
            return L10n.string("新手")
        case .professional:
            return L10n.string("专业")
        }
    }

    var detail: String {
        switch self {
        case .novice:
            return L10n.string("保守模式：隐藏全盘扫描、卷检查和深度恢复说明。")
        case .professional:
            return L10n.string("显示技术信息、全盘大文件扫描、卷检查和深度恢复说明。")
        }
    }

    var symbolName: String {
        switch self {
        case .novice:
            return "leaf"
        case .professional:
            return "wrench.and.screwdriver"
        }
    }
}
