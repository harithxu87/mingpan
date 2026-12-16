import AppKit
import Foundation
import MingPanCore

@MainActor
final class LargestFilesStore: ObservableObject {
    enum Phase: Equatable {
        case warning
        case scanning
        case results
    }

    @Published var phase: Phase = .warning
    @Published var report: LargeFileScanReport?
    @Published var progress = LargeFileScanProgress(scannedFiles: 0, currentPath: "")
    @Published var selectedIDs: Set<String> = []
    @Published var isScanning = false
    @Published var isMoving = false
    @Published var errorMessage: String?
    @Published var statusMessage: String?
    @Published var lastScanAt: Date?
    @Published var isRestoredFromCache = false
    @Published var isVerifyingCache = false
    @Published var missingFromCacheCount = 0
    @Published var sizeUpdatedFromCacheCount = 0
    @Published var verifiedAt: Date?

    let homeURL = FileManager.default.homeDirectoryForCurrentUser
    let rootURL = URL(fileURLWithPath: LargeFileScanner.bootDataVolumePath, isDirectory: true)

    private var scanTask: Task<Void, Never>?
    private var scanGeneration = UUID()

    init() {
        let url = LargeFileCache.defaultURL(home: homeURL)
        guard let entry = LargeFileCache.load(from: url) else { return }
        report = entry.report
        lastScanAt = entry.scannedAt
        phase = .results
        isRestoredFromCache = true
        Task { [weak self] in
            await self?.verifyCachedReport()
        }
    }

    private var cacheURL: URL {
        LargeFileCache.defaultURL(home: homeURL)
    }

    private func saveCache(report: LargeFileScanReport, scannedAt: Date) {
        let entry = LargeFileCacheEntry(report: report, scannedAt: scannedAt)
        let url = cacheURL
        Task.detached(priority: .utility) {
            try? LargeFileCache.save(entry, to: url)
        }
    }

    private func verifyCachedReport() async {
        guard !isVerifyingCache, let report else { return }
        let generation = scanGeneration
        isVerifyingCache = true
        let result = await Task.detached(priority: .userInitiated) {
            LargeFileCache.revalidate(report)
        }.value
        guard generation == scanGeneration else { return }
        self.report = result.report
        selectedIDs.formIntersection(Set(result.report.items.map(\.id)))
        missingFromCacheCount = result.missingCount
        sizeUpdatedFromCacheCount = result.sizeUpdatedCount
        verifiedAt = result.verifiedAt
        isVerifyingCache = false
        if let lastScanAt {
            saveCache(report: result.report, scannedAt: lastScanAt)
        }
    }

    var selectedItems: [LargeFileItem] {
        guard let report else { return [] }
        return report.items.filter { selectedIDs.contains($0.id) }
    }

    var selectedBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.bytes }
    }

    func setSelected(_ id: String, _ selected: Bool) {
        if selected {
            selectedIDs.insert(id)
        } else {
            selectedIDs.remove(id)
        }
    }

    func clearSelection() {
        selectedIDs.removeAll()
    }

    func reveal(_ item: LargeFileItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func startScan() {
        scanTask?.cancel()

        let generation = UUID()
        scanGeneration = generation
        phase = .scanning
        isScanning = true
        isMoving = false
        isVerifyingCache = false
        isRestoredFromCache = false
        report = nil
        selectedIDs.removeAll()
        progress = LargeFileScanProgress(scannedFiles: 0, currentPath: "")
        errorMessage = nil
        statusMessage = nil

        let root = rootURL
        let home = homeURL
        scanTask = Task { [weak self] in
            let report = await LargeFileScanner().scan(
                root: root,
                home: home,
                limit: 200,
                progress: { [weak self] update in
                    Task { @MainActor in
                        guard let self, self.scanGeneration == generation else { return }
                        self.progress = update
                    }
                }
            )
            guard let self, self.scanGeneration == generation else { return }
            self.report = report
            self.isScanning = false
            self.phase = .results
            self.isRestoredFromCache = false
            self.isVerifyingCache = false
            self.missingFromCacheCount = 0
            self.sizeUpdatedFromCacheCount = 0
            self.verifiedAt = nil
            if !report.wasCancelled {
                let now = Date()
                self.lastScanAt = now
                self.saveCache(report: report, scannedAt: now)
            }
            self.scanTask = nil
        }
    }

    func cancelScan() {
        scanTask?.cancel()
    }

    func moveSelectedToTrash() async {
        guard !isMoving, !selectedIDs.isEmpty, let report else { return }
        let items = selectedItems
        let rootPath = rootURL.standardizedFileURL.path
        isMoving = true
        errorMessage = nil
        statusMessage = nil
        defer { isMoving = false }

        let outcome: (Set<String>, Int) = await Task.detached(priority: .userInitiated) {
            var movedIDs = Set<String>()
            var failures = 0
            let fileManager = FileManager.default

            for item in items {
                let url = item.url.standardizedFileURL
                guard url.path.hasPrefix(rootPath + "/") else {
                    failures += 1
                    continue
                }
                guard let values = try? url.resourceValues(
                    forKeys: [.isRegularFileKey, .isSymbolicLinkKey]
                ),
                values.isRegularFile == true,
                values.isSymbolicLink != true
                else {
                    failures += 1
                    continue
                }

                do {
                    try fileManager.trashItem(at: url, resultingItemURL: nil)
                    movedIDs.insert(item.id)
                } catch {
                    failures += 1
                }
            }
            return (movedIDs, failures)
        }.value

        let movedIDs = outcome.0
        let failures = outcome.1
        let remaining = report.items.filter { !movedIDs.contains($0.id) }
        let updatedReport = LargeFileScanReport(
            items: remaining,
            scannedFiles: report.scannedFiles,
            skippedDirectories: report.skippedDirectories,
            rootPath: report.rootPath,
            duration: report.duration,
            wasCancelled: report.wasCancelled
        )
        self.report = updatedReport
        selectedIDs.subtract(movedIDs)
        if let lastScanAt {
            saveCache(report: updatedReport, scannedAt: lastScanAt)
        }

        if !movedIDs.isEmpty {
            statusMessage = L10n.format("已移入废纸篓：%d 项", movedIDs.count)
        }
        if failures > 0 {
            errorMessage = L10n.format("有 %d 项没有移动成功；请检查权限或文件是否仍在原位置。", failures)
        }
    }
}
