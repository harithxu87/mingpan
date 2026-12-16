import Foundation
@testable import MingPanCore

enum TestSupport {
    static let fm = FileManager.default

    static func makeTemporaryHome() throws -> URL {
        let base = fm.temporaryDirectory
            .appendingPathComponent("mingpan-tests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    @discardableResult
    static func createDirectory(_ relativePath: String, in home: URL) throws -> URL {
        let url = home.appendingPathComponent(relativePath, isDirectory: true)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    static func writeFile(_ relativePath: String, bytes: Int, in home: URL) throws -> URL {
        let url = home.appendingPathComponent(relativePath)
        try writeFile(at: url, bytes: bytes)
        return url
    }

    static func writeFile(at url: URL, bytes: Int) throws {
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x5A, count: bytes).write(to: url, options: .atomic)
    }

    static func remove(_ url: URL) {
        try? fm.removeItem(at: url)
    }

    static func makeRule(
        id: String,
        title: String? = nil,
        path: String,
        category: CleanupCategory = .caches,
        risk: RiskLevel = .safe,
        expandsChildren: Bool = false,
        isCleanable: Bool? = nil
    ) -> CatalogRule {
        CatalogRule(
            id: id,
            category: category,
            title: title ?? id,
            pathTemplate: path,
            symbolName: "shippingbox",
            risk: risk,
            isCleanable: isCleanable ?? (risk != .reference),
            expandsChildren: expandsChildren,
            purpose: "测试路径的作用",
            why: "测试为什么可删",
            impact: "测试清理影响",
            advice: risk == .reference ? "测试建议" : nil
        )
    }

    static func makeItem(
        id: String? = nil,
        ruleID: String,
        name: String = "test",
        url: URL,
        bytes: Int64 = 1,
        risk: RiskLevel = .safe,
        isIncomplete: Bool = false,
        permissionDenied: Bool = false
    ) -> CleanupItem {
        CleanupItem(
            id: id ?? "\(ruleID)::\(url.path)",
            ruleID: ruleID,
            name: name,
            url: url,
            displayPath: url.lastPathComponent,
            bytes: bytes,
            fileCount: 1,
            risk: risk,
            isIncomplete: isIncomplete,
            permissionDenied: permissionDenied
        )
    }
}
