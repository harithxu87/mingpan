import Foundation

public struct Cleaner {
    public typealias TrashHandler = (URL) throws -> Void

    private let fileManager: FileManager
    private let trashHandler: TrashHandler

    public init() {
        self.fileManager = .default
        self.trashHandler = { url in
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        }
    }

    public init(fileManager: FileManager, trashHandler: @escaping TrashHandler) {
        self.fileManager = fileManager
        self.trashHandler = trashHandler
    }

    /// Cleans only items that still pass the catalog guard. `.trash` uses the supplied trash
    /// handler (the system Trash by default); `.deletePermanently` removes the item directly.
    public func clean(
        items: [CleanupItem],
        rules: [CatalogRule],
        home: URL,
        disposition: CleanupDisposition
    ) -> CleanupReport {
        var succeeded: [CleanupItem] = []
        var failed: [CleanupFailure] = []
        var skipped: [CleanupItem] = []
        var seenPaths = Set<String>()

        for item in items {
            let target = item.url.standardizedFileURL
            guard seenPaths.insert(target.path).inserted else { continue }

            if let failure = PathGuard.validationFailure(for: item, rules: rules, home: home) {
                failed.append(
                    CleanupFailure(id: item.id, path: item.displayPath, message: failure)
                )
                continue
            }

            guard fileManager.fileExists(atPath: target.path) else {
                skipped.append(item)
                continue
            }

            do {
                switch disposition {
                case .trash:
                    try trashHandler(target)
                case .deletePermanently:
                    try fileManager.removeItem(at: target)
                }
                succeeded.append(item)
            } catch {
                let message = SizeCalculator.isPermissionError(error)
                    ? AppEnvironment.text(
                        "没有清理权限，可能需要在系统设置中授权。",
                        "No permission to clean. You may need to grant access in System Settings."
                    )
                    : AppEnvironment.text(
                        "清理失败：\(error.localizedDescription)",
                        "Cleanup failed: \(error.localizedDescription)"
                    )
                failed.append(
                    CleanupFailure(id: item.id, path: item.displayPath, message: message)
                )
            }
        }

        return CleanupReport(
            disposition: disposition,
            succeeded: succeeded,
            failed: failed,
            skipped: skipped
        )
    }
}
