import Foundation

public enum SystemDataKind: String, Sendable, CaseIterable {
    case appCaches
    case appSupport
    case containers
    case groupContainers
    case developer
    case logs
    case systemAssets
    case systemCaches
    case systemLogs
    case dockerImage
}

public struct SystemDataEntry: Identifiable, Sendable, Equatable {
    public let id: String
    public let kind: SystemDataKind
    public let path: String
    public let bytes: Int64
    public let fileCount: Int
    public let permissionDenied: Bool
    public let isIncomplete: Bool

    public init(
        id: String,
        kind: SystemDataKind,
        path: String,
        bytes: Int64,
        fileCount: Int,
        permissionDenied: Bool,
        isIncomplete: Bool
    ) {
        self.id = id
        self.kind = kind
        self.path = path
        self.bytes = bytes
        self.fileCount = fileCount
        self.permissionDenied = permissionDenied
        self.isIncomplete = isIncomplete
    }
}

public enum SystemDataRecommendation: String, Sendable {
    case safe
    case confirm
}

public enum AppLeftoverKind: String, Sendable, CaseIterable {
    case container
    case groupContainer
    case applicationScript
    case cache
    case appSupport
    case preference
    case savedState
    case httpStorage
    case webKit
}

public struct AppLeftoverPath: Identifiable, Sendable, Equatable {
    public let id: String
    public let kind: AppLeftoverKind
    public let path: String
    public let bytes: Int64
    public let fileCount: Int
    public let permissionDenied: Bool
    public let isIncomplete: Bool

    public init(
        id: String,
        kind: AppLeftoverKind,
        path: String,
        bytes: Int64,
        fileCount: Int,
        permissionDenied: Bool,
        isIncomplete: Bool
    ) {
        self.id = id
        self.kind = kind
        self.path = path
        self.bytes = bytes
        self.fileCount = fileCount
        self.permissionDenied = permissionDenied
        self.isIncomplete = isIncomplete
    }
}

public struct AppLeftoverCandidate: Identifiable, Sendable, Equatable {
    public let id: String
    public let bundleIdentifier: String
    public let displayName: String
    public let paths: [AppLeftoverPath]
    public let totalBytes: Int64
    public let strongestKind: AppLeftoverKind
    public let recommendation: SystemDataRecommendation

    public init(
        id: String,
        bundleIdentifier: String,
        displayName: String,
        paths: [AppLeftoverPath],
        totalBytes: Int64,
        strongestKind: AppLeftoverKind,
        recommendation: SystemDataRecommendation
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.paths = paths
        self.totalBytes = totalBytes
        self.strongestKind = strongestKind
        self.recommendation = recommendation
    }
}

public struct SystemDataReport: Sendable, Equatable {
    public let entries: [SystemDataEntry]
    public let leftovers: [AppLeftoverCandidate]
    public let installedAppCount: Int
    public let scannedAt: Date

    public init(
        entries: [SystemDataEntry],
        leftovers: [AppLeftoverCandidate],
        installedAppCount: Int,
        scannedAt: Date
    ) {
        self.entries = entries
        self.leftovers = leftovers
        self.installedAppCount = installedAppCount
        self.scannedAt = scannedAt
    }

    public var safeLeftovers: [AppLeftoverCandidate] {
        leftovers.filter { $0.recommendation == .safe }
    }

    public var confirmLeftovers: [AppLeftoverCandidate] {
        leftovers.filter { $0.recommendation == .confirm }
    }

    public var safeLeftoverBytes: Int64 {
        safeLeftovers.reduce(Int64(0)) { $0 + $1.totalBytes }
    }

    public var confirmLeftoverBytes: Int64 {
        confirmLeftovers.reduce(Int64(0)) { $0 + $1.totalBytes }
    }
}

public enum SystemDataScanner {
    private struct Root {
        let url: URL
        let kind: AppLeftoverKind
        let dropExtension: String?
        let requireExtension: String?
        let isFile: Bool
    }

    /// Read-only analysis of common System Data locations and likely uninstalled-app
    /// leftovers. Candidates are only hints and must be verified by the user.
    public static func scan(
        installedApps: [InstalledApplication],
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        includeSystemPaths: Bool = true,
        ignoredBundleIdentifiers: Set<String> = []
    ) -> SystemDataReport {
        let entries = scanSystemEntries(
            home: home,
            includeSystemPaths: includeSystemPaths
        )
        let leftovers = scanLeftovers(
            home: home,
            installedApps: installedApps,
            ignoredBundleIdentifiers: ignoredBundleIdentifiers
        )
        return SystemDataReport(
            entries: entries,
            leftovers: leftovers,
            installedAppCount: installedApps.count,
            scannedAt: Date()
        )
    }

