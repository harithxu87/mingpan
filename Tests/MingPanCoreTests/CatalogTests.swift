import Foundation
import Testing
@testable import MingPanCore

@Suite("路径词典")
struct CatalogTests {
    @Test("每条规则都有完整说明")
    func catalogHasNoMissingExplanations() {
        for rule in Catalog.all {
            #expect(!rule.id.isEmpty, "规则缺少 id")
            #expect(!rule.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!rule.pathTemplate.isEmpty)
            #expect(!rule.purpose.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!rule.why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            #expect(!rule.impact.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if rule.isCleanable {
                #expect(rule.risk != .reference, "\(rule.id) 可清理却标记为只读")
            } else {
                #expect(rule.risk == .reference, "\(rule.id) 只读但风险标记不一致")
                #expect(rule.advice != nil, "\(rule.id) 只读规则缺少替代做法")
            }

            if rule.expandsChildren {
                #expect(rule.isCleanable, "\(rule.id) 展开子项但不可清理")
                #expect(rule.pathTemplate.hasPrefix("~/"), "\(rule.id) 不应展开系统目录")
            }
        }
    }

    @Test("ID 和路径唯一")
    func identifiersAndPathsAreUnique() {
        let ids = Catalog.all.map(\.id)
        let paths = Catalog.all.map(\.pathTemplate)
        #expect(ids.count == Set(ids).count, "规则 id 重复")
        #expect(paths.count == Set(paths).count, "规则路径重复")
        #expect(Catalog.all.count >= 20)
    }

    @Test("可清理目标都在用户主目录内")
    func everyCleanableTargetIsInsideTheUserHome() {
        let home = URL(fileURLWithPath: "/Users/mingpan-test", isDirectory: true)
        for rule in Catalog.all where rule.isCleanable {
            #expect(rule.pathTemplate.hasPrefix("~/"), "\(rule.id) 不在用户主目录")
            let root = PathResolver.resolve(rule.pathTemplate, home: home)
            #expect(PathResolver.isDescendant(root, of: home), "\(rule.id) 越出用户主目录")
            #expect(!PathResolver.isSamePath(root, home), "\(rule.id) 指向整个主目录")
        }
    }

    @Test("系统路径只读")
    func systemPathsAreReferenceOnly() {
        let systemRules = Catalog.all.filter { $0.category == .system }
        #expect(!systemRules.isEmpty)
        for rule in systemRules {
            #expect(rule.pathTemplate.hasPrefix("/"), "系统分类应使用绝对路径")
            #expect(!rule.isCleanable, "\(rule.id) 是系统路径，不能清理")
        }
    }

    @Test("覆盖核心路径")
    func catalogCoversCorePathKnowledge() {
        let ids = Set(Catalog.all.map(\.id))
        let required: Set<String> = [
            "user-caches",
            "user-logs",
            "pip-cache",
            "homebrew-cache",
            "jetbrains-cache",
            "playwright-cache",
            "npm-cache",
            "gradle-cache",
            "xcode-derived-data",
            "xcode-archives",
            "xcode-device-support",
            "simulator-caches",
            "simulator-devices",
            "docker-disk-image",
            "mail-data",
            "messages-data",
            "mobile-backup",
            "downloads",
            "trash",
            "library-caches",
            "system-library-caches"
        ]
        #expect(required.isSubset(of: ids))
    }

    @Test("专属缓存都在可展开的缓存根目录下")
    func dedicatedCacheRulesLiveUnderTheExpandableCacheRoot() throws {
        let home = URL(fileURLWithPath: "/Users/mingpan-test", isDirectory: true)
        let parent = try #require(Catalog.all.first(where: { $0.id == "user-caches" }))
        #expect(parent.expandsChildren)

        let parentRoot = PathResolver.resolve(parent.pathTemplate, home: home)
        let dedicated = Catalog.all.filter { rule in
            rule.id != parent.id && PathResolver.resolve(rule.pathTemplate, home: home)
                .path
                .hasPrefix(parentRoot.path + "/")
        }

        #expect(!dedicated.isEmpty)
        for rule in dedicated {
            let child = PathResolver.resolve(rule.pathTemplate, home: home)
            #expect(PathResolver.isDirectChild(child, of: parentRoot), "\(rule.id) 应是缓存的直接子项")
            #expect(rule.isCleanable, "\(rule.id) 应可清理")
        }
    }

    @Test("需确认项不会被一键选中")
    func cautiousItemsAreNotInTheGlobalSafeSelection() {
        let cautious = Catalog.all.filter { $0.isCleanable && $0.risk == .caution }
        #expect(
            Set(cautious.map(\.id)) == Set(["playwright-cache", "gradle-cache", "xcode-archives"])
        )
    }
}
