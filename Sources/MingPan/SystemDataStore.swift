import AppKit
import Foundation
import MingPanCore

@MainActor
final class SystemDataStore: ObservableObject {
    @Published var report: SystemDataReport?
    @Published var isLoading = false
    @Published var errorMessage: String?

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

        report = await Task.detached(priority: .userInitiated) {
            SystemDataScanner.scan(
                installedApps: installed,
                home: home,
                includeSystemPaths: true,
                ignoredBundleIdentifiers: ignored
            )
        }.value
    }

    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
