import Foundation

public enum CleanupCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case caches
    case developer
    case protectedData
    case system

    public var id: String { rawValue }

    public var title: String {
        title(for: AppEnvironment.language)
    }

    public func title(for language: AppLanguage) -> String {
        switch language {
        case .english:
            switch self {
            case .caches:
                return "Caches & Logs"
            case .developer:
                return "Developer Tools"
            case .protectedData:
                return "Backups & Files"
            case .system:
                return "System Paths"
            }
        case .chinese:
            switch self {
            case .caches:
                return "缓存与日志"
            case .developer:
                return "开发工具"
            case .protectedData:
                return "备份与用户文件"
            case .system:
                return "系统路径"
            }
        }
    }

    public var symbolName: String {
        switch self {
        case .caches:
            return "shippingbox"
        case .developer:
            return "hammer"
        case .protectedData:
            return "externaldrive"
        case .system:
            return "building.columns"
        }
    }
}

public enum RiskLevel: String, Codable, Sendable {
    case safe
    case caution
    case reference

    public var label: String {
        label(for: AppEnvironment.language)
    }

    public func label(for language: AppLanguage) -> String {
        switch language {
        case .english:
            switch self {
            case .safe:
                return "Safe to clean"
            case .caution:
                return "Needs review"
            case .reference:
                return "Reference only"
            }
        case .chinese:
            switch self {
            case .safe:
                return "可安全清理"
            case .caution:
                return "需确认"
            case .reference:
                return "仅供了解"
            }
        }
    }

    public var compactLabel: String {
        compactLabel(for: AppEnvironment.language)
    }

    public func compactLabel(for language: AppLanguage) -> String {
        switch language {
        case .english:
            switch self {
            case .safe:
                return "Safe"
            case .caution:
                return "Review"
            case .reference:
                return "Read-only"
            }
        case .chinese:
            switch self {
            case .safe:
                return "安全"
            case .caution:
                return "需确认"
            case .reference:
                return "只读"
            }
        }
    }

    public var symbolName: String {
        switch self {
        case .safe:
            return "checkmark.circle.fill"
        case .caution:
            return "exclamationmark.triangle.fill"
        case .reference:
            return "eye.fill"
        }
    }
}

public struct CatalogRule: Identifiable, Sendable {
    public let id: String
    public let category: CleanupCategory
    public let title: String
    public let pathTemplate: String
    public let symbolName: String
    public let risk: RiskLevel
    public let isCleanable: Bool
    public let expandsChildren: Bool
    public let purpose: String
    public let why: String
    public let impact: String
    public let advice: String?

    public init(
        id: String,
        category: CleanupCategory,
        title: String,
        pathTemplate: String,
        symbolName: String,
        risk: RiskLevel,
        isCleanable: Bool,
        expandsChildren: Bool = false,
        purpose: String,
        why: String,
        impact: String,
        advice: String? = nil
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.pathTemplate = pathTemplate
        self.symbolName = symbolName
        self.risk = risk
        self.isCleanable = isCleanable
        self.expandsChildren = expandsChildren
        self.purpose = purpose
        self.why = why
        self.impact = impact
        self.advice = advice
    }

    public var isReferenceOnly: Bool { !isCleanable }
}

public struct ScanIssue: Identifiable, Sendable, Equatable {
    public let id: String
    public let path: String
    public let message: String
    public let isPermission: Bool

    public init(path: String, message: String, isPermission: Bool) {
        self.id = UUID().uuidString
        self.path = path
        self.message = message
        self.isPermission = isPermission
    }
}

public struct CleanupItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let ruleID: String
    public let name: String
    public let url: URL
    public let displayPath: String
    public let bytes: Int64
    public let fileCount: Int
    public let risk: RiskLevel
    public let isIncomplete: Bool
    public let permissionDenied: Bool

    public init(
        id: String,
        ruleID: String,
        name: String,
        url: URL,
        displayPath: String,
        bytes: Int64,
        fileCount: Int,
        risk: RiskLevel,
        isIncomplete: Bool,
        permissionDenied: Bool
    ) {
        self.id = id
        self.ruleID = ruleID
        self.name = name
        self.url = url
        self.displayPath = displayPath
        self.bytes = bytes
        self.fileCount = fileCount
        self.risk = risk
        self.isIncomplete = isIncomplete
        self.permissionDenied = permissionDenied
    }

    public var isCleanable: Bool { risk != .reference }
}

