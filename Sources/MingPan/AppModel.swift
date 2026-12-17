import AppKit
import Foundation
import MingPanCore
import SwiftUI

enum SidebarFilter: Hashable {
    case all
    case category(CleanupCategory)

    var title: String {
        switch self {
        case .all:
            return L10n.string("总览")
        case .category(let category):
            return category.title
        }
    }

    var symbolName: String {
        switch self {
        case .all:
            return "square.grid.2x2"
        case .category(let category):
            return category.symbolName
        }
    }

    var subtitle: String {
        switch self {
        case .all:
            return L10n.string("默认只清理白名单路径，每一项都写清楚原因。")
        case .category(let category):
            switch category {
            case .caches:
                return L10n.string("可以重新生成的缓存与运行日志。")
            case .developer:
                return L10n.string("编译、包管理、IDE 与模拟器产生的数据。")
            case .protectedData:
                return L10n.string("你的备份与个人文件，只展示，不提供清理。")
            case .system:
                return L10n.string("macOS 系统级路径，只解释，不清理。")
            }
        }
    }
}

enum ActiveSheet: Identifiable {
    case cleanup
    case safety
    case disclaimer
    case profile(ResolvedAppProfile)
    case largestFiles
    case dockerAnalysis
    case systemData
    case aerialWallpapers
    case proToolsHub

    var id: String {
        switch self {
        case .cleanup:
            return "cleanup"
        case .safety:
            return "safety"
        case .disclaimer:
            return "disclaimer"
        case .profile(let profile):
            return "profile::\(profile.id)"
        case .largestFiles:
            return "largest-files"
        case .dockerAnalysis:
            return "docker-analysis"
        case .systemData:
            return "system-data"
        case .aerialWallpapers:
            return "aerial-wallpapers"
        case .proToolsHub:
            return "pro-tools-hub"
        }
    }
}

struct OutcomeBanner: Identifiable {
    enum Style {
        case success
        case warning
    }

    let id = UUID()
    let style: Style
    let title: String
    let message: String
    let showTrashButton: Bool
}

@MainActor
final class AppModel: ObservableObject {
    let homeURL: URL = FileManager.default.homeDirectoryForCurrentUser

    @Published var mode: AppMode = .clean
    @Published var usesGuidedCleanup: Bool = (
        UserDefaults.standard.object(forKey: "MingDisk.usesGuidedCleanup") as? Bool ?? true
    ) {
        didSet {
            UserDefaults.standard.set(usesGuidedCleanup, forKey: "MingDisk.usesGuidedCleanup")
        }
    }
    @Published var userLevel: UserLevel = UserLevel(
        rawValue: UserDefaults.standard.string(forKey: "MingDisk.userLevel") ?? ""
    ) ?? .novice {
        didSet {
            UserDefaults.standard.set(userLevel.rawValue, forKey: "MingDisk.userLevel")
        }
    }
    @Published var filter: SidebarFilter = .all
    @Published var riskFilter: RiskLevel?
    @Published var searchText = ""
    @Published var results: [RuleScanResult] = []
    @Published var selectedIDs: Set<String> = []
    @Published var isScanning = false
    @Published var isCleaning = false
    @Published var progress: ScanProgress
    @Published var diskUsage: DiskUsage?
    @Published var lastScanDate: Date?
    @Published var banner: OutcomeBanner?
    @Published var activeSheet: ActiveSheet?
    @Published var permissionRefreshPending = false
    @Published var errorMessage: String?

    private var scanTask: Task<Void, Never>?
    private var scanGeneration = UUID()
    private let rules: [CatalogRule]
    private let catalogOrder: [String: Int]

    init() {
        let activeRules = Catalog.current
        rules = activeRules
        catalogOrder = Dictionary(
            uniqueKeysWithValues: activeRules.enumerated().map { ($0.element.id, $0.offset) }
        )
        progress = ScanProgress(
            completedRules: 0,
            totalRules: activeRules.count,
            currentRuleTitle: nil
        )
        diskUsage = DiskInfo.usage(for: homeURL)
        Task.detached(priority: .utility) {
            InstalledAppsIndex.shared.warmUp()
        }
    }

    // MARK: - Derived state

    var isProfessional: Bool {
        userLevel == .professional
    }

    var allItems: [CleanupItem] {
        results.flatMap { $0.items }
    }

    var safeBytes: Int64 {
        allItems.filter { $0.risk == .safe }.reduce(0) { $0 + $1.bytes }
    }

    var cautionBytes: Int64 {
        allItems.filter { $0.risk == .caution }.reduce(0) { $0 + $1.bytes }
    }

