import Foundation
import Testing
@testable import MingPanCore

@Suite("卸载残留清理")
struct SystemDataCleanerTests {
    @Test("只把允许的用户资源库残留移动并隔离")
    func trashesValidatedLeftovers() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile("Library/Caches/com.deleted.app/cache.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("Library/Containers/com.deleted.container/data.bin", bytes: 8192, in: home)
        try TestSupport.writeFile("Library/Preferences/com.deleted.pref.plist", bytes: 4096, in: home)

        let report = SystemDataScanner.scan(
            installedApps: [],
            home: home,
            includeSystemPaths: false
        )
        let safe = report.safeLeftovers
        let trash = home.appendingPathComponent("TestTrash", isDirectory: true)
        try TestSupport.createDirectory("TestTrash", in: home)
        let cleaner = SystemDataCleaner(
            fileManager: .default,
            trashHandler: { url in
                try FileManager.default.moveItem(
                    at: url,
                    to: trash.appendingPathComponent(url.lastPathComponent)
                )
            }
        )
        let result = cleaner.trash(candidates: safe, home: home)

        #expect(result.succeededPaths.count == safe.reduce(0) { $0 + $1.paths.count })
        #expect(result.bytes == report.safeLeftoverBytes)
        #expect(result.failures.isEmpty)
        #expect(FileManager.default.fileExists(atPath: trash.appendingPathComponent("com.deleted.app").path))
        #expect(!FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Caches/com.deleted.app").path))

        let confirmResult = cleaner.trash(candidates: report.confirmLeftovers, home: home)
        #expect(confirmResult.failures.isEmpty)
        #expect(confirmResult.succeededPaths.count == 2)
        #expect(FileManager.default.fileExists(atPath: trash.appendingPathComponent("com.deleted.container").path))
        #expect(FileManager.default.fileExists(atPath: trash.appendingPathComponent("com.deleted.pref.plist").path))
    }

    @Test("权限失败打标，并能为受保护残留生成管理员移动命令")
    func permissionFailureAndAdminFallback() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        try TestSupport.writeFile("Library/Caches/com.deleted.app/cache.bin", bytes: 4096, in: home)
        let report = SystemDataScanner.scan(
            installedApps: [],
            home: home,
            includeSystemPaths: false
        )
        let cache = try #require(report.leftovers.first { $0.bundleIdentifier == "com.deleted.app" })
        let denied = SystemDataCleaner(
            fileManager: .default,
            trashHandler: { _ in throw CocoaError(.fileWriteNoPermission) }
        ).trash(candidates: [cache], home: home)
        #expect(denied.failures.count == 1)
        #expect(denied.failures.first?.isPermission == true)

        let command = try #require(
            SystemDataCleaner.adminTrashCommand(
                paths: [cache.paths[0].path, "/tmp/not-user-library"],
                home: home
            )
        )
        #expect(command.contains("/bin/mkdir -p"))
        #expect(command.contains("/bin/mv"))
        #expect(command.contains("com.deleted.app"))
        #expect(command.contains(".Trash"))
        #expect(!command.contains("/tmp/not-user-library"))

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", command]
        try process.run()
        process.waitUntilExit()
        #expect(process.terminationStatus == 0)
        #expect(
            FileManager.default.fileExists(
                atPath: home.appendingPathComponent(".Trash/com.deleted.app").path
            )
        )
        #expect(!FileManager.default.fileExists(atPath: cache.paths[0].path))
    }

    @Test("拒绝系统项、已安装应用和越界路径")
    func rejectsUnsafeCandidates() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let outside = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(outside) }
        try TestSupport.writeFile("Library/Caches/com.deleted.app/cache.bin", bytes: 4096, in: home)
        try TestSupport.writeFile("cache.bin", bytes: 4096, in: outside)

        let report = SystemDataScanner.scan(
            installedApps: [],
            home: home,
            includeSystemPaths: false
        )
        let candidate = try #require(report.leftovers.first { $0.bundleIdentifier == "com.deleted.app" })
        let outsidePath = AppLeftoverPath(
            id: outside.appendingPathComponent("cache.bin").path,
            kind: .cache,
            path: outside.appendingPathComponent("cache.bin").path,
            bytes: 4096,
            fileCount: 1,
            permissionDenied: false,
            isIncomplete: false
        )
        let outsideCandidate = AppLeftoverCandidate(
            id: "com.outside.app",
            bundleIdentifier: "com.outside.app",
            displayName: "Outside",
            paths: [outsidePath],
            totalBytes: 4096,
            strongestKind: .cache,
            recommendation: .safe
        )
        let installedCandidate = AppLeftoverCandidate(
            id: "com.installed.app",
            bundleIdentifier: "com.installed.app",
            displayName: "Installed",
            paths: candidate.paths,
            totalBytes: candidate.totalBytes,
            strongestKind: candidate.strongestKind,
            recommendation: candidate.recommendation
        )

        let cleaner = SystemDataCleaner(
            fileManager: .default,
            trashHandler: { _ in
                Issue.record("Unsafe candidate reached Trash")
            }
        )
        let installed = cleaner.trash(
            candidates: [installedCandidate],
            home: home,
            installedBundleIdentifiers: ["com.installed.app"]
        )
        #expect(installed.succeededPaths.isEmpty)
        #expect(installed.failures.count == 1)
        #expect(installed.failures.first?.message.lowercased().contains("installed") == true)

        let outsideResult = cleaner.trash(candidates: [outsideCandidate], home: home)
        #expect(outsideResult.succeededPaths.isEmpty)
        #expect(outsideResult.failures.count == 1)
        #expect(outsideResult.failures.first?.message.lowercased().contains("outside the allowed") == true)
    }
}
