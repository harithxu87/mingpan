import Foundation

public enum PathGuard {
    /// Returns a human-readable reason when an item must not be cleaned. `nil` means the
    /// request is inside the reviewed catalog and can proceed.
    public static func validationFailure(
        for item: CleanupItem,
        rules: [CatalogRule],
        home: URL
    ) -> String? {
        guard let rule = rules.first(where: { $0.id == item.ruleID }) else {
            return "路径不在内置清理词典中。"
        }
        guard rule.isCleanable else {
            return "这条路径只提供说明，不允许自动清理。"
        }

        let home = home.standardizedFileURL
        let root = PathResolver.resolve(rule.pathTemplate, home: home)
        let target = item.url.standardizedFileURL

        guard PathResolver.isDescendant(root, of: home) || PathResolver.isSamePath(root, home) else {
            return "清理目标不在用户主目录内。"
        }
        guard !PathResolver.isSamePath(root, home) else {
            return "清理目标不能是整个用户主目录。"
        }

        if rule.expandsChildren {
            guard PathResolver.isDirectChild(target, of: root) else {
                return "子项不在允许清理的目录范围内。"
            }
        } else {
            guard PathResolver.isSamePath(target, root) else {
                return "清理目标与路径词典不一致。"
            }
        }

        if SizeCalculator.isSymbolicLink(url: root) || SizeCalculator.isSymbolicLink(url: target) {
            return "拒绝清理符号链接。"
        }

        return nil
    }
}
