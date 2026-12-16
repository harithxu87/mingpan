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

    let homeURL = FileManager.default.homeDirectoryForCurrentUser
    let rootURL = URL(fileURLWithPath: LargeFileScanner.bootDataVolumePath, isDirectory: true)

    private var scanTask: Task<Void, Never>?
    private var scanGeneration = UUID()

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
        self.report = LargeFileScanReport(
            items: remaining,
            scannedFiles: report.scannedFiles,
            skippedDirectories: report.skippedDirectories,
            rootPath: report.rootPath,
            duration: report.duration,
            wasCancelled: report.wasCancelled
        )
        selectedIDs.subtract(movedIDs)

        if !movedIDs.isEmpty {
            statusMessage = L10n.format("已移入废纸篓：%d 项", movedIDs.count)
        }
        if failures > 0 {
            errorMessage = L10n.format("有 %d 项没有移动成功；请检查权限或文件是否仍在原位置。", failures)
        }
    }
}
