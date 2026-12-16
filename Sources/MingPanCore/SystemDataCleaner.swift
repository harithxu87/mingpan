import Foundation

public struct SystemDataCleanupFailure: Identifiable, Sendable, Equatable {
    public let id: String
    public let bundleIdentifier: String
    public let path: String
    public let message: String
    public let isPermission: Bool

    public init(
        id: String,
        bundleIdentifier: String,
        path: String,
        message: String,
        isPermission: Bool = false
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.message = message
        self.isPermission = isPermission
    }
}

public struct SystemDataCleanupResult: Sendable, Equatable {
    public let succeededPaths: [String]
    public let skippedPaths: [String]
    public let failures: [SystemDataCleanupFailure]
    public let bytes: Int64

    public init(
        succeededPaths: [String],
        skippedPaths: [String],
        failures: [SystemDataCleanupFailure],
        bytes: Int64
    ) {
        self.succeededPaths = succeededPaths
        self.skippedPaths = skippedPaths
        self.failures = failures
        self.bytes = bytes
    }
}

/// Moves only direct children of known user Library roots to the Trash. It
/// rechecks the roots and symlinks so a stale or forged report cannot escape.
public struct SystemDataCleaner {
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

    private static let allowedRoots = [
        "Library/Containers",
        "Library/Group Containers",
        "Library/Application Scripts",
        "Library/Caches",
        "Library/Application Support",
        "Library/Preferences",
        "Library/Saved Application State",
        "Library/HTTPStorages",
        "Library/WebKit"
    ]

    public func trash(
        candidates: [AppLeftoverCandidate],
        home: URL,
        installedBundleIdentifiers: Set<String> = []
    ) -> SystemDataCleanupResult {
        let installed = Set(installedBundleIdentifiers.map { $0.lowercased() })
        let roots = Self.allowedRoots.map {
            home.appendingPathComponent($0, isDirectory: true).standardizedFileURL
        }
        var succeeded: [String] = []
        var skipped: [String] = []
        var failures: [SystemDataCleanupFailure] = []
        var bytes: Int64 = 0
        var seen = Set<String>()

        for candidate in candidates {
            let id = candidate.bundleIdentifier.lowercased()
            if installed.contains(id)
                || installed.contains(where: { id.hasPrefix($0 + ".") || $0.hasPrefix(id + ".") }) {
                for path in candidate.paths {
                    failures.append(
                        SystemDataCleanupFailure(
                            id: path.id,
                            bundleIdentifier: candidate.bundleIdentifier,
                            path: path.path,
                            message: AppEnvironment.text(
                                "这个应用现在已安装，已跳过残留清理。",
                                "This app is installed now; the leftover was skipped."
                            )
                        )
                    )
                }
                continue
            }

            for path in candidate.paths {
                let target = URL(fileURLWithPath: path.path).standardizedFileURL
                guard seen.insert(target.path).inserted else { continue }
                guard isAllowed(target, roots: roots, home: home) else {
                    failures.append(
                        SystemDataCleanupFailure(
                            id: path.id,
                            bundleIdentifier: candidate.bundleIdentifier,
                            path: path.path,
                            message: AppEnvironment.text(
                                "路径不在允许的用户资源库范围内，已跳过。",
                                "The path is outside the allowed user Library roots and was skipped."
                            )
                        )
                    )
                    continue
                }
                guard !isSymbolicLink(target) else {
                    failures.append(
                        SystemDataCleanupFailure(
                            id: path.id,
                            bundleIdentifier: candidate.bundleIdentifier,
                            path: path.path,
                            message: AppEnvironment.text(
                                "符号链接不会被清理。",
                                "Symbolic links are not cleaned."
                            )
                        )
                    )
                    continue
                }
                guard fileManager.fileExists(atPath: target.path) else {
                    skipped.append(target.path)
                    continue
                }
                do {
                    try trashHandler(target)
                    succeeded.append(target.path)
                    bytes += path.bytes
                } catch {
                    let permission = SizeCalculator.isPermissionError(error)
                    let message = permission
                        ? AppEnvironment.text(
                            "没有清理权限，可能需要在系统设置中授权。",
                            "No permission to clean. You may need to grant access in System Settings."
                        )
                        : AppEnvironment.text(
                            "清理失败：\(error.localizedDescription)",
                            "Cleanup failed: \(error.localizedDescription)"
                        )
                    failures.append(
                        SystemDataCleanupFailure(
                            id: path.id,
                            bundleIdentifier: candidate.bundleIdentifier,
                            path: path.path,
                            message: message,
                            isPermission: permission
                        )
                    )
                }
            }
        }

        return SystemDataCleanupResult(
            succeededPaths: succeeded,
            skippedPaths: skipped,
            failures: failures,
            bytes: bytes
        )
    }

    /// Builds an administrator shell command that moves validated leftovers to
    /// the user's Trash. Used only as an explicit fallback when TCC blocks a
    /// normal `FileManager.trashItem` operation. Existing Trash names are kept
    /// by choosing a numbered destination.
    public static func adminTrashCommand(paths: [String], home: URL) -> String? {
        let valid = paths.compactMap { raw -> String? in
            let target = URL(fileURLWithPath: raw).standardizedFileURL
            guard isAllowedPath(target, home: home), !isSymbolicLink(target),
                  FileManager.default.fileExists(atPath: target.path) else {
                return nil
            }
            return target.path
        }
        guard !valid.isEmpty else { return nil }
        let trash = home.appendingPathComponent(".Trash", isDirectory: true).path
        var script = "set -e\n/bin/mkdir -p \(shellQuote(trash))\n"
        for source in valid {
            script += "src=\(shellQuote(source))\n"
            script += "base=$(/usr/bin/basename \"$src\")\n"
            script += "dest=\(shellQuote(trash))/\"$base\"\n"
            script += "n=1\n"
            script += "while [ -e \"$dest\" ]; do n=$((n+1)); dest=\(shellQuote(trash))/\"$base $n\"; done\n"
            script += "/bin/mv \"$src\" \"$dest\"\n"
        }
        return script
    }

    private static func isAllowedPath(_ target: URL, home: URL) -> Bool {
        let roots = allowedRoots.map {
            home.appendingPathComponent($0, isDirectory: true).standardizedFileURL
        }
        let homePath = home.standardizedFileURL.path
        guard target.path.hasPrefix(homePath + "/") else { return false }
        return roots.contains { root in
            target.deletingLastPathComponent().standardizedFileURL.path == root.path
        }
    }

    private static func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func isAllowed(_ target: URL, roots: [URL], home: URL) -> Bool {
        let homePath = home.standardizedFileURL.path
        guard target.path.hasPrefix(homePath + "/") else { return false }
        return roots.contains { root in
            target.deletingLastPathComponent().standardizedFileURL.path == root.path
        }
    }

    private func isSymbolicLink(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true
    }
}
