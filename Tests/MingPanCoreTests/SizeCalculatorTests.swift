import Foundation
import Testing
@testable import MingPanCore

@Suite("大小计算")
struct SizeCalculatorTests {
    @Test("目录测量跳过符号链接并统计空文件")
    func directoryMeasurementSkipsSymlinksAndCountsEmptyFiles() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let root = try TestSupport.createDirectory("data", in: home)
        _ = try TestSupport.writeFile("data/file.bin", bytes: 8_192, in: home)
        _ = try TestSupport.writeFile("data/empty.bin", bytes: 0, in: home)
        _ = try TestSupport.createDirectory("data/subdir", in: home)
        let outside = try TestSupport.writeFile("outside.bin", bytes: 4_096, in: home)
        try FileManager.default.createSymbolicLink(
            at: root.appendingPathComponent("outside-link"),
            withDestinationURL: outside
        )

        let withLink = SizeCalculator.measure(url: root)
        #expect(!withLink.isIncomplete)
        #expect(!withLink.isSymbolicLink)
        #expect(withLink.fileCount == 2, "普通文件和空文件都应计数，符号链接不计")

        try FileManager.default.removeItem(at: root.appendingPathComponent("outside-link"))
        let withoutLink = SizeCalculator.measure(url: root)
        #expect(withLink.bytes == withoutLink.bytes, "符号链接指向的 4 KB 不应被计入")
    }

    @Test("文件与符号链接测量")
    func fileAndSymlinkMeasurements() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let file = try TestSupport.writeFile("file.bin", bytes: 2_000, in: home)
        let link = home.appendingPathComponent("file-link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)

        let fileMeasurement = SizeCalculator.measure(url: file)
        #expect(fileMeasurement.fileCount == 1)
        #expect(fileMeasurement.bytes >= 2_000)
        #expect(!fileMeasurement.isSymbolicLink)

        let linkMeasurement = SizeCalculator.measure(url: link)
        #expect(linkMeasurement.isSymbolicLink)
        #expect(linkMeasurement.bytes == 0)
        #expect(linkMeasurement.fileCount == 0)
    }

    @Test("权限错误识别")
    func permissionErrorClassification() {
        #expect(
            SizeCalculator.isPermissionError(
                NSError(domain: NSPOSIXErrorDomain, code: 13)
            )
        )
        #expect(
            SizeCalculator.isPermissionError(
                NSError(domain: NSCocoaErrorDomain, code: 257)
            )
        )
        #expect(
            !SizeCalculator.isPermissionError(
                NSError(domain: NSPOSIXErrorDomain, code: 2)
            )
        )
    }

    @Test("字节与磁盘格式化")
    func byteAndDiskFormatting() {
        #expect(ByteText.string(0) == "0 B")
        #expect(!ByteText.string(1_500_000).isEmpty)

        let usage = DiskUsage(totalBytes: 1_000, freeBytes: 250)
        #expect(usage.usedBytes == 750)
        #expect(abs(usage.usedFraction - 0.75) < 0.0001)

        let clamped = DiskUsage(totalBytes: 1_000, freeBytes: 5_000)
        #expect(clamped.freeBytes == 1_000)
        #expect(clamped.usedBytes == 0)
    }
}
