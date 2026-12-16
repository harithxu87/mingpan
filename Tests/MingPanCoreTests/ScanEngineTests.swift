import Foundation
import Testing
@testable import MingPanCore

private actor CallbackRecorder {
    private var ids: [String] = []

    func add(_ id: String) {
        ids.append(id)
    }

    func snapshot() -> [String] {
        ids
    }
}

private actor ProgressRecorder {
    private var values: [ScanProgress] = []

    func add(_ value: ScanProgress) {
        values.append(value)
    }

    func snapshot() -> [ScanProgress] {
        values
    }
}

private struct ScanFixture {
    let home: URL
    let rules: [CatalogRule]
    let cachesRoot: URL
    let logsRoot: URL
}

@Suite("扫描引擎")
struct ScanEngineTests {
    private func makeFixture() throws -> ScanFixture {
        let home = try TestSupport.makeTemporaryHome()
        let caches = try TestSupport.createDirectory("Library/Caches", in: home)
        let logs = try TestSupport.createDirectory("Library/Logs", in: home)

        _ = try TestSupport.writeFile("Library/Caches/pip/wheel.bin", bytes: 8_192, in: home)
        _ = try TestSupport.writeFile("Library/Caches/JetBrains/idea/index.bin", bytes: 16_384, in: home)
        _ = try TestSupport.writeFile("Library/Caches/Google/Chrome/cache.bin", bytes: 4_096, in: home)
        _ = try TestSupport.writeFile("Library/Caches/.DS_Store", bytes: 64, in: home)
        _ = try TestSupport.createDirectory("Library/Caches/empty-app", in: home)
        _ = try TestSupport.writeFile("Library/Logs/app.log", bytes: 2_048, in: home)
        _ = try TestSupport.writeFile("Library/Application Support/Big.bin", bytes: 4_096, in: home)

        let outside = try TestSupport.createDirectory("outside", in: home)
        _ = try TestSupport.writeFile("outside/payload.bin", bytes: 32_768, in: home)
        try FileManager.default.createSymbolicLink(
            at: caches.appendingPathComponent("linked-outside"),
            withDestinationURL: outside
        )

        let rules = [
            TestSupport.makeRule(
                id: "caches",
                title: "Caches",
                path: "~/Library/Caches",
                expandsChildren: true
            ),
            TestSupport.makeRule(id: "pip", title: "pip", path: "~/Library/Caches/pip"),
            TestSupport.makeRule(
                id: "logs",
                title: "Logs",
                path: "~/Library/Logs",
                expandsChildren: true
            ),
            TestSupport.makeRule(id: "missing", title: "Missing", path: "~/Library/NoSuchDirectory"),
            TestSupport.makeRule(
                id: "big-file",
                title: "Big file",
                path: "~/Library/Application Support/Big.bin",
                risk: .reference
            )
        ]

        return ScanFixture(home: home, rules: rules, cachesRoot: caches, logsRoot: logs)
    }

    @Test("拆分可展开目录并跳过专属项和特殊项")
    func scanSplitsExpandableDirectoryAndSkipsDedicatedAndSpecialEntries() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.home) }

        let engine = ScanEngine(maxConcurrentRules: 2)
        let report = await engine.scan(rules: fixture.rules, home: fixture.home)

        #expect(report.results.map { $0.rule.id } == fixture.rules.map(\.id))
        #expect(report.results.count == fixture.rules.count)

        let caches = try #require(report.results.first(where: { $0.rule.id == "caches" }))
        let names = caches.items.map(\.name)
        #expect(names.contains("JetBrains"))
        #expect(names.contains("Google"))
        #expect(!names.contains("pip"), "专属规则不应被父目录重复统计")
        #expect(!names.contains(".DS_Store"))
        #expect(!names.contains("empty-app"))
        #expect(!names.contains("linked-outside"), "符号链接不应进入清理列表")
        #expect(caches.items.map(\.name) == ["JetBrains", "Google"])
        #expect(caches.totalBytes == caches.items.reduce(0) { $0 + $1.bytes })
        #expect(caches.items.allSatisfy { $0.bytes > 0 })
        #expect(caches.items.allSatisfy { $0.risk == .safe && $0.isCleanable })

        let pip = try #require(report.results.first(where: { $0.rule.id == "pip" }))
        #expect(pip.items.count == 1)
        #expect(pip.items[0].bytes >= 8_192)

        let logs = try #require(report.results.first(where: { $0.rule.id == "logs" }))
        #expect(logs.items.map(\.name) == ["app.log"])
        #expect(logs.items[0].bytes >= 2_048)

        let missing = try #require(report.results.first(where: { $0.rule.id == "missing" }))
        #expect(missing.items.isEmpty)
        #expect(missing.issues.isEmpty)
        #expect(missing.isEmptyAndClean)

        let bigFile = try #require(report.results.first(where: { $0.rule.id == "big-file" }))
        #expect(bigFile.items.count == 1)
        #expect(bigFile.items[0].risk == .reference)
        #expect(!bigFile.items[0].isCleanable)
        #expect(bigFile.items[0].displayPath.hasPrefix("~/"))

        let allIDs = report.items.map(\.id)
        #expect(allIDs.count == Set(allIDs).count)
    }

    @Test("跳过符号链接根目录")
    func scanSkipsASymlinkedCatalogRoot() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.home) }

        let link = fixture.home.appendingPathComponent("link-root", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: fixture.cachesRoot)

        let rule = TestSupport.makeRule(
            id: "link-root",
            path: "~/link-root",
            expandsChildren: true
        )
        let report = await ScanEngine(maxConcurrentRules: 1).scan(rules: [rule], home: fixture.home)
        let result = try #require(report.results.first)

        #expect(result.items.isEmpty)
        #expect(result.issues.isEmpty)
    }

    @Test("保留空文件但跳过空目录")
    func scanKeepsEmptyFilesButSkipsEmptyDirectories() async throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        _ = try TestSupport.writeFile("Library/Caches/empty-file", bytes: 0, in: home)
        _ = try TestSupport.createDirectory("Library/Caches/empty-dir", in: home)

        let rule = TestSupport.makeRule(
            id: "caches",
            path: "~/Library/Caches",
            expandsChildren: true
        )
        let report = await ScanEngine(maxConcurrentRules: 1).scan(rules: [rule], home: home)
        let result = try #require(report.results.first)

        #expect(result.items.map(\.name) == ["empty-file"])
        #expect(result.items[0].bytes == 0)
        #expect(result.items[0].fileCount == 1)
    }

    @Test("完成回调覆盖每条规则")
    func ruleFinishedCallbackReceivesEveryRule() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.home) }

        let recorder = CallbackRecorder()
        let report = await ScanEngine(maxConcurrentRules: 3).scan(
            rules: fixture.rules,
            home: fixture.home,
            ruleFinished: { result in
                await recorder.add(result.rule.id)
            }
        )

        let received = await recorder.snapshot()
        #expect(received.count == fixture.rules.count)
        #expect(Set(received) == Set(fixture.rules.map(\.id)))
        #expect(report.results.map { $0.rule.id } == fixture.rules.map(\.id))
    }

    @Test("进度回调能够到达终点")
    func progressCallbackReachesTheEnd() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.home) }

        let recorder = ProgressRecorder()
        _ = await ScanEngine(maxConcurrentRules: 1).scan(
            rules: fixture.rules,
            home: fixture.home,
            progress: { progress in
                await recorder.add(progress)
            }
        )

        let values = await recorder.snapshot()
        #expect(values.first?.completedRules == 0)
        #expect(values.last?.completedRules == fixture.rules.count)
        #expect(values.last?.fraction == 1)
    }
}
