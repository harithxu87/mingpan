import Foundation

public struct TrashItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let url: URL
    public let bytes: Int64
    public let fileCount: Int
    public let modifiedAt: Date?
    public let isDirectory: Bool
    public let isIncomplete: Bool
    public let originalPath: String?

    public init(
        id: String,
        name: String,
        url: URL,
        bytes: Int64,
        fileCount: Int,
        modifiedAt: Date?,
        isDirectory: Bool,
        isIncomplete: Bool,
        originalPath: String? = nil
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.bytes = bytes
        self.fileCount = fileCount
        self.modifiedAt = modifiedAt
        self.isDirectory = isDirectory
        self.isIncomplete = isIncomplete
        self.originalPath = originalPath
    }
}

public struct RecoveryRestoreResult: Sendable, Equatable {
    public let source: URL
    public let destination: URL
    public let bytes: Int64

    public init(source: URL, destination: URL, bytes: Int64) {
        self.source = source
        self.destination = destination
        self.bytes = bytes
    }
}

public enum RecoveryError: Error, LocalizedError, Equatable {
    case sourceMissing
    case destinationNotDirectory
    case destinationExists(String)
    case originalLocationUnknown
    case copyFailed(String)
    case moveFailed(String)
    case deleteFailed(String)

    public var errorDescription: String? {
        switch self {
        case .sourceMissing:
            return AppEnvironment.text(
                "原文件已经不在废纸篓中。",
                "The original item is no longer in the Trash."
            )
        case .destinationNotDirectory:
            return AppEnvironment.text(
                "请选择一个文件夹作为恢复位置。",
                "Choose a folder as the restore destination."
            )
        case .destinationExists(let path):
            return AppEnvironment.text(
                "原位置已有同名项目：\(path)",
                "An item with the same name already exists at the original location: \(path)"
            )
        case .originalLocationUnknown:
            return AppEnvironment.text(
                "没有找到这个项目的原始位置；可以使用“恢复到…”选择文件夹。",
                "No original location was recorded; use “Restore to…” to choose a folder."
            )
        case .copyFailed(let message):
            return AppEnvironment.text(
                "恢复失败：\(message)",
                "Restore failed: \(message)"
            )
        case .moveFailed(let message):
            return AppEnvironment.text(
                "放回失败：\(message)",
                "Put back failed: \(message)"
            )
        case .deleteFailed(let message):
            return AppEnvironment.text(
                "删除失败：\(message)",
                "Delete failed: \(message)"
            )
        }
    }
}

public struct LocalSnapshot: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let date: Date?
    public let isSystemUpdate: Bool

    public init(id: String, name: String, date: Date?, isSystemUpdate: Bool) {
        self.id = id
        self.name = name
        self.date = date
        self.isSystemUpdate = isSystemUpdate
    }
}

public struct RecoveryEnvironment: Sendable, Equatable {
    public let trashItems: [TrashItem]
    public let snapshots: [LocalSnapshot]
    public let timeMachineConfigured: Bool
    public let photoRecPath: String?

    public init(
        trashItems: [TrashItem],
        snapshots: [LocalSnapshot],
        timeMachineConfigured: Bool,
        photoRecPath: String?
    ) {
        self.trashItems = trashItems
        self.snapshots = snapshots
        self.timeMachineConfigured = timeMachineConfigured
        self.photoRecPath = photoRecPath
    }
}

public enum RecoveryEngine {
    public static let timeMachineAppPath = "/System/Applications/Time Machine.app"
    public static let photoRecGuideURL = URL(string: "https://www.cgsecurity.org/wiki/PhotoRec")!

    private static let photoRecCandidates = [
        "/opt/homebrew/sbin/photorec",
        "/opt/homebrew/bin/photorec",
        "/usr/local/sbin/photorec",
        "/usr/local/bin/photorec",
        "/usr/bin/photorec"
    ]

    /// Reads only top-level Trash entries. Every item is measured without
    /// following symbolic links. The result is read-only.
    public static func trashItems(
        home: URL,
        fileManager: FileManager = .default
    ) async -> [TrashItem] {
        let trashURL = home.appendingPathComponent(".Trash", isDirectory: true)
        guard let urls = try? fileManager.contentsOfDirectory(
            at: trashURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey],
            options: []
        ) else {
            return []
        }

