import Foundation

public struct LargeFileItem: Identifiable, Sendable, Equatable, Codable {
    public let id: String
    public let name: String
    public let url: URL
    public let path: String
    public let displayPath: String
    public let bytes: Int64
    public let modifiedAt: Date?

    public init(
        id: String,
        name: String,
        url: URL,
        path: String,
        displayPath: String,
        bytes: Int64,
        modifiedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.url = url
        self.path = path
        self.displayPath = displayPath
        self.bytes = bytes
        self.modifiedAt = modifiedAt
    }
}

public struct LargeFileScanProgress: Sendable, Equatable {
    public let scannedFiles: Int
    public let currentPath: String

    public init(scannedFiles: Int, currentPath: String) {
        self.scannedFiles = scannedFiles
        self.currentPath = currentPath
    }
}

public struct LargeFileScanReport: Sendable, Equatable, Codable {
    public let items: [LargeFileItem]
    public let scannedFiles: Int
    public let skippedDirectories: Int
    public let rootPath: String
    public let duration: TimeInterval
    public let wasCancelled: Bool

    public init(
        items: [LargeFileItem],
        scannedFiles: Int,
        skippedDirectories: Int,
        rootPath: String,
        duration: TimeInterval,
        wasCancelled: Bool
    ) {
        self.items = items
        self.scannedFiles = scannedFiles
        self.skippedDirectories = skippedDirectories
        self.rootPath = rootPath
        self.duration = duration
        self.wasCancelled = wasCancelled
    }
}

/// Read-only largest-file scanner. It reads file metadata only and never
/// deletes anything. The UI must present a separate confirmation before
/// moving any scan result to the Trash.
public struct LargeFileScanner: Sendable {
    public static let bootDataVolumePath = "/System/Volumes/Data"

    /// Virtual memory, mounted other volumes, and system metadata are not
    /// useful cleanup candidates and can make a "largest files" list noisy.
    public static let defaultExcludedPaths: [String] = [
        "/System/Volumes/Data/private/var/vm",
        "/System/Volumes/Data/Volumes",
        "/System/Volumes/Data/.Spotlight-V100",
        "/System/Volumes/Data/.fseventsd",
        "/System/Volumes/Data/.DocumentRevisions-V100"
    ]

    public init() {}

    public func scan(
        root: URL,
        home: URL,
        limit: Int = 200,
        excludedPaths: [String] = LargeFileScanner.defaultExcludedPaths,
        progress: @escaping @Sendable (LargeFileScanProgress) -> Void = { _ in },
        isCancelled: @escaping @Sendable () -> Bool = { false }
    ) async -> LargeFileScanReport {
        let startedAt = Date()
        let fileManager = FileManager.default
        let normalizedRoot = root.standardizedFileURL
        let normalizedHome = home.standardizedFileURL
        let effectiveLimit = max(1, limit)
        let excluded = excludedPaths.map { Self.normalizedPath($0) }

        var topItems: [LargeFileItem] = []
        var scannedFiles = 0
        var skippedDirectories = 0
        var cancelled = false

        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .contentModificationDateKey
        ]

        let errorHandler: (URL, Error) -> Bool = { _, _ in
            skippedDirectories += 1
            return true
        }

        if let enumerator = fileManager.enumerator(
            at: normalizedRoot,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: errorHandler
        ) {
            while let url = enumerator.nextObject() as? URL {
                if Task.isCancelled || isCancelled() {
                    cancelled = true
                    break
                }

                let path = Self.normalizedPath(url.standardizedFileURL.path)
                if excluded.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
                    enumerator.skipDescendants()
                    continue
                }

                guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
                    skippedDirectories += 1
                    continue
                }
                if values.isSymbolicLink == true || values.isDirectory == true {
                    continue
                }
                guard values.isRegularFile == true, let size = values.fileSize, size > 0 else {
                    continue
                }

                scannedFiles += 1
                let item = LargeFileItem(
                    id: url.path,
                    name: url.lastPathComponent,
                    url: url,
                    path: url.path,
                    displayPath: Self.displayPath(for: url, home: normalizedHome),
                    bytes: Int64(size),
                    modifiedAt: values.contentModificationDate
                )
                Self.insert(item, into: &topItems, limit: effectiveLimit)

                if scannedFiles.isMultiple(of: 512) {
                    progress(
                        LargeFileScanProgress(
                            scannedFiles: scannedFiles,
                            currentPath: item.displayPath
                        )
                    )
                }
            }
        } else {
            skippedDirectories += 1
        }

        topItems.sort {
            if $0.bytes == $1.bytes { return $0.path < $1.path }
            return $0.bytes > $1.bytes
        }

        return LargeFileScanReport(
            items: topItems,
            scannedFiles: scannedFiles,
            skippedDirectories: skippedDirectories,
            rootPath: normalizedRoot.path,
            duration: Date().timeIntervalSince(startedAt),
            wasCancelled: cancelled
        )
    }

    private static func insert(_ item: LargeFileItem, into items: inout [LargeFileItem], limit: Int) {
        if items.count >= limit, let last = items.last, item.bytes <= last.bytes {
            return
        }

        var low = 0
        var high = items.count
        while low < high {
            let mid = (low + high) / 2
            if items[mid].bytes >= item.bytes {
                low = mid + 1
            } else {
                high = mid
            }
        }
        items.insert(item, at: low)
        if items.count > limit {
            items.removeLast()
        }
    }

    private static func normalizedPath(_ path: String) -> String {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        if standardized == "/" { return standardized }
        return standardized.hasSuffix("/") ? String(standardized.dropLast()) : standardized
    }

    private static func displayPath(for url: URL, home: URL) -> String {
        var path = url.standardizedFileURL.path
        if path == bootDataVolumePath {
            path = "/"
        } else if path.hasPrefix(bootDataVolumePath + "/") {
            path = String(path.dropFirst(bootDataVolumePath.count))
        }

        let homePath = home.path
        if path == homePath { return "~" }
        if path.hasPrefix(homePath + "/") {
            return "~" + String(path.dropFirst(homePath.count))
        }
        return path
    }
}
