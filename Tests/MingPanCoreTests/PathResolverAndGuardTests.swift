import Foundation
import Testing
@testable import MingPanCore

@Suite("路径解析与清理守卫")
struct PathResolverAndGuardTests {
    @Test("展开与显示主目录路径")
    func resolveAndDisplayHomePaths() {
        let home = URL(fileURLWithPath: "/Users/alice", isDirectory: true)
        let caches = PathResolver.resolve("~/Library/Caches", home: home)
        #expect(caches.path == "/Users/alice/Library/Caches")
        #expect(PathResolver.displayPath(for: caches, home: home) == "~/Library/Caches")

        let resolvedHome = PathResolver.resolve("~", home: home)
        #expect(resolvedHome.path == home.path)

        let system = PathResolver.resolve("/Library/Caches", home: home)
        #expect(system.path == "/Library/Caches")
        #expect(PathResolver.displayPath(for: system, home: home) == "/Library/Caches")
    }

    @Test("路径边界不使用简单前缀")
    func pathBoundariesDoNotUseNaivePrefixes() {
        let parent = URL(fileURLWithPath: "/Users/alice/Library/Caches", isDirectory: true)
        let lookalike = URL(fileURLWithPath: "/Users/alice/Library/Caches2", isDirectory: true)
        #expect(!PathResolver.isDescendant(lookalike, of: parent))
        #expect(!PathResolver.isDirectChild(lookalike, of: parent))
    }

    @Test("直接规则只允许其根路径")
    func directRuleAllowsOnlyItsExactRoot() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let root = try TestSupport.createDirectory("Library/Caches/Google", in: home)
        _ = try TestSupport.writeFile("Library/Caches/Google/cache.bin", bytes: 8, in: home)
        let outside = try TestSupport.writeFile("outside.txt", bytes: 8, in: home)
        let rules = [TestSupport.makeRule(id: "google", path: "~/Library/Caches/Google")]

        let valid = TestSupport.makeItem(ruleID: "google", url: root)
        #expect(PathGuard.validationFailure(for: valid, rules: rules, home: home) == nil)

        let invalid = TestSupport.makeItem(ruleID: "google", url: outside)
        #expect(PathGuard.validationFailure(for: invalid, rules: rules, home: home) != nil)
    }

    @Test("展开规则只允许直接子项")
    func expandedRuleAllowsDirectChildrenButNotTheRootOrNestedPaths() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let root = try TestSupport.createDirectory("Library/Caches", in: home)
        let child = try TestSupport.createDirectory("Library/Caches/JetBrains", in: home)
        let nested = try TestSupport.createDirectory("Library/Caches/JetBrains/index", in: home)
        let rules = [
            TestSupport.makeRule(id: "caches", path: "~/Library/Caches", expandsChildren: true)
        ]

        let rootItem = TestSupport.makeItem(ruleID: "caches", url: root)
        #expect(PathGuard.validationFailure(for: rootItem, rules: rules, home: home) != nil)

        let childItem = TestSupport.makeItem(ruleID: "caches", url: child)
        #expect(PathGuard.validationFailure(for: childItem, rules: rules, home: home) == nil)

        let nestedItem = TestSupport.makeItem(ruleID: "caches", url: nested)
        #expect(PathGuard.validationFailure(for: nestedItem, rules: rules, home: home) != nil)
    }

    @Test("只读规则永不清理")
    func referenceRulesAreNeverCleanable() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let file = try TestSupport.writeFile("Downloads/tax.pdf", bytes: 16, in: home)
        let rules = [
            TestSupport.makeRule(id: "downloads", path: "~/Downloads", risk: .reference)
        ]
        let item = TestSupport.makeItem(ruleID: "downloads", url: file, risk: .reference)

        #expect(PathGuard.validationFailure(for: item, rules: rules, home: home) != nil)
    }

    @Test("系统绝对路径即使标记可清理也会被拒绝")
    func evenACleanableSystemSizedRuleIsRejected() throws {
        let home = try TestSupport.makeTemporaryHome()
        let outsideHome = try TestSupport.makeTemporaryHome()
        defer {
            TestSupport.remove(home)
            TestSupport.remove(outsideHome)
        }

        let file = try TestSupport.writeFile("payload.bin", bytes: 32, in: outsideHome)
        let rule = TestSupport.makeRule(id: "outside", path: file.path)
        let item = TestSupport.makeItem(ruleID: "outside", url: file)

        #expect(PathGuard.validationFailure(for: item, rules: [rule], home: home) != nil)
    }

    @Test("拒绝符号链接目标")
    func symlinkTargetsAreRejected() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let target = try TestSupport.createDirectory("real-cache", in: home)
        let link = home.appendingPathComponent("Library/Caches/Google", isDirectory: true)
        try FileManager.default.createDirectory(
            at: link.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        let rule = TestSupport.makeRule(id: "google", path: "~/Library/Caches/Google")
        let item = TestSupport.makeItem(ruleID: "google", url: link)
        #expect(PathGuard.validationFailure(for: item, rules: [rule], home: home) != nil)
    }

    @Test("不能清理整个主目录")
    func theHomeDirectoryItselfCanNeverBeCleaned() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let rule = TestSupport.makeRule(id: "home", path: "~")
        let item = TestSupport.makeItem(ruleID: "home", url: home)
        #expect(PathGuard.validationFailure(for: item, rules: [rule], home: home) != nil)
    }
}
