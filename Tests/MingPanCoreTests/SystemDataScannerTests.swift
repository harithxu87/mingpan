import Foundation
import Testing
@testable import MingPanCore

@Suite("系统数据与卸载残留")
struct SystemDataScannerTests {
    @Test("按已安装应用匹配并聚合卸载残留")
    func findsGroupedLeftovers() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }

        let youkuFiles = [
            "Library/Containers/com.youku.mac/data.bin",
            "Library/Group Containers/4S68FLC2TS.com.youku.mac/shared.bin",
            "Library/Application Scripts/com.youku.mac/script.js",
            "Library/Preferences/com.youku.mac.plist",
            "Library/Caches/com.youku.mac/cache.bin",
            "Library/Application Support/com.youku.mac/support.bin"
        ]
        for relative in youkuFiles {
            try TestSupport.writeFile(relative, bytes: 4096, in: home)
        }
        try TestSupport.writeFile("Library/Containers/com.installed.app/data.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("Library/Containers/com.tenant.app.Helper/data.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("Library/Containers/com.apple.someSystemAgent/data.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("Library/Caches/com.deleted.app/cache.bin", bytes: 4096, in: home)

        let installed = [
            InstalledApplication(
                id: "installed",
                name: "Installed",
                version: nil,
                build: nil,
                bundleIdentifier: "com.installed.app",
                path: "/Applications/Installed.app",
                copyright: nil,
                category: nil
            ),
            InstalledApplication(
                id: "tenant",
                name: "Tenant",
                version: nil,
                build: nil,
                bundleIdentifier: "com.tenant.app",
                path: "/Applications/Tenant.app",
                copyright: nil,
                category: nil
            )
        ]

        let report = SystemDataScanner.scan(
            installedApps: installed,
            home: home,
            includeSystemPaths: false
        )

        let youku = try #require(report.leftovers.first { $0.bundleIdentifier == "com.youku.mac" })
        #expect(youku.paths.count == youkuFiles.count)
        #expect(youku.totalBytes == Int64(youkuFiles.count * 4096))
        #expect(report.leftovers.contains { $0.bundleIdentifier == "com.installed.app" } == false)
        #expect(report.leftovers.contains { $0.bundleIdentifier == "com.tenant.app.helper" } == false)
        #expect(report.leftovers.contains { $0.bundleIdentifier.hasPrefix("com.apple.") } == false)

        let deleted = try #require(report.leftovers.first { $0.bundleIdentifier == "com.deleted.app" })
        #expect(deleted.totalBytes == 4096)
        #expect(deleted.strongestKind == .cache)
        #expect(deleted.recommendation == .safe)
        #expect(youku.recommendation == .confirm)
        #expect(report.safeLeftovers.contains { $0.bundleIdentifier == "com.deleted.app" })
        #expect(report.confirmLeftovers.contains { $0.bundleIdentifier == "com.youku.mac" })
        #expect(report.safeLeftoverBytes == 4096)
        #expect(report.confirmLeftoverBytes == Int64(youkuFiles.count * 4096))
        #expect(report.installedAppCount == 2)
        #expect(report.entries.contains { $0.kind == .appCaches })
    }

    @Test("系统大项会出现在分析报告中")
    func includesSystemDataEntries() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile("Library/Caches/sample/file.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("Library/Containers/com.unknown.app/file.bin", bytes: 4096, in: home)

        let report = SystemDataScanner.scan(
            installedApps: [],
            home: home,
            includeSystemPaths: false
        )

        let caches = try #require(report.entries.first { $0.kind == .appCaches })
        #expect(caches.bytes >= 4096)
        let containers = try #require(report.entries.first { $0.kind == .containers })
        #expect(containers.bytes >= 4096)
        let unknown = try #require(report.leftovers.first { $0.bundleIdentifier == "com.unknown.app" })
        #expect(unknown.strongestKind == .container)
    }
}
