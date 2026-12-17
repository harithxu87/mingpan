import Foundation
import Testing
@testable import MingPanCore

@Suite("专业工具解析")
struct ProToolsServicesTests {
    @Test("相关路径精确匹配优先于模糊名称匹配")
    func relatedPathsOrdering() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("Library/Application Support/com.example.app"),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("Library/Application Support/Example"),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("Library/Caches/com.example.app"),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("Library/Group Containers/group.com.example.app"),
            withIntermediateDirectories: true
        )
        let paths = ProToolsInventory.relatedPaths(
            bundleID: "com.example.app",
            name: "Example",
            home: home
        )
        #expect(paths.first?.kind == .applicationSupport)
        #expect(paths.contains { $0.path.hasSuffix("com.example.app") })
        #expect(paths.contains { $0.path.hasSuffix("group.com.example.app") })
        let exactIndex = paths.firstIndex {
            $0.kind == .applicationSupport && $0.path.hasSuffix("/com.example.app")
        }
        let fuzzyIndex = paths.firstIndex {
            $0.kind == .applicationSupport && $0.path.hasSuffix("/Example")
        }
        #expect(exactIndex != nil)
        #expect(fuzzyIndex != nil)
        #expect((exactIndex ?? 0) < (fuzzyIndex ?? 0))
    }

    @Test("lsof 已删除打开文件解析保留带空格路径")
    func lsofParser() {
        let output = """
        COMMAND PID USER FD TYPE DEVICE SIZE/OFF NLINK NODE NAME
        node 1234 alice 17u REG 1,5 123456 0 987654 /Users/alice/My Project/cache.bin
        python3 4321 alice 5w REG 1,5 2048 0 12345 /tmp/deleted.log
        """
        let files = ProToolsInventory.parseLsofDeleted(output)
        #expect(files.count == 2)
        #expect(files[0].processName == "node")
        #expect(files[0].pid == 1234)
        #expect(files[0].path == "/Users/alice/My Project/cache.bin")
        #expect(files[0].bytes == 123456)
        #expect(files[1].path == "/tmp/deleted.log")
        #expect(files[1].id == files[1].id)
    }

    @Test("启动项 plist 解析 ProgramArguments 和保留策略")
    func startupPlistParser() throws {
        let plist: [String: Any] = [
            "Label": "com.example.helper",
            "ProgramArguments": ["/usr/bin/helper", "--run"],
            "RunAtLoad": true,
            "KeepAlive": true
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        let item = try #require(
            ProToolsInventory.parseLaunchPlist(
                data,
                scope: .userAgent,
                path: "/tmp/com.example.helper.plist"
            )
        )
        #expect(item.label == "com.example.helper")
        #expect(item.executable == "/usr/bin/helper")
        #expect(item.runAtLoad)
        #expect(item.keepAlive)
        #expect(item.scope == .userAgent)
    }

    @Test("iOS 备份 Info.plist 映射设备和日期")
    func iosBackupParser() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let plist: [String: Any] = [
            "Device Name": "Alice's iPhone",
            "Product Name": "iPhone 15",
            "Product Version": "18.1",
            "Last Backup Date": date,
            "IsEncrypted": true
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        let backup = try #require(
            ProToolsInventory.parseIOSBackupInfo(
                data,
                directoryName: "00008130-0000000000000000",
                bytes: 42
            )
        )
        #expect(backup.deviceName == "Alice's iPhone")
        #expect(backup.productVersion == "18.1")
        #expect(backup.lastBackup == date)
        #expect(backup.isEncrypted)
        #expect(backup.bytes == 42)
    }

    @Test("文件夹地图按大小排序并跳过符号链接")
    func folderChildrenSorting() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let a = try TestSupport.writeFile("a.bin", bytes: 1024, in: home)
        let b = try TestSupport.writeFile("b.bin", bytes: 16384, in: home)
        try FileManager.default.createSymbolicLink(at: home.appendingPathComponent("link"), withDestinationURL: b)
        let entries = ProToolsInventory.folderChildren(of: home)
        #expect(entries.map(\.name) == ["b.bin", "a.bin"])
        #expect(entries.first?.path == b.path)
        #expect(!entries.contains { $0.name == "link" })
        _ = a
    }

    @Test("应用清单排除系统应用并只保留用户目录和 Applications")
    func installedAppsFiltering() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let app = home.appendingPathComponent("Applications/Example.app", isDirectory: true)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: home.appendingPathComponent("Library/Application Support/com.example.app"),
            withIntermediateDirectories: true
        )
        let installed = InstalledApplication(
            id: "com.example.app",
            name: "Example",
            version: "1.0",
            build: "1",
            bundleIdentifier: "com.example.app",
            path: app.path,
            copyright: nil,
            category: nil
        )
        let system = InstalledApplication(
            id: "com.apple.finder",
            name: "Finder",
            version: "1.0",
            build: "1",
            bundleIdentifier: "com.apple.finder",
            path: "/System/Library/CoreServices/Finder.app",
            copyright: nil,
            category: nil
        )
        let apps = ProToolsInventory.installedApps(home: home, apps: [installed, system])
        #expect(apps.count == 1)
        #expect(apps.first?.bundleIdentifier == "com.example.app")
        #expect(apps.first?.related.contains { $0.path.hasSuffix("com.example.app") } == true)
    }

    @Test("启动项和 iOS 备份收集器读取用户目录")
    func collectors() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let agents = home.appendingPathComponent("Library/LaunchAgents", isDirectory: true)
        try FileManager.default.createDirectory(at: agents, withIntermediateDirectories: true)
        let plist: [String: Any] = [
            "Label": "com.example.agent",
            "Program": "/usr/bin/true",
            "RunAtLoad": true
        ]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: agents.appendingPathComponent("com.example.agent.plist"))
        let startup = ProToolsInventory.startupItems(home: home)
        #expect(startup.contains { $0.label == "com.example.agent" })

        let backup = home.appendingPathComponent(
            "Library/Application Support/MobileSync/Backup/00008130-0000000000000000",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: backup, withIntermediateDirectories: true)
        let info: [String: Any] = [
            "Device Name": "Test iPhone",
            "Product Name": "iPhone",
            "Product Version": "18.1",
            "Last Backup Date": Date(timeIntervalSince1970: 1_700_000_000)
        ]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
            .write(to: backup.appendingPathComponent("Info.plist"))
        let backups = ProToolsInventory.iosBackups(home: home)
        #expect(backups.count == 1)
        #expect(backups.first?.deviceName == "Test iPhone")
    }

}
