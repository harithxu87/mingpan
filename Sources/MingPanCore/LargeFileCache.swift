import Foundation

public struct LargeFileCacheEntry: Codable, Sendable, Equatable {
    public let report: LargeFileScanReport
    public let scannedAt: Date

    public init(report: LargeFileScanReport, scannedAt: Date) {
        self.report = report
        self.scannedAt = scannedAt
    }
}

public struct LargeFileRevalidation: Sendable, Equatable {
    public let report: LargeFileScanReport
    public let missingCount: Int
    public let sizeUpdatedCount: Int
    public let verifiedAt: Date

    public init(
        report: LargeFileScanReport,
        missingCount: Int,
        sizeUpdatedCount: Int,
        verifiedAt: Date
    ) {
        self.report = report
        self.missingCount = missingCount
        self.sizeUpdatedCount = sizeUpdatedCount
        self.verifiedAt = verifiedAt
    }
}

public enum LargeFileCache {
    public static func defaultURL(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home
            .appendingPathComponent("Library/Application Support/MingDisk", isDirectory: true)
            .appendingPathComponent("largest-files-last-scan.json")
    }

    public static func load(
        from url: URL,
        fileManager: FileManager = .default
    ) -> LargeFileCacheEntry? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(LargeFileCacheEntry.self, from: data)
    }

    public static func save(
        _ entry: LargeFileCacheEntry,
        to url: URL,
        fileManager: FileManager = .default
    ) throws {
        try fileManager.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(entry)
        try data.write(to: url, options: .atomic)
    }

    /// Re-checks the cached paths only. It never performs a full disk scan;
    /// missing, replaced, or non-regular files are removed. Sizes and
    /// modification dates of surviving files are refreshed.
    public static func revalidate(
        _ report: LargeFileScanReport,
        fileManager: FileManager = .default
    ) -> LargeFileRevalidation {
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .contentModificationDateKey
        ]
        var kept: [LargeFileItem] = []
        var missing = 0
        var sizeUpdated = 0
        for item in report.items {
            guard let values = try? item.url.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  values.isSymbolicLink != true,
                  let size = values.fileSize,
                  size > 0 else {
                missing += 1
                continue
            }
            let newBytes = Int64(size)
            if newBytes != item.bytes {
                sizeUpdated += 1
            }
            kept.append(
                LargeFileItem(
                    id: item.id,
                    name: item.name,
                    url: item.url,
                    path: item.path,
                    displayPath: item.displayPath,
                    bytes: newBytes,
                    modifiedAt: values.contentModificationDate
                )
            )
        }
        kept.sort {
            if $0.bytes != $1.bytes { return $0.bytes > $1.bytes }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        let updated = LargeFileScanReport(
            items: kept,
            scannedFiles: report.scannedFiles,
            skippedDirectories: report.skippedDirectories,
            rootPath: report.rootPath,
            duration: report.duration,
            wasCancelled: report.wasCancelled
        )
        return LargeFileRevalidation(
            report: updated,
            missingCount: missing,
            sizeUpdatedCount: sizeUpdated,
            verifiedAt: Date()
        )
    }
}