    var referenceBytes: Int64 {
        allItems.filter { $0.risk == .reference }.reduce(0) { $0 + $1.bytes }
    }

    var safeItems: [CleanupItem] {
        allItems.filter { $0.isCleanable && $0.risk == .safe }
    }

    var areAllSafeItemsSelected: Bool {
        let ids = Set(safeItems.map(\.id))
        return !ids.isEmpty && ids.isSubset(of: selectedIDs)
    }

    var selectedItems: [CleanupItem] {
        allItems.filter { selectedIDs.contains($0.id) && $0.isCleanable }
    }

    var selectedCount: Int { selectedItems.count }

    var selectedBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.bytes }
    }

    var selectedSafeCount: Int {
        selectedItems.filter { $0.risk == .safe }.count
    }

    var selectedCautionCount: Int {
        selectedItems.filter { $0.risk == .caution }.count
    }

    var isBusy: Bool {
        isScanning || isCleaning
    }

    var hasPermissionIssue: Bool {
        results.contains { $0.hasPermissionIssue }
    }

    var hasAnyResults: Bool {
        results.contains { !$0.isEmptyAndClean }
    }

    var isInitialScanState: Bool {
        guard results.isEmpty else { return false }
        return isScanning || lastScanDate == nil
    }

    var pageTitle: String {
        if usesGuidedCleanup, mode == .clean { return L10n.string("引导清理") }
        if !trimmedQuery.isEmpty { return L10n.string("搜索结果") }
        if filter == .all, let riskFilter { return riskFilter.label }
        return filter.title
    }

    var pageSubtitle: String {
        if usesGuidedCleanup, mode == .clean {
            return L10n.string("按步骤确认可清理内容，最后再选择移入废纸篓或永久删除。")
        }
        if !trimmedQuery.isEmpty {
            if visibleResults.isEmpty {
                return L10n.format("没有找到与「%@」匹配的路径。", trimmedQuery)
            }
            return L10n.format("在 %d 个路径中找到了匹配结果。", visibleResults.count)
        }
        if let riskFilter {
            return L10n.format("当前只显示「%@」的项目。再次点击上方卡片可取消筛选。", riskFilter.label)
        }
        return filter.subtitle
    }

    var visibleResults: [RuleScanResult] {
        let query = trimmedQuery
        return results.compactMap { result in
            guard !result.isEmptyAndClean, passesFilter(result) else { return nil }

            let scopedResult: RuleScanResult
            if let riskFilter {
                let scopedItems = result.items.filter { $0.risk == riskFilter }
                guard !scopedItems.isEmpty else { return nil }
                scopedResult = scopedItems.count == result.items.count
                    ? result
                    : RuleScanResult(rule: result.rule, items: scopedItems, issues: result.issues)
            } else {
                scopedResult = result
            }

            guard !query.isEmpty else { return scopedResult }

            if matchesRule(scopedResult.rule, query: query) {
                return scopedResult
            }

            let matchingItems = scopedResult.items.filter { matchesItem($0, query: query) }
            let matchingIssues = scopedResult.issues.filter { matchesIssue($0, query: query) }
            guard !matchingItems.isEmpty || !matchingIssues.isEmpty else { return nil }
            return RuleScanResult(
                rule: scopedResult.rule,
                items: matchingItems,
                issues: matchingIssues
            )
        }
    }

    var visibleSections: [(category: CleanupCategory, results: [RuleScanResult])] {
        CleanupCategory.allCases.compactMap { category in
            let matching = visibleResults.filter { $0.rule.category == category }
            guard !matching.isEmpty else { return nil }
            return (category, matching)
        }
    }

    var searchIsEmpty: Bool {
        trimmedQuery.isEmpty
    }

    func toggleRiskFilter(_ risk: RiskLevel) {
        riskFilter = riskFilter == risk ? nil : risk
    }

    func clearRiskFilter() {
        riskFilter = nil
    }

    var totalRuleCount: Int {
        results.filter { !$0.isEmptyAndClean }.count
    }

    func ruleCount(for category: CleanupCategory) -> Int {
        results.filter { !$0.isEmptyAndClean && $0.rule.category == category }.count
    }

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Scanning

    func startScanIfNeeded() {
        guard !isBusy, lastScanDate == nil else { return }
        startScan()
    }

    func startScan(clearBanner: Bool = true) {
        guard !isCleaning else { return }
        scanTask?.cancel()

        let generation = UUID()
        scanGeneration = generation
        let activeRules = rules
        let home = homeURL

        isScanning = true
        results = []
        selectedIDs = []
        progress = ScanProgress(
            completedRules: 0,
            totalRules: activeRules.count,
            currentRuleTitle: nil
        )
        if clearBanner {
            banner = nil
        }
        if case .cleanup = activeSheet {
            activeSheet = nil
        }
        lastScanDate = nil
        scanTask = Task { [weak self] in
            guard let self else { return }
            let report = await ScanEngine(maxConcurrentRules: 4).scan(
                rules: activeRules,
                home: home,
                progress: { [weak self] progress in
                    await self?.receive(progress: progress, generation: generation)
                },
                ruleFinished: { [weak self] result in
                    await self?.receive(result: result, generation: generation)
                }
            )
            await self.finishScan(report, generation: generation)
        }
    }

    private func receive(progress: ScanProgress, generation: UUID) {
        guard generation == scanGeneration, isScanning else { return }
        self.progress = progress
    }

    private func receive(result: RuleScanResult, generation: UUID) {
        guard generation == scanGeneration, isScanning else { return }
        if let index = results.firstIndex(where: { $0.rule.id == result.rule.id }) {
            results[index] = result
        } else {
            results.append(result)
        }
        sortResults()
    }

    private func finishScan(_ report: ScanReport, generation: UUID) async {
        guard generation == scanGeneration else { return }
        results = report.results
        sortResults()
        isScanning = false
        progress = ScanProgress(
            completedRules: report.totalRules,
            totalRules: report.totalRules,
            currentRuleTitle: nil
        )
        lastScanDate = report.completedAt
        scanTask = nil
        let validSelection = Set(results.flatMap { $0.items }.filter(\.isCleanable).map(\.id))
        selectedIDs.formIntersection(validSelection)
        refreshDiskUsage()
    }

    func refreshDiskUsage() {
        diskUsage = DiskInfo.usage(for: homeURL)
    }

    private func sortResults() {
        results.sort {
            (catalogOrder[$0.rule.id] ?? .max) < (catalogOrder[$1.rule.id] ?? .max)
        }
    }

    // MARK: - Selection

    func isSelected(_ item: CleanupItem) -> Bool {
        selectedIDs.contains(item.id)
    }

    func setSelected(_ item: CleanupItem, _ selected: Bool) {
        guard item.isCleanable, !isBusy else { return }
        if selected {
            selectedIDs.insert(item.id)
        } else {
            selectedIDs.remove(item.id)
        }
    }

    func toggleSafeItems(in result: RuleScanResult) {
        guard !isBusy else { return }
        let ids = Set(result.safeItems.map(\.id))
        guard !ids.isEmpty else { return }
        if ids.isSubset(of: selectedIDs) {
            selectedIDs.subtract(ids)
        } else {
            selectedIDs.formUnion(ids)
        }
    }

    func allSafeItemsSelected(in result: RuleScanResult) -> Bool {
        let ids = Set(result.safeItems.map(\.id))
        return !ids.isEmpty && ids.isSubset(of: selectedIDs)
    }

    func toggleAllSafeItems() {
        guard !isBusy else { return }
        let ids = Set(safeItems.map(\.id))
        guard !ids.isEmpty else { return }
        if ids.isSubset(of: selectedIDs) {
            selectedIDs.subtract(ids)
        } else {
            selectedIDs.formUnion(ids)
        }
    }

    func clearSelection() {
        guard !isBusy else { return }
        selectedIDs.removeAll()
    }

    /// Starts a fresh guided run: only safe items are preselected. The final
    /// confirmation sheet is still required before anything is cleaned.
    func prepareGuidedCleanup() {
        guard !isBusy else { return }
        selectedIDs = Set(safeItems.map(\.id))
    }

    func switchCleanupMode(guided: Bool) {
        guard !isBusy else { return }
        usesGuidedCleanup = guided
        if !guided {
            riskFilter = nil
            searchText = ""
            filter = .all
        }
    }

    // MARK: - Cleaning

    func requestCleanup() {
        guard !isBusy, !selectedItems.isEmpty else { return }
        activeSheet = .cleanup
    }

    // MARK: - App profiles

    func showProfile(for item: CleanupItem) {
        let rule = results.first { $0.rule.id == item.ruleID }?.rule
        let profile = AppProfileResolver.resolve(
            cacheName: item.name,
            cachePath: item.displayPath,
            rule: rule,
            language: AppEnvironment.language
        )
        activeSheet = .profile(profile)
    }

    func showProfile(for rule: CatalogRule) {
        let url = PathResolver.resolve(rule.pathTemplate, home: homeURL)
        let profile = AppProfileResolver.resolve(
            cacheName: url.lastPathComponent,
            cachePath: rule.pathTemplate,
            rule: rule,
            language: AppEnvironment.language
        )
        activeSheet = .profile(profile)
    }

    func performCleanup(mode: CleanupDisposition) {
        guard !isBusy else { return }
        let items = selectedItems
        guard !items.isEmpty else { return }

        activeSheet = nil
        isCleaning = true
        banner = nil
        let activeRules = rules
        let home = homeURL

        Task { [weak self] in
            let report = await Task.detached(priority: .userInitiated) {
                Cleaner().clean(
                    items: items,
                    rules: activeRules,
                    home: home,
                    disposition: mode
                )
            }.value
            await self?.finishCleanup(report)
        }
    }

    private func finishCleanup(_ report: CleanupReport) async {
        isCleaning = false
        selectedIDs.removeAll()
        banner = cleanupBanner(for: report)
        startScan(clearBanner: false)
    }

    private func cleanupBanner(for report: CleanupReport) -> OutcomeBanner {
        let succeeded = report.succeededCount
        let failed = report.failedCount
        let skipped = report.skippedCount
        let bytes = ByteText.string(report.cleanedBytes)
        let isTrash = report.disposition == .trash

        var parts: [String] = []
        if succeeded > 0 {
            if isTrash {
                parts.append(
                    L10n.format(
                        "已将 %d 项（%@）移入废纸篓。空间会在清倒废纸篓后释放，请确认内容后手动清倒。",
                        succeeded,
                        bytes
                    )
                )
            } else {
                parts.append(
                    L10n.format("已删除 %d 项，立即释放 %@。", succeeded, bytes)
                )
            }
        }
        if skipped > 0 {
            parts.append(
                L10n.format("另有 %d 项在清理前已不存在，已跳过。", skipped)
            )
        }
        if failed > 0, let first = report.failed.first {
            parts.append(
                L10n.format("%d 项未清理：%@", failed, first.message)
            )
        }

        let title: String
        let style: OutcomeBanner.Style
        if succeeded == 0 {
            title = L10n.string("清理未完成")
            style = .warning
        } else if failed > 0 {
            title = L10n.string("部分清理完成")
            style = .warning
        } else if isTrash {
            title = L10n.string("已移入废纸篓")
            style = .success
        } else {
            title = L10n.string("已永久删除")
            style = .success
        }

        return OutcomeBanner(
            style: style,
            title: title,
            message: parts.joined(separator: " "),
            showTrashButton: isTrash && succeeded > 0
        )
    }

    func dismissBanner() {
        banner = nil
    }

    // MARK: - Finder and system settings

    func reveal(_ rule: CatalogRule) {
        reveal(PathResolver.resolve(rule.pathTemplate, home: homeURL))
    }

    func reveal(_ url: URL) {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        let parent = url.deletingLastPathComponent()
        if fileManager.fileExists(atPath: parent.path) {
            NSWorkspace.shared.activateFileViewerSelecting([parent])
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([homeURL])
        }
    }

    func openTrash() {
        NSWorkspace.shared.open(homeURL.appendingPathComponent(".Trash"))
    }

    func openDiskUtility() {
        if !NSWorkspace.shared.open(URL(fileURLWithPath: DiskService.diskUtilityPath)) {
            errorMessage = L10n.string("无法打开系统磁盘工具。")
        }
    }

    func openFullDiskAccessSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        ) else {
            errorMessage = L10n.string("无法打开系统设置，请手动前往“系统设置 → 隐私与安全性 → 完全磁盘访问权限”。")
            return
        }
        permissionRefreshPending = true
        if !NSWorkspace.shared.open(url) {
            errorMessage = L10n.string("无法打开系统设置，请手动前往“系统设置 → 隐私与安全性 → 完全磁盘访问权限”。")
        }
    }

    // MARK: - Search helpers

    private func passesFilter(_ result: RuleScanResult) -> Bool {
        switch filter {
        case .all:
            return true
        case .category(let category):
            return result.rule.category == category
        }
    }

    private func matchesRule(_ rule: CatalogRule, query: String) -> Bool {
        let fields = [
            rule.title,
            rule.pathTemplate,
            rule.purpose,
            rule.why,
            rule.impact,
            rule.advice ?? "",
            rule.category.title,
            rule.id
        ]
        return fields.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    private func matchesItem(_ item: CleanupItem, query: String) -> Bool {
        item.name.localizedCaseInsensitiveContains(query)
            || item.displayPath.localizedCaseInsensitiveContains(query)
    }

    private func matchesIssue(_ issue: ScanIssue, query: String) -> Bool {
        issue.path.localizedCaseInsensitiveContains(query)
            || issue.message.localizedCaseInsensitiveContains(query)
    }
}
