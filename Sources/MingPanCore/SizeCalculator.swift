import Foundation
import Darwin

public struct SizeMeasurement: Sendable, Equatable {
    public let bytes: Int64
    public let fileCount: Int
    public let errorCount: Int
    public let permissionDenied: Bool
    public let isSymbolicLink: Bool

    public init(
        bytes: Int64,
        fileCount: Int,
        errorCount: Int,
        permissionDenied: Bool,
        isSymbolicLink: Bool
    ) {
        self.bytes = bytes
        self.fileCount = fileCount
        self.errorCount = errorCount
        self.permissionDenied = permissionDenied
        self.isSymbolicLink = isSymbolicLink
    }

    public var isIncomplete: Bool { errorCount > 0 }
}

public enum SizeCalculator {
    private static let resourceKeys: [URLResourceKey] = [
        .isRegularFileKey,
        .isDirectoryKey,
        .isSymbolicLinkKey,
        .totalFileAllocatedSizeKey,
        .fileAllocatedSizeKey,
        .fileSizeKey
    ]

    /// Measures a path without following symbolic links. Directories are measured recursively,
    /// regular files are counted once, and symlinks contribute zero bytes.
    public static func measure(url: URL, fileManager: FileManager = .default) -> SizeMeasurement {
        let keys = Set(resourceKeys)
        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: keys)
        } catch {
            return SizeMeasurement(
                bytes: 0,
                fileCount: 0,
                errorCount: 1,
                permissionDenied: isPermissionError(error),
                isSymbolicLink: false
            )
        }

        if values.isSymbolicLink == true {
            return SizeMeasurement(
                bytes: 0,
                fileCount: 0,
                errorCount: 0,
                permissionDenied: false,
                isSymbolicLink: true
            )
        }

        if values.isDirectory == true {
            return measureDirectory(url, fileManager: fileManager)
        }

        let files = values.isRegularFile == true ? 1 : 0
        return SizeMeasurement(
            bytes: allocatedBytes(from: values),
            fileCount: files,
            errorCount: 0,
            permissionDenied: false,
            isSymbolicLink: false
        )
    }

    private static func measureDirectory(_ url: URL, fileManager: FileManager) -> SizeMeasurement {
        var bytes: Int64 = 0
        var fileCount = 0
        var errorCount = 0
        var permissionDenied = false

        let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: resourceKeys,
            options: [],
            errorHandler: { _, error in
                errorCount += 1
                if isPermissionError(error) {
                    permissionDenied = true
                }
                return true
            }
        )

        guard let enumerator else {
            return SizeMeasurement(
                bytes: 0,
                fileCount: 0,
                errorCount: 1,
                permissionDenied: !fileManager.isReadableFile(atPath: url.path),
                isSymbolicLink: false
            )
        }

        while let entry = enumerator.nextObject() {
            guard let fileURL = entry as? URL else { continue }
            autoreleasepool {
                do {
                    let values = try fileURL.resourceValues(forKeys: Set(resourceKeys))
                    if values.isSymbolicLink == true {
                        return
                    }
                    guard values.isRegularFile == true else { return }
                    bytes += allocatedBytes(from: values)
                    fileCount += 1
                } catch {
                    errorCount += 1
                    if isPermissionError(error) {
                        permissionDenied = true
                    }
                }
            }
        }

        return SizeMeasurement(
            bytes: bytes,
            fileCount: fileCount,
            errorCount: errorCount,
            permissionDenied: permissionDenied,
            isSymbolicLink: false
        )
    }

    private static func allocatedBytes(from values: URLResourceValues) -> Int64 {
        if let total = values.totalFileAllocatedSize, total > 0 {
            return Int64(total)
        }
        if let allocated = values.fileAllocatedSize, allocated > 0 {
            return Int64(allocated)
        }
        if let size = values.fileSize, size > 0 {
            return Int64(size)
        }
        return 0
    }

    public static func isSymbolicLink(url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? false
    }

    public static func isPermissionError(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSPOSIXErrorDomain {
            return error.code == Int(EACCES) || error.code == Int(EPERM)
        }
        if error.domain == NSCocoaErrorDomain {
            // 257: NSFileReadNoPermissionError, 513: NSFileWriteNoPermissionError
            if error.code == 257 || error.code == 513 {
                return true
            }
        }
        let message = error.localizedDescription.lowercased()
        return message.contains("permission") || message.contains("not permitted") || message.contains("权限")
    }
}
