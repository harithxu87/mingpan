import AppKit
import Foundation
import MingPanCore

@MainActor
final class SystemDataStore: ObservableObject {
    @Published var report: SystemDataReport?
    @Published var selectedCandidateIDs: Set<String> = []
    @Published var isLoading = false
    @Published var isCleaning = false
    @Published var scanProgress: Double = 0
    @Published var adminFallbackPaths: [String] = []
    @Published var showsAdminFallbackPrompt = false
    @Published var permissionRefreshPending = false
    @Published var errorMessage: String?
    @Published var successMessage: String?

    private var hasScanned = false

    func scanIfNeeded() async {
        guard !hasScanned else { return }
        hasScanned = true
        await scan()
    }

    var canAdminTrash: Bool {
        !adminFallbackPaths.isEmpty && !isCleaning
    }

    func scan(preselect: Set<String>? = nil) async {
        guard !isLoading else { return }
        isLoading = true
        scanProgress = 0
        errorMessage = nil
        if preselect == nil {
            adminFallbackPaths = []
            showsAdminFallbackPrompt = false
        }
        let started = Date()
        let timer = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard let self, self.isLoading else { break }
                let elapsed = Date().timeIntervalSince(started)
                let estimate = min(0.96, 0.96 * (1 - exp(-elapsed / 18.0)))
                if estimate > self.scanProgress {
                    self.scanProgress = estimate
                }
            }
        }
        defer {
            timer.cancel()
            scanProgress = 1.0
            isLoading = false
        }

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
        if let preselect {
            let available = Set(fresh.leftovers.map(\.id))
            selectedCandidateIDs = preselect.intersection(available)
        } else {
            selectedCandidateIDs = Set(fresh.safeLeftovers.map(\.id))
            adminFallbackPaths = []
            showsAdminFallbackPrompt = false
        }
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

        let result = await Task.detached(priority: .userInitiated) {
            SystemDataCleaner().trash(
                candidates: selected,
                home: home,
                installedBundleIdentifiers: installed
            )
        }.value

        isCleaning = false
        let failedIDs = Set(result.failures.map(\.bundleIdentifier))
        let permissionPaths = result.failures.filter(\.isPermission).map(\.path)
        await scan(preselect: failedIDs)
        adminFallbackPaths = permissionPaths
        showsAdminFallbackPrompt = !permissionPaths.isEmpty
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

    /// Explicit fallback for leftovers protected by macOS App Data TCC. Only
    /// paths that failed with a permission error are passed here, and the user
    /// confirms through the standard administrator prompt.
    func adminTrashFailed() async {
        guard !isCleaning, !adminFallbackPaths.isEmpty else { return }
        let paths = adminFallbackPaths
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard let command = SystemDataCleaner.adminTrashCommand(paths: paths, home: home) else {
            errorMessage = L10n.string("没有可移动的受保护项目。")
            return
        }
        let failedIDs = Set(selectedCandidates.map(\.id))
        showsAdminFallbackPrompt = false
        isCleaning = true
        errorMessage = nil
        successMessage = nil
        do {
            _ = try await PrivilegedRunner.run(shellCommand: command)
            isCleaning = false
            adminFallbackPaths = []
            await scan(preselect: failedIDs)
            successMessage = L10n.format("已以管理员身份把 %d 个残留移动到废纸篓。", paths.count)
        } catch {
            isCleaning = false
            errorMessage = error.localizedDescription
        }
    }

    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
