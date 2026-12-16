import Foundation
import Testing
@testable import MingPanCore

@Suite("恢复与磁盘")
struct RecoveryAndDiskTests {
    @Test("废纸篓条目跳过 .DS_Store 和符号链接")
    func trashItemsAreReported() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let trash = try TestSupport.createDirectory(".Trash", in: home)
        try TestSupport.writeFile(".Trash/report.pdf", bytes: 400, in: home)
        try TestSupport.writeFile(".Trash/notes/first.txt", bytes: 60, in: home)
        try TestSupport.writeFile(".Trash/.DS_Store", bytes: 20, in: home)
        let target = try TestSupport.writeFile(".Trash/target.bin", bytes: 200, in: home)
        try FileManager.default.createSymbolicLink(
            at: trash.appendingPathComponent("link.bin"),
            withDestinationURL: target
        )

        let items = await RecoveryEngine.trashItems(home: home)

        #expect(Set(items.map(\.name)) == Set(["report.pdf", "notes", "target.bin"]))
        let directory = try #require(items.first { $0.name == "notes" })
        #expect(directory.isDirectory)
        #expect(directory.bytes >= 60)
        #expect(items.allSatisfy { $0.name != ".DS_Store" && $0.name != "link.bin" })
    }

    @Test("恢复时复制文件并保留废纸篓原文件")
    func restoreCopiesWithoutDeletingTrashItem() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile(".Trash/report.pdf", bytes: 400, in: home)
        let item = try #require(await RecoveryEngine.trashItems(home: home).first)
        let destination = try TestSupport.createDirectory("Restored", in: home)

        let first = try RecoveryEngine.restoreCopy(of: item, to: destination)
        #expect(FileManager.default.fileExists(atPath: first.destination.path))
        #expect(FileManager.default.fileExists(atPath: item.url.path))
        #expect(first.bytes >= 400)

        let second = try RecoveryEngine.restoreCopy(of: item, to: destination)
        #expect(second.destination != first.destination)
        #expect(FileManager.default.fileExists(atPath: second.destination.path))
    }

    @Test("恢复目标无效时拒绝复制")
    func restoreRequiresDirectory() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile(".Trash/report.pdf", bytes: 100, in: home)
        let item = try #require(await RecoveryEngine.trashItems(home: home).first)
        let file = try TestSupport.writeFile("not-a-directory", bytes: 10, in: home)

        #expect(throws: RecoveryError.self) {
            try RecoveryEngine.restoreCopy(of: item, to: file)
        }
    }

    @Test("从 .DS_Store 读取原始位置并可放回")
    func putBackUsesFinderMetadata() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.createDirectory(".Trash", in: home)
        try TestSupport.writeFile(".Trash/report 2.pdf", bytes: 100, in: home)
        let fixture = try #require(
            Bundle.module.url(
                forResource: "putback",
                withExtension: "DS_Store",
                subdirectory: "Fixtures"
            )
        )
        try Data(contentsOf: fixture).write(to: home.appendingPathComponent(".Trash/.DS_Store"))

        let item = try #require(
            await RecoveryEngine.trashItems(home: home).first { $0.name == "report 2.pdf" }
        )
        #expect(item.originalPath == "/Users/4n6h4x0r/Documents/report.pdf")

        let originalDirectory = home.appendingPathComponent("Documents", isDirectory: true)
        try TestSupport.createDirectory("Documents", in: home)
        let original = originalDirectory.appendingPathComponent("report.pdf")
        let remapped = TrashItem(
            id: item.id,
            name: item.name,
            url: item.url,
            bytes: item.bytes,
            fileCount: item.fileCount,
            modifiedAt: item.modifiedAt,
            isDirectory: item.isDirectory,
            isIncomplete: item.isIncomplete,
            originalPath: original.path
        )
        let result = try RecoveryEngine.putBack(item: remapped, fileManager: .default)
        #expect(FileManager.default.fileExists(atPath: original.path))
        #expect(!FileManager.default.fileExists(atPath: item.url.path))
        #expect(result.destination.path == original.path)
    }

    @Test("放回不覆盖同名文件，缺少原位置时拒绝")
    func putBackGuards() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.createDirectory(".Trash", in: home)
        try TestSupport.writeFile(".Trash/report.pdf", bytes: 100, in: home)
        try TestSupport.writeFile("Documents/report.pdf", bytes: 50, in: home)
        let item = try #require(await RecoveryEngine.trashItems(home: home).first)
        let conflicting = TrashItem(
            id: item.id,
            name: item.name,
            url: item.url,
            bytes: item.bytes,
            fileCount: item.fileCount,
            modifiedAt: item.modifiedAt,
            isDirectory: item.isDirectory,
            isIncomplete: item.isIncomplete,
            originalPath: home.appendingPathComponent("Documents/report.pdf").path
        )
        #expect(throws: RecoveryError.self) {
            try RecoveryEngine.putBack(item: conflicting, fileManager: .default)
        }
        #expect(throws: RecoveryError.self) {
            try RecoveryEngine.putBack(item: item, fileManager: .default)
        }
    }

    @Test("指定删除和清空废纸篓")
    func permanentDeleteAndEmpty() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.createDirectory(".Trash", in: home)
        try TestSupport.writeFile(".Trash/one.bin", bytes: 100, in: home)
        try TestSupport.writeFile(".Trash/two.bin", bytes: 100, in: home)
        let items = await RecoveryEngine.trashItems(home: home)
        let one = try #require(items.first { $0.name == "one.bin" })
        let deleted = try RecoveryEngine.permanentlyDelete(items: [one], home: home)
        #expect(deleted == 1)
        #expect(!FileManager.default.fileExists(atPath: one.url.path))
        #expect(FileManager.default.fileExists(atPath: home.appendingPathComponent(".Trash/two.bin").path))

        let emptied = try RecoveryEngine.emptyTrash(home: home)
        #expect(emptied >= 1)
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent(".Trash/two.bin").path))
    }

    @Test("快照和时间机器输出解析")
    func snapshotAndTimeMachineParsing() {
        let snapshots = RecoveryEngine.parseLocalSnapshots(
            """
            Snapshots for volume group containing disk /:
            com.apple.os.update-ABC
            com.apple.TimeMachine.2026-12-16-120000.local
            """
        )
        #expect(snapshots.count == 2)
        #expect(snapshots[0].isSystemUpdate)
        #expect(snapshots[1].isSystemUpdate == false)
        #expect(snapshots[1].date != nil)

        #expect(RecoveryEngine.parseTimeMachineConfigured("tmutil: No destinations configured.") == false)
        #expect(RecoveryEngine.parseTimeMachineConfigured("Name : Backup\nKind : Local") == true)
    }

    @Test("磁盘卷和物理磁盘信息可读取")
    func diskInventoryCanBeRead() async throws {
        let inventory = try await DiskService.loadInventory()
        #expect(!inventory.volumes.isEmpty)
        #expect(!inventory.physicalDisks.isEmpty)
        #expect(inventory.volumes.contains { $0.mountPoint == "/" })
        #expect(inventory.volumes.allSatisfy { !$0.deviceIdentifier.isEmpty })
        let physical = try #require(inventory.physicalDisks.first)
        #expect(!physical.name.isEmpty)
        #expect(physical.totalBytes > 0)
    }

    @Test("磁盘检查命令只运行 verifyVolume")
    func verifyJobUsesReadOnlyDiskutilCommand() {
        let job = DiskService.verifyJob(for: "disk3s2")
        #expect(job.executable == "/usr/sbin/diskutil")
        #expect(job.arguments == ["verifyVolume", "disk3s2"])
    }
}
