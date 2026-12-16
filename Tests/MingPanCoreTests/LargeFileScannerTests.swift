import Foundation
import Testing
@testable import MingPanCore

@Suite("大文件扫描")
struct LargeFileScannerTests {
    @Test("按大小排序并限制数量")
    func scannerReturnsLargestFiles() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile("a/small.bin", bytes: 100, in: home)
        try TestSupport.writeFile("b/large.bin", bytes: 900, in: home)
        try TestSupport.writeFile("c/medium.bin", bytes: 500, in: home)
        try TestSupport.writeFile("top.bin", bytes: 300, in: home)

        let report = await LargeFileScanner().scan(
            root: home,
            home: home,
            limit: 3,
            excludedPaths: []
        )

        #expect(report.items.map(\.name) == ["large.bin", "medium.bin", "top.bin"])
        #expect(report.items.map(\.bytes) == [900, 500, 300])
        #expect(report.scannedFiles == 4)
        #expect(report.items.allSatisfy { $0.displayPath.hasPrefix("~/") })
    }

    @Test("跳过符号链接")
    func scannerSkipsSymbolicLinks() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let target = try TestSupport.writeFile("target.bin", bytes: 800, in: home)
        let link = home.appendingPathComponent("link.bin")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        let report = await LargeFileScanner().scan(
            root: home,
            home: home,
            limit: 10,
            excludedPaths: []
        )

        #expect(report.items.map(\.name) == ["target.bin"])
    }

    @Test("排除指定目录")
    func scannerHonorsExcludedDirectories() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let excluded = try TestSupport.createDirectory("excluded", in: home)
        try TestSupport.writeFile("excluded/huge.bin", bytes: 1000, in: home)
        try TestSupport.writeFile("keep.bin", bytes: 100, in: home)

        let report = await LargeFileScanner().scan(
            root: home,
            home: home,
            limit: 10,
            excludedPaths: [excluded.path]
        )

        #expect(report.items.map(\.name) == ["keep.bin"])
    }

    @Test("取消标志会停止扫描")
    func scannerHonorsCancellation() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile("file.bin", bytes: 100, in: home)

        let report = await LargeFileScanner().scan(
            root: home,
            home: home,
            limit: 10,
            excludedPaths: [],
            isCancelled: { true }
        )

        #expect(report.wasCancelled)
        #expect(report.items.isEmpty)
    }
}
