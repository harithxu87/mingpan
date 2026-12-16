import Foundation
import Testing
@testable import MingPanCore

@Suite("全盘大文件缓存")
struct LargeFileCacheTests {
    @Test("保存并读取上次扫描，核对缺失和大小变化")
    func cacheRoundTripAndRevalidation() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let big = try TestSupport.writeFile("big.bin", bytes: 4096, in: home)
        let small = try TestSupport.writeFile("small.bin", bytes: 1024, in: home)
        let gone = try TestSupport.writeFile("gone.bin", bytes: 2048, in: home)

        let report = LargeFileScanReport(
            items: [
                LargeFileItem(
                    id: big.path, name: big.lastPathComponent, url: big,
                    path: big.path, displayPath: "~/big.bin", bytes: 4096, modifiedAt: nil
                ),
                LargeFileItem(
                    id: small.path, name: small.lastPathComponent, url: small,
                    path: small.path, displayPath: "~/small.bin", bytes: 1024, modifiedAt: nil
                ),
                LargeFileItem(
                    id: gone.path, name: gone.lastPathComponent, url: gone,
                    path: gone.path, displayPath: "~/gone.bin", bytes: 2048, modifiedAt: nil
                )
            ],
            scannedFiles: 100,
            skippedDirectories: 2,
            rootPath: "/System/Volumes/Data",
            duration: 3,
            wasCancelled: false
        )
        let entry = LargeFileCacheEntry(report: report, scannedAt: Date(timeIntervalSince1970: 1_000))
        let cacheURL = LargeFileCache.defaultURL(home: home)
        try LargeFileCache.save(entry, to: cacheURL)
        let loaded = try #require(LargeFileCache.load(from: cacheURL))
        #expect(loaded.report.items.count == 3)
        #expect(loaded.scannedAt == entry.scannedAt)

        try Data(repeating: 0x11, count: 8192).write(to: big)
        try FileManager.default.removeItem(at: gone)
        let result = LargeFileCache.revalidate(loaded.report)
        #expect(result.missingCount == 1)
        #expect(result.report.items.count == 2)
        #expect(result.report.items.first?.path == big.path)
        #expect(result.report.items.first?.bytes == 8192)
        #expect(result.sizeUpdatedCount == 1)
        #expect(result.report.scannedFiles == 100)
    }
}
