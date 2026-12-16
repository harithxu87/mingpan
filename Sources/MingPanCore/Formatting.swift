import Foundation

public enum ByteText {
    public static func string(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 B" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

public struct DiskUsage: Sendable, Equatable {
    public let totalBytes: Int64
    public let freeBytes: Int64

    public init(totalBytes: Int64, freeBytes: Int64) {
        self.totalBytes = max(0, totalBytes)
        self.freeBytes = max(0, min(freeBytes, totalBytes))
    }

    public var usedBytes: Int64 {
        max(0, totalBytes - freeBytes)
    }

    public var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(usedBytes) / Double(totalBytes)))
    }
}

public enum DiskInfo {
    public static func usage(for url: URL? = nil) -> DiskUsage? {
        let target = url ?? FileManager.default.homeDirectoryForCurrentUser
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? target.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else {
            return nil
        }

        // Finder, System Settings Storage, and the Finder Info window use the
        // important-usage available capacity, which includes purgeable space.
        // The ordinary available value is only the immediately free space and
        // makes "used" look much larger than the system reports.
        let important = values.volumeAvailableCapacityForImportantUsage
        let ordinary = values.volumeAvailableCapacity.map { Int64($0) }
        let free = important ?? ordinary ?? 0
        return DiskUsage(totalBytes: Int64(total), freeBytes: free)
    }
}