public struct RuleScanResult: Identifiable, Sendable {
    public let rule: CatalogRule
    public let items: [CleanupItem]
    public let issues: [ScanIssue]

    public init(rule: CatalogRule, items: [CleanupItem], issues: [ScanIssue]) {
        self.rule = rule
        self.items = items
        self.issues = issues
    }

    public var id: String { rule.id }

    public var totalBytes: Int64 {
        items.reduce(0) { $0 + $1.bytes }
    }

    public var safeItems: [CleanupItem] {
        items.filter { $0.isCleanable && $0.risk == .safe }
    }

    public var cautionItems: [CleanupItem] {
        items.filter { $0.isCleanable && $0.risk == .caution }
    }

    public var hasIncompleteItems: Bool {
        items.contains { $0.isIncomplete }
    }

    public var hasPermissionIssue: Bool {
        issues.contains { $0.isPermission } || items.contains { $0.permissionDenied }
    }

    public var hasReadIssue: Bool {
        !issues.isEmpty || hasIncompleteItems
    }

    public var displayedRisk: RiskLevel {
        guard rule.isCleanable else { return .reference }
        if rule.risk == .caution || items.contains(where: { $0.risk == .caution }) {
            return .caution
        }
        return .safe
    }

    public var isEmptyAndClean: Bool {
        items.isEmpty && issues.isEmpty
    }
}

public struct ScanProgress: Sendable, Equatable {
    public let completedRules: Int
    public let totalRules: Int
    public let currentRuleTitle: String?

    public init(completedRules: Int, totalRules: Int, currentRuleTitle: String?) {
        self.completedRules = completedRules
        self.totalRules = totalRules
        self.currentRuleTitle = currentRuleTitle
    }

    public var fraction: Double {
        guard totalRules > 0 else { return 1 }
        return min(1, max(0, Double(completedRules) / Double(totalRules)))
    }
}

public struct ScanReport: Sendable {
    public let results: [RuleScanResult]
    public let totalRules: Int
    public let completedAt: Date

    public init(results: [RuleScanResult], totalRules: Int, completedAt: Date) {
        self.results = results
        self.totalRules = totalRules
        self.completedAt = completedAt
    }

    public var items: [CleanupItem] {
        results.flatMap { $0.items }
    }

    public var issues: [ScanIssue] {
        results.flatMap { $0.issues }
    }

    public var hasPermissionIssue: Bool {
        results.contains { $0.hasPermissionIssue }
    }
}

public enum CleanupDisposition: String, Codable, Sendable {
    case trash
    case deletePermanently
}

public struct CleanupFailure: Identifiable, Sendable, Equatable {
    public let id: String
    public let path: String
    public let message: String

    public init(id: String, path: String, message: String) {
        self.id = id
        self.path = path
        self.message = message
    }
}

public struct CleanupReport: Sendable {
    public let disposition: CleanupDisposition
    public let succeeded: [CleanupItem]
    public let failed: [CleanupFailure]
    public let skipped: [CleanupItem]

    public init(
        disposition: CleanupDisposition,
        succeeded: [CleanupItem],
        failed: [CleanupFailure],
        skipped: [CleanupItem]
    ) {
        self.disposition = disposition
        self.succeeded = succeeded
        self.failed = failed
        self.skipped = skipped
    }

    public var cleanedBytes: Int64 {
        succeeded.reduce(0) { $0 + $1.bytes }
    }

    public var succeededCount: Int { succeeded.count }
    public var failedCount: Int { failed.count }
    public var skippedCount: Int { skipped.count }
}