    private static func scanSystemEntries(
        home: URL,
        includeSystemPaths: Bool
    ) -> [SystemDataEntry] {
        var candidates: [(SystemDataKind, URL)] = [
            (.appCaches, home.appendingPathComponent("Library/Caches", isDirectory: true)),
            (.appSupport, home.appendingPathComponent("Library/Application Support", isDirectory: true)),
            (.containers, home.appendingPathComponent("Library/Containers", isDirectory: true)),
            (.groupContainers, home.appendingPathComponent("Library/Group Containers", isDirectory: true)),
            (.developer, home.appendingPathComponent("Library/Developer", isDirectory: true)),
            (.logs, home.appendingPathComponent("Library/Logs", isDirectory: true))
        ]
        if includeSystemPaths {
            candidates.append(contentsOf: [
                (.systemAssets, URL(fileURLWithPath: "/Library/Application Support/com.apple.idleassetsd", isDirectory: true)),
                (.systemCaches, URL(fileURLWithPath: "/Library/Caches", isDirectory: true)),
                (.systemLogs, URL(fileURLWithPath: "/Library/Logs", isDirectory: true))
            ])
        }
        if let host = DockerService.hostImage(home: home) {
            candidates.append((.dockerImage, URL(fileURLWithPath: host.path)))
        }

        let manager = FileManager.default
        return candidates.compactMap { kind, url in
            guard manager.fileExists(atPath: url.path) else { return nil }
            let measurement = SizeCalculator.measure(url: url)
            return SystemDataEntry(
                id: "\(kind.rawValue)::\(url.path)",
                kind: kind,
                path: url.path,
                bytes: measurement.bytes,
                fileCount: measurement.fileCount,
                permissionDenied: measurement.permissionDenied,
                isIncomplete: measurement.isIncomplete
            )
        }
        .sorted { $0.bytes > $1.bytes }
    }

    private static func scanLeftovers(
        home: URL,
        installedApps: [InstalledApplication],
        ignoredBundleIdentifiers: Set<String>
    ) -> [AppLeftoverCandidate] {
        let installedIDs = Set(installedApps.map { $0.bundleIdentifier.lowercased() })
        let ignored = Set(ignoredBundleIdentifiers.map { $0.lowercased() })
        let roots: [Root] = [
            Root(url: home.appendingPathComponent("Library/Containers", isDirectory: true), kind: .container, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/Group Containers", isDirectory: true), kind: .groupContainer, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/Application Scripts", isDirectory: true), kind: .applicationScript, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/Caches", isDirectory: true), kind: .cache, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/Application Support", isDirectory: true), kind: .appSupport, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/Preferences", isDirectory: true), kind: .preference, dropExtension: ".plist", requireExtension: ".plist", isFile: true),
            Root(url: home.appendingPathComponent("Library/Saved Application State", isDirectory: true), kind: .savedState, dropExtension: ".savedState", requireExtension: ".savedState", isFile: false),
            Root(url: home.appendingPathComponent("Library/HTTPStorages", isDirectory: true), kind: .httpStorage, dropExtension: nil, requireExtension: nil, isFile: false),
            Root(url: home.appendingPathComponent("Library/WebKit", isDirectory: true), kind: .webKit, dropExtension: nil, requireExtension: nil, isFile: false)
        ]

        let manager = FileManager.default
        var grouped: [String: [AppLeftoverPath]] = [:]

