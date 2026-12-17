import Foundation

// MARK: - Models

public struct ProToolRelatedPath: Identifiable, Sendable, Equatable {
    public enum Kind: String, Sendable, CaseIterable {
        case applicationSupport
        case caches
        case containers
        case groupContainers
        case applicationScripts
        case savedState
        case preferences
        case httpStorages
        case webKit
        case launchAgents

        public var title: String {
            switch self {
            case .applicationSupport: return "Application Support"
            case .caches: return "Caches"
            case .containers: return "Containers"
            case .groupContainers: return "Group Containers"
            case .applicationScripts: return "Application Scripts"
            case .savedState: return "Saved Application State"
            case .preferences: return "Preferences"
            case .httpStorages: return "HTTPStorages"
            case .webKit: return "WebKit"
            case .launchAgents: return "LaunchAgents"
            }
        }
    }

    public let id: String
    public let path: String
    public let label: String
    public let kind: Kind
    public let bytes: Int64

    public init(id: String, path: String, label: String, kind: Kind, bytes: Int64) {
        self.id = id
        self.path = path
        self.label = label
        self.kind = kind
        self.bytes = bytes
    }
}

public struct ProToolApp: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let bundleIdentifier: String
    public let path: String
    public let appBytes: Int64
    public let related: [ProToolRelatedPath]

    public init(
        id: String,
        name: String,
        bundleIdentifier: String,
        path: String,
        appBytes: Int64,
        related: [ProToolRelatedPath]
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.appBytes = appBytes
        self.related = related
    }

    public var relatedBytes: Int64 {
        related.reduce(0) { $0 + $1.bytes }
    }

    public var totalBytes: Int64 {
        appBytes + relatedBytes
    }
}

public struct ProToolFolder: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let path: String
    public let bytes: Int64
    public let isDirectory: Bool

    public init(id: String, name: String, path: String, bytes: Int64, isDirectory: Bool) {
        self.id = id
        self.name = name
        self.path = path
        self.bytes = bytes
        self.isDirectory = isDirectory
    }
}

public struct ProToolDeletedOpenFile: Identifiable, Sendable, Equatable {
    public let id: String
    public let processName: String
    public let pid: Int
    public let fd: String
    public let path: String
    public let bytes: Int64

    public init(id: String, processName: String, pid: Int, fd: String, path: String, bytes: Int64) {
        self.id = id
        self.processName = processName
        self.pid = pid
        self.fd = fd
        self.path = path
        self.bytes = bytes
    }
}

public struct ProToolStartupItem: Identifiable, Sendable, Equatable {
    public enum Scope: String, Sendable, CaseIterable {
        case userAgent
        case localAgent
        case localDaemon

        public var title: String {
            switch self {
            case .userAgent: return "用户 LaunchAgent"
            case .localAgent: return "本机 LaunchAgent"
            case .localDaemon: return "本机 LaunchDaemon"
            }
        }
    }

    public let id: String
    public let label: String
    public let path: String
    public let scope: Scope
    public let executable: String?
    public let runAtLoad: Bool
    public let keepAlive: Bool

    public init(
        id: String,
        label: String,
        path: String,
        scope: Scope,
        executable: String?,
        runAtLoad: Bool,
        keepAlive: Bool
    ) {
        self.id = id
        self.label = label
        self.path = path
        self.scope = scope
        self.executable = executable
        self.runAtLoad = runAtLoad
        self.keepAlive = keepAlive
    }
}

public struct ProToolIOSBackup: Identifiable, Sendable, Equatable {
    public let id: String
    public let directoryName: String
    public let deviceName: String
    public let productName: String?
    public let productVersion: String?
    public let lastBackup: Date?
    public let bytes: Int64
    public let isEncrypted: Bool

    public init(
        id: String,
        directoryName: String,
        deviceName: String,
        productName: String?,
        productVersion: String?,
        lastBackup: Date?,
        bytes: Int64,
        isEncrypted: Bool
    ) {
        self.id = id
        self.directoryName = directoryName
        self.deviceName = deviceName
        self.productName = productName
        self.productVersion = productVersion
        self.lastBackup = lastBackup
        self.bytes = bytes
        self.isEncrypted = isEncrypted
    }
}

