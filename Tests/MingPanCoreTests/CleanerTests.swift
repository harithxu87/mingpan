import Foundation
import Testing
@testable import MingPanCore

@Suite("清理引擎")
struct CleanerTests {
    private let fm = FileManager.default

    private func scanItems(
        home: URL,
        rule: CatalogRule
    ) async throws -> [CleanupItem] {
        let report = await ScanEngine(maxConcurrentRules: 1).scan(rules: [rule], home: home)
        return try #require(report.results.first).items
    }

    @Test("废纸篓模式使用注入的处理器")
    func trashModeUsesTheSuppliedTrashHandler() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let cache = try TestSupport.createDirectory("Library/Caches/Google", in: home)
        _ = try TestSupport.writeFile("Library/Caches/Google/cache.bin", bytes: 8_192, in: home)
        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let items = try await scanItems(home: home, rule: rule)
        let item = try #require(items.first(where: { $0.name == "Google" }))

        let fakeTrash = try TestSupport.createDirectory("fake-trash", in: home)
        let cleaner = Cleaner(fileManager: fm) { url in
            try fm.moveItem(
                at: url,
                to: fakeTrash.appendingPathComponent(url.lastPathComponent)
            )
        }
        let report = cleaner.clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .trash
        )

        #expect(report.succeededCount == 1)
        #expect(report.failedCount == 0)
        #expect(report.skippedCount == 0)
        #expect(report.cleanedBytes == item.bytes)
        #expect(!fm.fileExists(atPath: cache.path))
        #expect(fm.fileExists(atPath: fakeTrash.appendingPathComponent("Google").path))
    }

    @Test("永久删除不跟随目录内的符号链接")
    func permanentDeleteRemovesTheDirectoryAndDoesNotFollowInnerSymlinks() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let cache = try TestSupport.createDirectory("Library/Caches/Google", in: home)
        _ = try TestSupport.writeFile("Library/Caches/Google/cache.bin", bytes: 8_192, in: home)
        let outside = try TestSupport.writeFile("outside.bin", bytes: 1_024, in: home)
        try fm.createSymbolicLink(
            at: cache.appendingPathComponent("outside-link"),
            withDestinationURL: outside
        )

        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let items = try await scanItems(home: home, rule: rule)
        let item = try #require(items.first(where: { $0.name == "Google" }))

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.succeededCount == 1)
        #expect(!fm.fileExists(atPath: cache.path))
        #expect(fm.fileExists(atPath: outside.path), "删除目录时不应跟随符号链接去删除外部文件")
    }

    @Test("永久删除不调用废纸篓处理器")
    func permanentDeleteDoesNotUseTheTrashHandler() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        _ = try TestSupport.writeFile("Library/Caches/Google/cache.bin", bytes: 8_192, in: home)
        let root = try TestSupport.createDirectory("Library/Caches/Google", in: home)
        let rule = TestSupport.makeRule(id: "google", path: "~/Library/Caches/Google")
        let items = try await scanItems(home: home, rule: rule)
        let item = try #require(items.first)

        let cleaner = Cleaner(fileManager: fm) { _ in
            Issue.record("永久删除不应调用废纸篓处理器")
        }
        let report = cleaner.clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.succeededCount == 1)
        #expect(!fm.fileExists(atPath: root.path))
    }

    @Test("已消失的项目记为跳过")
    func missingItemsAreSkipped() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        _ = try TestSupport.writeFile("Library/Caches/Google/cache.bin", bytes: 8_192, in: home)
        let root = try TestSupport.createDirectory("Library/Caches/Google", in: home)
        let rule = TestSupport.makeRule(id: "google", path: "~/Library/Caches/Google")
        let items = try await scanItems(home: home, rule: rule)
        let item = try #require(items.first)

        try fm.removeItem(at: root)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.succeededCount == 0)
        #expect(report.skippedCount == 1)
        #expect(report.failedCount == 0)
    }

    @Test("只读项永不删除")
    func referenceItemsAreNeverDeleted() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let file = try TestSupport.writeFile("Downloads/tax.pdf", bytes: 100, in: home)
        let rule = TestSupport.makeRule(
            id: "downloads",
            path: "~/Downloads",
            risk: .reference
        )
        let items = try await scanItems(home: home, rule: rule)
        let item = try #require(items.first)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.failedCount == 1)
        #expect(fm.fileExists(atPath: file.path))
    }

    @Test("规则外的伪造条目被拒绝")
    func craftedItemOutsideTheRuleIsRejected() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let outside = try TestSupport.writeFile("outside.txt", bytes: 100, in: home)
        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let item = TestSupport.makeItem(ruleID: "caches", url: outside)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.failedCount == 1)
        #expect(fm.fileExists(atPath: outside.path))
    }

    @Test("展开规则内的嵌套条目被拒绝")
    func nestedItemInsideAnExpandedRuleIsRejected() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let nested = try TestSupport.writeFile(
            "Library/Caches/JetBrains/index/cache.bin",
            bytes: 100,
            in: home
        )
        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let item = TestSupport.makeItem(ruleID: "caches", url: nested)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.failedCount == 1)
        #expect(fm.fileExists(atPath: nested.path))
    }

    @Test("符号链接条目被拒绝")
    func symlinkItemsAreRejected() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let fm = FileManager.default

        let target = try TestSupport.createDirectory("real-cache", in: home)
        let media = try TestSupport.createDirectory("Library/Caches", in: home)
        let link = media.appendingPathComponent("linked", isDirectory: true)
        try fm.createSymbolicLink(at: link, withDestinationURL: target)

        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let item = TestSupport.makeItem(ruleID: "caches", url: link)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.failedCount == 1)
        #expect(fm.fileExists(atPath: link.path))
        #expect(fm.fileExists(atPath: target.path))
    }

    @Test("清理引擎拒绝主目录外的可清理规则")
    func cleanerRejectsACleanableRuleOutsideTheUserHome() throws {
        let home = try TestSupport.makeTemporaryHome()
        let outsideHome = try TestSupport.makeTemporaryHome()
        defer {
            TestSupport.remove(home)
            TestSupport.remove(outsideHome)
        }
        let fm = FileManager.default

        let outside = try TestSupport.writeFile("payload.bin", bytes: 100, in: outsideHome)
        let rule = TestSupport.makeRule(id: "outside", path: outside.path)
        let item = TestSupport.makeItem(ruleID: "outside", url: outside)

        let report = Cleaner().clean(
            items: [item],
            rules: [rule],
            home: home,
            disposition: .deletePermanently
        )

        #expect(report.failedCount == 1)
        #expect(fm.fileExists(atPath: outside.path))
    }
}
