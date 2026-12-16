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
            .volumeAvailableCapacityKey
        ]
        guard let values = try? target.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity else {
            return nil
        }

        // Use the ordinary available capacity so the figure stays close to Finder / diskutil.
        // `volumeAvailableCapacityForImportantUsage` also counts purgeable space and can make a
        // nearly full disk look much emptier than it is.
        let free = values.volumeAvailableCapacity.map { Int64($0) } ?? 0
        return DiskUsage(totalBytes: Int64(total), freeBytes: free)
    }
}