public struct ProToolsDiskSpace: Sendable, Equatable {
    public let totalBytes: Int64
    public let freeBytes: Int64
    public let purgeableBytes: Int64

    public init(totalBytes: Int64, freeBytes: Int64, purgeableBytes: Int64) {
        self.totalBytes = max(0, totalBytes)
        self.freeBytes = max(0, min(freeBytes, totalBytes))
        self.purgeableBytes = max(0, purgeableBytes)
    }

    public var usedBytes: Int64 {
        max(0, totalBytes - freeBytes)
    }
}

// MARK: - Inventory

public enum ProToolsInventory {
    public static let lsofPath = "/usr/sbin/lsof"
    private static let backupInfoName = "Info.plist"

    // MARK: Related paths for an installed app

    public static func relatedPaths(
        bundleID: String,
        name: String,
        home: URL,
        fileManager: FileManager = .default
    ) -> [ProToolRelatedPath] {
        guard !bundleID.isEmpty else { return [] }
        let library = home.appendingPathComponent("Library", isDirectory: true)
        let support = library.appendingPathComponent("Application Support", isDirectory: true)
        let caches = library.appendingPathComponent("Caches", isDirectory: true)
        let containers = library.appendingPathComponent("Containers", isDirectory: true)
        let groupContainers = library.appendingPathComponent("Group Containers", isDirectory: true)
        let applicationScripts = library.appendingPathComponent("Application Scripts", isDirectory: true)
        let savedState = library.appendingPathComponent("Saved Application State", isDirectory: true)
        let preferences = library.appendingPathComponent("Preferences", isDirectory: true)
        let httpStorages = library.appendingPathComponent("HTTPStorages", isDirectory: true)
        let webKit = library.appendingPathComponent("WebKit", isDirectory: true)
        let launchAgents = library.appendingPathComponent("LaunchAgents", isDirectory: true)

        var exact: [(URL, ProToolRelatedPath.Kind, String)] = [
            (support.appendingPathComponent(bundleID), .applicationSupport, "应用支持（Bundle ID）"),
            (caches.appendingPathComponent(bundleID), .caches, "应用缓存"),
            (containers.appendingPathComponent(bundleID), .containers, "应用容器"),
            (applicationScripts.appendingPathComponent(bundleID), .applicationScripts, "应用脚本"),
            (savedState.appendingPathComponent("\(bundleID).savedState"), .savedState, "窗口状态"),
            (preferences.appendingPathComponent("\(bundleID).plist"), .preferences, "偏好设置"),
            (httpStorages.appendingPathComponent(bundleID), .httpStorages, "HTTP 存储"),
            (webKit.appendingPathComponent(bundleID), .webKit, "WebKit 数据"),
            (launchAgents.appendingPathComponent("\(bundleID).plist"), .launchAgents, "用户启动项")
        ]

        // Name-based matches are fallbacks only; bundle-ID paths always come first.
        if !name.isEmpty, name != bundleID {
            exact.append((support.appendingPathComponent(name), .applicationSupport, "应用支持（应用名）"))
            exact.append((caches.appendingPathComponent(name), .caches, "缓存（应用名）"))
            exact.append((preferences.appendingPathComponent("\(name).plist"), .preferences, "偏好设置（应用名）"))
        }

        if let groups = try? fileManager.contentsOfDirectory(
            at: groupContainers,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) {
            let needle = bundleID.lowercased()
            for group in groups where group.lastPathComponent.lowercased().hasSuffix(needle) {
                exact.append((group, .groupContainers, "共享容器"))
            }
        }

        var seen = Set<String>()
        return exact.compactMap { url, kind, label in
            let path = url.standardizedFileURL.path
            guard !seen.contains(path), fileManager.fileExists(atPath: path) else { return nil }
            seen.insert(path)
            let measurement = SizeCalculator.measure(url: url, fileManager: fileManager)
            return ProToolRelatedPath(
                id: path,
                path: path,
                label: label,
                kind: kind,
                bytes: measurement.bytes
            )
        }
    }

