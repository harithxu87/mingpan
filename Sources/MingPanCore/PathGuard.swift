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
            return AppEnvironment.text("路径不在内置清理词典中。", "This path is not in the built-in cleanup catalog.")
        }
        guard rule.isCleanable else {
            return AppEnvironment.text("这条路径只提供说明，不允许自动清理。", "This path is reference-only and cannot be cleaned by the app.")
        }

        let home = home.standardizedFileURL
        let root = PathResolver.resolve(rule.pathTemplate, home: home)
        let target = item.url.standardizedFileURL

        guard PathResolver.isDescendant(root, of: home) || PathResolver.isSamePath(root, home) else {
            return AppEnvironment.text("清理目标不在用户主目录内。", "The cleanup target is outside the user's home directory.")
        }
        guard !PathResolver.isSamePath(root, home) else {
            return AppEnvironment.text("清理目标不能是整个用户主目录。", "The cleanup target cannot be the entire home directory.")
        }

        if rule.expandsChildren {
            guard PathResolver.isDirectChild(target, of: root) else {
                return AppEnvironment.text("子项不在允许清理的目录范围内。", "The item is outside the directory allowed for this rule.")
            }
        } else {
            guard PathResolver.isSamePath(target, root) else {
                return AppEnvironment.text("清理目标与路径词典不一致。", "The cleanup target does not match the path catalog.")
            }
        }

        if SizeCalculator.isSymbolicLink(url: root) || SizeCalculator.isSymbolicLink(url: target) {
            return AppEnvironment.text("拒绝清理符号链接。", "Cleaning symbolic links is not allowed.")
        }

        return nil
    }
}