        let putBackURL = trashURL.appendingPathComponent(".DS_Store")
        var putBack: [String: TrashPutBack] = [:]
        if let data = try? Data(contentsOf: putBackURL) {
            for record in DsStoreParser.putBackRecords(data: data) {
                putBack[record.trashName] = record
            }
        }

        var items: [TrashItem] = []
        for url in urls {
            if Task.isCancelled { break }
            if url.lastPathComponent == ".DS_Store" { continue }

            let resourceValues = try? url.resourceValues(
                forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]
            )
            if resourceValues?.isSymbolicLink == true { continue }

            let measurement = SizeCalculator.measure(url: url, fileManager: fileManager)
            items.append(
                TrashItem(
                    id: url.path,
                    name: url.lastPathComponent,
                    url: url,
                    bytes: measurement.bytes,
                    fileCount: measurement.fileCount,
                    modifiedAt: resourceValues?.contentModificationDate,
                    isDirectory: resourceValues?.isDirectory == true,
                    isIncomplete: measurement.isIncomplete,
                    originalPath: putBack[url.lastPathComponent]?.originalPath
                )
            )
        }

        return items.sorted {
            switch ($0.modifiedAt, $1.modifiedAt) {
            case let (lhs?, rhs?):
                if lhs != rhs { return lhs > rhs }
            case (nil, _?):
                return false
            case (_?, nil):
                return true
            case (nil, nil):
                break
            }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// Copies a recovered item to a user-selected folder. The item stays in
    /// the Trash, so a failed or unwanted restore still has a fallback.
    public static func restoreCopy(
        of item: TrashItem,
        to destinationDirectory: URL,
        fileManager: FileManager = .default
    ) throws -> RecoveryRestoreResult {
        let source = item.url.standardizedFileURL
        guard fileManager.fileExists(atPath: source.path) else {
            throw RecoveryError.sourceMissing
        }

        let directory = destinationDirectory.standardizedFileURL
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue
        else {
            throw RecoveryError.destinationNotDirectory
        }

        let destination = uniqueDestination(for: item, in: directory, fileManager: fileManager)
        do {
            try fileManager.copyItem(at: source, to: destination)
        } catch {
            throw RecoveryError.copyFailed(error.localizedDescription)
        }

        let measurement = SizeCalculator.measure(url: destination, fileManager: fileManager)
        return RecoveryRestoreResult(
            source: source,
            destination: destination,
            bytes: measurement.bytes
        )
    }

    /// Moves a Trash item back to the original location recorded in the
    /// Finder's put-back metadata. It never overwrites an existing item.
    public static func putBack(
        item: TrashItem,
        fileManager: FileManager = .default
    ) throws -> RecoveryRestoreResult {
        let source = item.url.standardizedFileURL
        guard fileManager.fileExists(atPath: source.path) else {
            throw RecoveryError.sourceMissing
        }
        guard let originalPath = item.originalPath, !originalPath.isEmpty else {
            throw RecoveryError.originalLocationUnknown
        }
        let destination = URL(fileURLWithPath: originalPath).standardizedFileURL
        guard fileManager.fileExists(atPath: destination.deletingLastPathComponent().path) else {
            throw RecoveryError.originalLocationUnknown
        }
        guard !fileManager.fileExists(atPath: destination.path) else {
            throw RecoveryError.destinationExists(destination.path)
        }
        do {
            try fileManager.moveItem(at: source, to: destination)
        } catch {
            throw RecoveryError.moveFailed(error.localizedDescription)
        }
        return RecoveryRestoreResult(
            source: source,
            destination: destination,
            bytes: item.bytes
        )
    }

    public static func permanentlyDelete(
        items: [TrashItem],
        home: URL,
        fileManager: FileManager = .default
    ) throws -> Int {
        let trashURL = home.appendingPathComponent(".Trash", isDirectory: true).standardizedFileURL
        let trashPath = trashURL.path
        var deleted = 0
        for item in items {
            let url = item.url.standardizedFileURL
            guard url.deletingLastPathComponent().path == trashPath,
                  url.lastPathComponent != ".DS_Store" else {
                throw RecoveryError.deleteFailed(item.name)
            }
            guard fileManager.fileExists(atPath: url.path) else { continue }
            do {
                try fileManager.removeItem(at: url)
                deleted += 1
            } catch {
                throw RecoveryError.deleteFailed(error.localizedDescription)
            }
        }
        return deleted
    }

    public static func emptyTrash(
        home: URL,
        fileManager: FileManager = .default
    ) throws -> Int {
        let trashURL = home.appendingPathComponent(".Trash", isDirectory: true)
        guard let children = try? fileManager.contentsOfDirectory(
            at: trashURL,
            includingPropertiesForKeys: nil,
            options: []
        ) else {
            return 0
        }
        var deleted = 0
        for child in children {
            do {
                try fileManager.removeItem(at: child)
                deleted += 1
            } catch {
                throw RecoveryError.deleteFailed(error.localizedDescription)
            }
        }
        return deleted
    }

    public static func localSnapshots(volume: String = "/") async -> [LocalSnapshot] {
        guard let output = try? CommandRunner.run(
            executable: "/usr/bin/tmutil",
            arguments: ["listlocalsnapshots", volume]
        ) else {
            return []
        }
        return parseLocalSnapshots(output.output)
    }

    public static func parseLocalSnapshots(_ output: String) -> [LocalSnapshot] {
        let lines = output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var snapshots: [LocalSnapshot] = []
        for line in lines {
            if line.hasPrefix("Snapshots for volume") { continue }
            if line.hasPrefix("No local snapshots") { continue }

            let isSystemUpdate = line.hasPrefix("com.apple.os.update")
            let date = snapshotDate(from: line)
            snapshots.append(
                LocalSnapshot(
                    id: line,
                    name: line,
                    date: date,
                    isSystemUpdate: isSystemUpdate
                )
            )
        }
        return snapshots
    }

    public static func timeMachineConfigured() async -> Bool {
        guard let output = try? CommandRunner.run(
            executable: "/usr/bin/tmutil",
            arguments: ["destinationinfo"]
        ) else {
            return false
        }
        return parseTimeMachineConfigured(output.output)
    }

    public static func parseTimeMachineConfigured(_ output: String) -> Bool {
        let lower = output.lowercased()
        if lower.contains("no destinations configured") { return false }
        return lower.contains("name") || lower.contains("kind") || lower.contains("uuid")
    }

    public static func photoRecPath() -> String? {
        photoRecCandidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    public static func loadEnvironment(home: URL) async -> RecoveryEnvironment {
        async let items = trashItems(home: home)
        async let snapshots = localSnapshots()
        async let configured = timeMachineConfigured()
        let (trash, localSnapshots, timeMachineConfigured) = await (items, snapshots, configured)
        return RecoveryEnvironment(
            trashItems: trash,
            snapshots: localSnapshots,
            timeMachineConfigured: timeMachineConfigured,
            photoRecPath: photoRecPath()
        )
    }

    private static func uniqueDestination(
        for item: TrashItem,
        in directory: URL,
        fileManager: FileManager
    ) -> URL {
        let original = directory.appendingPathComponent(item.name)
        if !fileManager.fileExists(atPath: original.path) {
            return original
        }

        let nsName = item.name as NSString
        let fileExtension = nsName.pathExtension
        let baseName = nsName.deletingPathExtension
        for index in 1...10_000 {
            let suffix = AppEnvironment.text(
                index == 1 ? " 恢复" : " 恢复 \(index)",
                index == 1 ? " restored" : " restored \(index)"
            )
            let name = fileExtension.isEmpty
                ? baseName + suffix
                : baseName + suffix + "." + fileExtension
            let candidate = directory.appendingPathComponent(name)
            if !fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }
        }
        return directory.appendingPathComponent(item.name)
    }

    private static func snapshotDate(from name: String) -> Date? {
        let prefix = "com.apple.TimeMachine."
        let suffix = ".local"
        guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return nil }
        let start = name.index(name.startIndex, offsetBy: prefix.count)
        let end = name.index(name.endIndex, offsetBy: -suffix.count)
        let stamp = String(name[start..<end])
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.date(from: stamp)
    }
}
