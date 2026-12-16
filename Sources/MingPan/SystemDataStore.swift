import AppKit
import Foundation
import MingPanCore

@MainActor
final class SystemDataStore: ObservableObject {
    @Published var report: SystemDataReport?
    @Published var selectedCandidateIDs: Set<String> = []
    @Published var isLoading = false
    @Published var isCleaning = false
    @Published var errorMessage: String?
    @Published var successMessage: String?

    private var hasScanned = false

    func scanIfNeeded() async {
        guard !hasScanned else { return }
        hasScanned = true
        await scan()
    }

    func scan() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let installed = InstalledAppsIndex.shared.all()
        let home = FileManager.default.homeDirectoryForCurrentUser
        var ignored: Set<String> = ["com.hailongxu.mingpan"]
        if let current = Bundle.main.bundleIdentifier {
            ignored.insert(current)
        }

        let fresh = await Task.detached(priority: .userInitiated) {
            SystemDataScanner.scan(
                installedApps: installed,
                home: home,
                includeSystemPaths: true,
                ignoredBundleIdentifiers: ignored
            )
        }.value
        report = fresh
        selectedCandidateIDs = Set(fresh.safeLeftovers.map(\.id))
    }

    var safeCandidates: [AppLeftoverCandidate] {
        report?.safeLeftovers ?? []
    }

    var confirmCandidates: [AppLeftoverCandidate] {
        report?.confirmLeftovers ?? []
    }

    var selectedCandidates: [AppLeftoverCandidate] {
        guard let report else { return [] }
        return report.leftovers.filter { selectedCandidateIDs.contains($0.id) }
    }

    var selectedBytes: Int64 {
        selectedCandidates.reduce(Int64(0)) { $0 + $1.totalBytes }
    }

    func isSelected(_ candidate: AppLeftoverCandidate) -> Bool {
        selectedCandidateIDs.contains(candidate.id)
    }

    func toggleSelection(_ candidate: AppLeftoverCandidate) {
        if selectedCandidateIDs.contains(candidate.id) {
            selectedCandidateIDs.remove(candidate.id)
        } else {
            selectedCandidateIDs.insert(candidate.id)
        }
    }

    func selectAllSafe() {
        selectedCandidateIDs = Set(safeCandidates.map(\.id))
    }

    func selectAllConfirm() {
        selectedCandidateIDs = Set(confirmCandidates.map(\.id))
    }

    func clearSelection() {
        selectedCandidateIDs.removeAll()
    }

    func trashSelected() async {
        guard !isCleaning else { return }
        let selected = selectedCandidates
        guard !selected.isEmpty else { return }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let installed = Set(InstalledAppsIndex.shared.all().map { $0.bundleIdentifier.lowercased() })

        isCleaning = true
        errorMessage = nil
        successMessage = nil
        defer { isCleaning = false }

        let result = await Task.detached(priority: .userInitiated) {
            SystemDataCleaner().trash(
                candidates: selected,
                home: home,
                installedBundleIdentifiers: installed
            )
        }.value

        await scan()
        if !result.succeededPaths.isEmpty {
            successMessage = L10n.format(
                "已把 %d 个残留移动到废纸篓，约 %@。",
                result.succeededPaths.count,
                ByteText.string(result.bytes)
            )
        }
        if !result.failures.isEmpty {
            let first = result.failures.first?.message ?? ""
            errorMessage = L10n.format(
                "有 %d 项未移动：%@",
                result.failures.count,
                first
            )
        }
    }

    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