        for root in roots {
            guard let children = try? manager.contentsOfDirectory(
                at: root.url,
                includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey],
                options: []
            ) else {
                continue
            }
            for child in children {
                let fileName = child.lastPathComponent
                if let required = root.requireExtension,
                   !fileName.lowercased().hasSuffix(required.lowercased()) {
                    continue
                }
                if root.isFile {
                    guard (try? child.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
                } else {
                    guard (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
                }
                var base = fileName
                if let ext = root.dropExtension, base.lowercased().hasSuffix(ext.lowercased()) {
                    base.removeLast(ext.count)
                }
                guard let bundleID = normalizedBundleIdentifier(base, kind: root.kind) else { continue }
                guard !isSystemBundle(bundleID), !ignored.contains(bundleID) else { continue }
                guard !matchesInstalled(bundleID, installedIDs: installedIDs) else { continue }

                let measurement = SizeCalculator.measure(url: child)
                let path = AppLeftoverPath(
                    id: child.path,
                    kind: root.kind,
                    path: child.path,
                    bytes: measurement.bytes,
                    fileCount: measurement.fileCount,
                    permissionDenied: measurement.permissionDenied,
                    isIncomplete: measurement.isIncomplete
                )
                grouped[bundleID, default: []].append(path)
            }
        }

        return grouped.map { bundleID, paths in
            let sortedPaths = paths.sorted { $0.bytes > $1.bytes }
            let total = sortedPaths.reduce(Int64(0)) { $0 + $1.bytes }
            let strongKinds: [AppLeftoverKind] = [.container, .applicationScript, .groupContainer]
            let strongest = sortedPaths.first(where: { strongKinds.contains($0.kind) })?.kind
                ?? sortedPaths.first?.kind
                ?? .cache
            let regenerableKinds: Set<AppLeftoverKind> = [.cache, .savedState, .httpStorage, .webKit]
            let recommendation: SystemDataRecommendation = sortedPaths.allSatisfy {
                regenerableKinds.contains($0.kind)
            } ? .safe : .confirm
            return AppLeftoverCandidate(
                id: bundleID,
                bundleIdentifier: bundleID,
                displayName: displayName(for: bundleID),
                paths: sortedPaths,
                totalBytes: total,
                strongestKind: strongest,
                recommendation: recommendation
            )
        }
        .sorted {
            if $0.totalBytes != $1.totalBytes { return $0.totalBytes > $1.totalBytes }
            return $0.bundleIdentifier < $1.bundleIdentifier
        }
    }

    private static func normalizedBundleIdentifier(_ raw: String, kind: AppLeftoverKind) -> String? {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        // Team-prefixed containers/groups, e.g. 4S68FLC2TS.com.youku.mac.
        if let range = value.range(of: "^[A-Z0-9]{8,12}\\.", options: .regularExpression) {
            value.removeSubrange(range)
        }
        if kind == .groupContainer || kind == .applicationScript {
            if value.lowercased().hasPrefix("groups.") {
                value.removeFirst("groups.".count)
            } else if value.lowercased().hasPrefix("group.") {
                value.removeFirst("group.".count)
            }
        }
        let lower = value.lowercased()
        guard lower.contains(".") else { return nil }
        let components = lower.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count >= 2 else { return nil }
        guard components.allSatisfy({ part in
            !part.isEmpty && part.allSatisfy { ch in
                ch.isLetter || ch.isNumber || ch == "-" || ch == "_"
            }
        }) else {
            return nil
        }
        return lower
    }

    private static func isSystemBundle(_ bundleID: String) -> Bool {
        let lower = bundleID.lowercased()
        let prefixes = [
            "com.apple.", "group.com.apple.", "groups.com.apple.",
            "is.workflow.", "group.is.workflow.", "groups.is.workflow.",
            "com.apple", "apple."
        ]
        return prefixes.contains { lower.hasPrefix($0) }
    }

    private static func matchesInstalled(_ bundleID: String, installedIDs: Set<String>) -> Bool {
        if installedIDs.contains(bundleID) { return true }
        return installedIDs.contains { installed in
            bundleID.hasPrefix(installed + ".") || installed.hasPrefix(bundleID + ".")
        }
    }

    private static func displayName(for bundleID: String) -> String {
        for definition in AppProfileCatalog.all {
            if definition.bundleIdentifiers.contains(where: { $0.lowercased() == bundleID })
                || definition.bundlePrefixes.contains(where: { bundleID.hasPrefix($0.lowercased()) }) {
                return definition.text(for: AppEnvironment.language).name
            }
        }
        // Unknown app: use the last meaningful component. com.youku.mac -> Youku.
        let ignoredSuffixes: Set<String> = [
            "mac", "macos", "osx", "desktop", "app", "client", "helper", "pro", "lite"
        ]
        let components = bundleID.split(separator: ".").map(String.init)
        if let name = components.last(where: { component in
            !ignoredSuffixes.contains(component.lowercased())
                && !["com", "org", "net", "io", "cn", "me"].contains(component.lowercased())
        }) {
            return name.prefix(1).uppercased() + name.dropFirst()
        }
        return bundleID
    }
}