    public static func installedApps(
        home: URL,
        fileManager: FileManager = .default,
        apps: [InstalledApplication]? = nil
    ) -> [ProToolApp] {
        let source = apps ?? InstalledAppsIndex.shared.all()
        let userApps = home.appendingPathComponent("Applications", isDirectory: true).path
        var result: [ProToolApp] = []
        for app in source {
            let path = URL(fileURLWithPath: app.path).standardizedFileURL.path
            guard !path.hasPrefix("/System/") else { continue }
            guard path.hasPrefix("/Applications/") || path.hasPrefix(userApps + "/") else { continue }
            guard app.bundleIdentifier != "io.github.harithxu87.mingpan" else { continue }
            guard fileManager.fileExists(atPath: path) else { continue }
            let appBytes = SizeCalculator.measure(
                url: URL(fileURLWithPath: path),
                fileManager: fileManager
            ).bytes
            let related = relatedPaths(
                bundleID: app.bundleIdentifier,
                name: app.name,
                home: home,
                fileManager: fileManager
            )
            result.append(
                ProToolApp(
                    id: path,
                    name: app.name,
                    bundleIdentifier: app.bundleIdentifier,
                    path: path,
                    appBytes: appBytes,
                    related: related
                )
            )
        }
        return result.sorted {
            if $0.totalBytes != $1.totalBytes { return $0.totalBytes > $1.totalBytes }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    // MARK: Folder map

    public static func folderChildren(
        of root: URL,
        fileManager: FileManager = .default
    ) -> [ProToolFolder] {
        let urls = (try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var entries: [ProToolFolder] = []
        for url in urls {
            guard !SizeCalculator.isSymbolicLink(url: url) else { continue }
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let measurement = SizeCalculator.measure(url: url, fileManager: fileManager)
            entries.append(
                ProToolFolder(
                    id: url.standardizedFileURL.path,
                    name: url.lastPathComponent,
                    path: url.standardizedFileURL.path,
                    bytes: measurement.bytes,
                    isDirectory: isDirectory
                )
            )
        }
        return entries.sorted {
            if $0.bytes != $1.bytes { return $0.bytes > $1.bytes }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    // MARK: APFS / disk space

    public static func diskSpace(for url: URL = FileManager.default.homeDirectoryForCurrentUser) -> ProToolsDiskSpace? {
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else {
            return nil
        }
        let ordinary = values.volumeAvailableCapacity.map { Int64($0) } ?? 0
        let important = values.volumeAvailableCapacityForImportantUsage ?? ordinary
        let purgeable = max(0, important - ordinary)
        return ProToolsDiskSpace(
            totalBytes: Int64(total),
            freeBytes: important,
            purgeableBytes: purgeable
        )
    }

    public static func snapshots() async -> [LocalSnapshot] {
        await RecoveryEngine.localSnapshots()
    }

    // MARK: Process disk usage

    public static func parseLsofDeleted(_ output: String) -> [ProToolDeletedOpenFile] {
        var files: [ProToolDeletedOpenFile] = []
        for line in output.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("COMMAND ") else { continue }
            let columns = trimmed.split(separator: " ", maxSplits: 9, omittingEmptySubsequences: true)
            guard columns.count == 10,
                  let pid = Int(columns[1]),
                  let bytes = Int64(columns[6]) else { continue }
            let path = String(columns[9])
            guard path.hasPrefix("/") else { continue }
            let fd = String(columns[3])
            files.append(
                ProToolDeletedOpenFile(
                    id: "\(pid):\(fd):\(path)",
                    processName: String(columns[0]),
                    pid: pid,
                    fd: fd,
                    path: path,
                    bytes: bytes
                )
            )
        }
        return files
    }

    public static func deletedOpenFiles() -> [ProToolDeletedOpenFile] {
        guard let output = try? CommandRunner.run(
            executable: lsofPath,
            arguments: ["-nP", "+L1"]
        ) else {
            return []
        }
        return parseLsofDeleted(output.output)
    }

    // MARK: Startup items

    public static func parseLaunchPlist(
        _ data: Data,
        scope: ProToolStartupItem.Scope,
        path: String
    ) -> ProToolStartupItem? {
        guard let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        let label = dictionary["Label"] as? String
            ?? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        let arguments = dictionary["ProgramArguments"] as? [String]
        let executable = dictionary["Program"] as? String ?? arguments?.first
        let runAtLoad = dictionary["RunAtLoad"] as? Bool ?? false
        let keepAlive: Bool
        if let flag = dictionary["KeepAlive"] as? Bool {
            keepAlive = flag
        } else {
            keepAlive = dictionary["KeepAlive"] != nil
        }
        return ProToolStartupItem(
            id: path,
            label: label,
            path: path,
            scope: scope,
            executable: executable,
            runAtLoad: runAtLoad,
            keepAlive: keepAlive
        )
    }

    public static func startupItems(
        home: URL,
        fileManager: FileManager = .default
    ) -> [ProToolStartupItem] {
        let locations: [(URL, ProToolStartupItem.Scope)] = [
            (home.appendingPathComponent("Library/LaunchAgents", isDirectory: true), .userAgent),
            (URL(fileURLWithPath: "/Library/LaunchAgents", isDirectory: true), .localAgent),
            (URL(fileURLWithPath: "/Library/LaunchDaemons", isDirectory: true), .localDaemon)
        ]
        var items: [ProToolStartupItem] = []
        for (root, scope) in locations {
            let files = (try? fileManager.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )) ?? []
            for file in files where file.pathExtension == "plist" {
                guard let data = try? Data(contentsOf: file),
                      let item = parseLaunchPlist(data, scope: scope, path: file.path) else { continue }
                items.append(item)
            }
        }
        return items.sorted {
            if $0.scope != $1.scope { return $0.scope.rawValue < $1.scope.rawValue }
            return $0.label.localizedStandardCompare($1.label) == .orderedAscending
        }
    }

    // MARK: iOS backups

    public static func parseIOSBackupInfo(
        _ data: Data,
        directoryName: String,
        bytes: Int64
    ) -> ProToolIOSBackup? {
        guard let object = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dictionary = object as? [String: Any] else {
            return nil
        }
        let deviceName = dictionary["Device Name"] as? String
            ?? dictionary["Display Name"] as? String
            ?? "Unknown device"
        return ProToolIOSBackup(
            id: directoryName,
            directoryName: directoryName,
            deviceName: deviceName,
            productName: dictionary["Product Name"] as? String,
            productVersion: dictionary["Product Version"] as? String,
            lastBackup: dictionary["Last Backup Date"] as? Date,
            bytes: bytes,
            isEncrypted: dictionary["IsEncrypted"] as? Bool ?? false
        )
    }

    public static func iosBackups(
        home: URL,
        fileManager: FileManager = .default
    ) -> [ProToolIOSBackup] {
        let root = home.appendingPathComponent(
            "Library/Application Support/MobileSync/Backup",
            isDirectory: true
        )
        let directories = (try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        var backups: [ProToolIOSBackup] = []
        for directory in directories {
            let isDirectory = (try? directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDirectory else { continue }
            let infoURL = directory.appendingPathComponent(backupInfoName)
            guard let data = try? Data(contentsOf: infoURL) else { continue }
            let size = SizeCalculator.measure(url: directory, fileManager: fileManager).bytes
            if let backup = parseIOSBackupInfo(data, directoryName: directory.lastPathComponent, bytes: size) {
                backups.append(backup)
            }
        }
        return backups.sorted {
            if let lhs = $0.lastBackup, let rhs = $1.lastBackup, lhs != rhs { return lhs > rhs }
            if $0.bytes != $1.bytes { return $0.bytes > $1.bytes }
            return $0.deviceName.localizedStandardCompare($1.deviceName) == .orderedAscending
        }
    }
}
