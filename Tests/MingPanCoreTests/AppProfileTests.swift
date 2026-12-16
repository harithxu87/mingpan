import Foundation
import Testing
@testable import MingPanCore

@Suite("应用资料")
struct AppProfileTests {
    @Test("资料条目完整，且中英文都有")
    func catalogEntriesAreComplete() {
        #expect(AppProfileCatalog.all.count >= 30)
        let ids = AppProfileCatalog.all.map(\.id)
        #expect(ids.count == Set(ids).count, "应用资料 id 重复")

        for profile in AppProfileCatalog.all {
            for text in [profile.english, profile.chinese] {
                #expect(!text.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!text.developer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                #expect(!text.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if let note = text.folderNote {
                    #expect(!note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if let website = text.website {
                    #expect(website.scheme == "https", "\(profile.id) 的官网必须使用 https")
                }
            }
            #expect((profile.english.folderNote != nil) == (profile.chinese.folderNote != nil))
            #expect(!profile.symbolName.isEmpty)
            #expect(
                !profile.aliases.isEmpty
                    || !profile.bundleIdentifiers.isEmpty
                    || !profile.bundlePrefixes.isEmpty
                    || !profile.ruleIDs.isEmpty,
                "\(profile.id) 没有任何匹配方式"
            )
        }
    }

    @Test("应用资料的规则映射都指向现有规则")
    func ruleMappingsExistInCatalog() {
        let ruleIDs = Set(Catalog.all.map(\.id))
        for profile in AppProfileCatalog.all {
            for ruleID in profile.ruleIDs {
                #expect(ruleIDs.contains(ruleID), "\(profile.id) 引用了不存在的规则 \(ruleID)")
            }
        }
    }

    @Test("LarkShell 识别为飞书缓存并带安装版本")
    func larkShellResolvesToLark() {
        let lark = app(
            name: "Lark",
            version: "7.23.18",
            bundleID: "com.bytedance.macos.feishu",
            path: "/Applications/Lark.app"
        )
        let profile = AppProfileResolver.resolve(
            cacheName: "LarkShell",
            cachePath: "~/Library/Caches/LarkShell",
            language: .english,
            installedApps: [lark]
        )

        #expect(profile.id.hasPrefix("lark-feishu::"))
        #expect(profile.name == "Lark / Feishu")
        #expect(profile.developer == "ByteDance")
        #expect(profile.isVerified)
        #expect(profile.summary.localizedCaseInsensitiveContains("cache folder"))
        #expect(profile.summary.localizedCaseInsensitiveContains("not a standalone app"))
        #expect(profile.folderNote.localizedCaseInsensitiveContains("help center"))
        #expect(profile.installedApps.map(\.version).compactMap { $0 } == ["7.23.18"])
        #expect(profile.installedApps.first?.bundleIdentifier == "com.bytedance.macos.feishu")
    }

    @Test("LarkShell 的中文资料也说明缓存身份")
    func larkShellChineseWording() {
        let profile = AppProfileResolver.resolve(
            cacheName: "LarkShell",
            cachePath: "~/Library/Caches/LarkShell",
            language: .chinese,
            installedApps: []
        )
        #expect(profile.name == "飞书 / Lark")
        #expect(profile.developer == "字节跳动")
        #expect(profile.summary.contains("LarkShell"))
        #expect(profile.summary.contains("缓存目录"))
        #expect(profile.installedApps.isEmpty)
    }

    @Test("常见缓存名称能匹配到正确资料")
    func commonCacheNamesResolve() {
        let cases: [(String, String)] = [
            ("LarkShell", "lark-feishu"),
            ("Qianwen", "qianwen"),
            ("cn.trae.app.ShipIt", "trae-cn"),
            ("com.todesktop.230313mzl4w4u92.ShipIt", "cursor"),
            ("com.tencent.workbuddy.mac.BundleMigration", "workbuddy"),
            ("com.google.SoftwareUpdate", "google-software-update"),
            ("Google", "google-chrome"),
            ("ms-playwright", "playwright"),
            ("puccinialin", "puccinialin"),
            ("electron", "electron"),
            ("Codex", "codex"),
            (".qoder", "qoder"),
            ("Qoder", "qoder"),
            ("com.openai.codex", "codex"),
            ("com.aliyun.lingma.ide", "qoder"),
            ("com.bytedance.lark.helper", "lark-feishu"),
            ("com.electron.lark.helper", "lark-feishu"),
            ("com.qianwen.macinstaller", "qianwen"),
            ("com.quark.desktop", "quark"),
            ("com.tencent.meeting", "tencent-meeting"),
            ("com.netease.163music", "netease-music"),
            ("com.yinxiang.Mac", "yinxiang")
        ]

        for (cacheName, expectedID) in cases {
            let profile = AppProfileResolver.resolve(
                cacheName: cacheName,
                cachePath: "~/Library/Caches/\(cacheName)",
                language: .english,
                installedApps: []
            )
            #expect(profile.id.hasPrefix(expectedID + "::"), "\(cacheName) 匹配到了 \(profile.id)")
            #expect(profile.isVerified, "\(cacheName) 应使用已收录资料")
        }
    }

    @Test("辅助目录名会解释 ShipIt 和 BundleMigration")
    func helperSuffixesAreExplained() {
        let cursor = app(
            name: "Cursor",
            version: "3.21.16",
            bundleID: "com.todesktop.230313mzl4w4u92",
            path: "/Applications/Cursor.app"
        )
        let workbuddy = app(
            name: "WorkBuddy",
            version: "5.13.1",
            bundleID: "com.tencent.workbuddy.mac",
            path: "/Applications/WorkBuddy.app"
        )

        let cursorProfile = AppProfileResolver.resolve(
            cacheName: "com.todesktop.230313mzl4w4u92.ShipIt",
            cachePath: "~/Library/Caches/com.todesktop.230313mzl4w4u92.ShipIt",
            language: .english,
            installedApps: [cursor]
        )
        #expect(cursorProfile.folderNote.contains("ShipIt"))
        #expect(cursorProfile.installedApps.map(\.version).compactMap { $0 } == ["3.21.16"])

        let workbuddyProfile = AppProfileResolver.resolve(
            cacheName: "com.tencent.workbuddy.mac.BundleMigration",
            cachePath: "~/Library/Caches/com.tencent.workbuddy.mac.BundleMigration",
            language: .english,
            installedApps: [workbuddy]
        )
        #expect(workbuddyProfile.folderNote.contains("BundleMigration"))
        #expect(workbuddyProfile.installedApps.map(\.version).compactMap { $0 } == ["5.13.1"])
    }

    @Test("规则卡片能映射到对应应用资料")
    func rulesMapToProfiles() {
        #expect(AppProfileResolver.definition(forRuleID: "google-cache")?.id == "google-chrome")
        #expect(AppProfileResolver.definition(forRuleID: "xcode-derived-data")?.id == "xcode")
        #expect(AppProfileResolver.definition(forRuleID: "mail-data")?.id == "apple-mail")
        #expect(AppProfileResolver.definition(forRuleID: "user-caches") == nil)
    }

    @Test("JetBrains 前缀能列出本机安装的多个 IDE")
    func jetBrainsListsInstalledIDEs() {
        let apps = [
            app(name: "IntelliJ IDEA", version: "2024.3.1.1", bundleID: "com.jetbrains.intellij"),
            app(name: "PyCharm", version: "2024.1.4", bundleID: "com.jetbrains.pycharm"),
            app(name: "Safari", version: "18.0", bundleID: "com.apple.Safari")
        ]
        let jetBrains = AppProfileCatalog.all.first { $0.id == "jetbrains" }!
        let installed = AppProfileResolver.installedApplications(for: jetBrains, in: apps)
        #expect(installed.map(\.name) == ["IntelliJ IDEA", "PyCharm"])
    }

    @Test("未收录但已安装的应用只显示元数据")
    func installedAppFallbackIsHonest() {
        let tool = app(
            name: "ExampleTool",
            version: "2.3.4",
            bundleID: "com.example.tool",
            copyright: "Copyright © Example Corp",
            path: "/Applications/ExampleTool.app"
        )
        let profile = AppProfileResolver.resolve(
            cacheName: "com.example.tool",
            cachePath: "~/Library/Caches/com.example.tool",
            language: .english,
            installedApps: [tool]
        )
        #expect(!profile.isVerified)
        #expect(profile.name == "ExampleTool")
        #expect(profile.developer == "Copyright © Example Corp")
        #expect(profile.installedApps.map(\.version).compactMap { $0 } == ["2.3.4"])
        #expect(profile.summary.localizedCaseInsensitiveContains("does not have a reviewed profile"))
    }

    @Test("未知目录不会编造开发者或版本")
    func unknownCacheIsExplicit() {
        let profile = AppProfileResolver.resolve(
            cacheName: "MysteryCache",
            cachePath: "~/Library/Caches/MysteryCache",
            language: .chinese,
            installedApps: []
        )
        #expect(!profile.isVerified)
        #expect(profile.name == "MysteryCache")
        #expect(profile.developer == "未验证")
        #expect(profile.installedApps.isEmpty)
        #expect(profile.summary.contains("无法"))
        #expect(profile.folderNote.contains("删除前"))
        #expect(profile.website == nil)
    }
}

private func app(
    name: String,
    version: String?,
    bundleID: String,
    copyright: String? = nil,
    path: String? = nil
) -> InstalledApplication {
    let appPath = path ?? "/Applications/\(name).app"
    return InstalledApplication(
        id: appPath,
        name: name,
        version: version,
        build: version,
        bundleIdentifier: bundleID,
        path: appPath,
        copyright: copyright,
        category: nil
    )
}
