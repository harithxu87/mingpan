import AppKit
import Foundation
import MingPanCore

@MainActor
final class RecoveryStore: ObservableObject {
    @Published var items: [TrashItem] = []
    @Published var snapshots: [LocalSnapshot] = []
    @Published var timeMachineConfigured = false
    @Published var photoRecPath: String?
    @Published var isLoading = false
    @Published var isRestoring = false
    @Published var errorMessage: String?
    @Published var statusMessage: String?
    @Published var lastRestored: RecoveryRestoreResult?

    let homeURL = FileManager.default.homeDirectoryForCurrentUser

    var trashURL: URL {
        homeURL.appendingPathComponent(".Trash", isDirectory: true)
    }

    var totalBytes: Int64 {
        items.reduce(0) { $0 + $1.bytes }
    }

    func reload() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let environment = await RecoveryEngine.loadEnvironment(home: homeURL)
        items = environment.trashItems
        snapshots = environment.snapshots
        timeMachineConfigured = environment.timeMachineConfigured
        photoRecPath = environment.photoRecPath
    }

    func restore(_ item: TrashItem, to directory: URL) async {
        guard !isRestoring else { return }
        isRestoring = true
        errorMessage = nil
        statusMessage = nil
        defer { isRestoring = false }

        do {
            let result = try await Task.detached(priority: .userInitiated) {
                try RecoveryEngine.restoreCopy(of: item, to: directory)
            }.value
            lastRestored = result
            statusMessage = L10n.format("已恢复到：%@", result.destination.path)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reveal(_ item: TrashItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func revealRestored() {
        guard let lastRestored else { return }
        NSWorkspace.shared.activateFileViewerSelecting([lastRestored.destination])
    }

    func openTrash() {
        NSWorkspace.shared.open(trashURL)
    }

    func openTimeMachine() {
        let appURL = URL(fileURLWithPath: RecoveryEngine.timeMachineAppPath)
        if FileManager.default.fileExists(atPath: appURL.path) {
            NSWorkspace.shared.open(appURL)
        } else {
            NSWorkspace.shared.open(
                URL(string: "x-apple.systempreferences:com.apple.TimeMachine-Settings.extension")!
            )
        }
    }

    func openPhotoRecGuide() {
        NSWorkspace.shared.open(RecoveryEngine.photoRecGuideURL)
    }
}
