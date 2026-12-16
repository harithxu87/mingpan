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
    @Published var isMutating = false
    @Published var selectedIDs: Set<String> = []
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

    var selectedItems: [TrashItem] {
        items.filter { selectedIDs.contains($0.id) }
    }

    var selectedBytes: Int64 {
        selectedItems.reduce(0) { $0 + $1.bytes }
    }

    var canPutBackSelected: Bool {
        !selectedItems.isEmpty && selectedItems.allSatisfy { $0.originalPath != nil }
    }

    var isAllSelected: Bool {
        !items.isEmpty && selectedIDs.count == items.count
    }

    func toggleSelection(_ item: TrashItem) {
        if selectedIDs.contains(item.id) {
            selectedIDs.remove(item.id)
        } else {
            selectedIDs.insert(item.id)
        }
    }

    func selectAll() {
        selectedIDs = Set(items.map(\.id))
    }

    func clearSelection() {
        selectedIDs.removeAll()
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
        selectedIDs.formIntersection(Set(items.map(\.id)))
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

    func putBackSelected() async {
        guard !isMutating, canPutBackSelected else { return }
        let targets = selectedItems
        isMutating = true
        lastRestored = nil
        errorMessage = nil
        statusMessage = nil
        defer { isMutating = false }

        let outcome = await Task.detached(priority: .userInitiated) {
            var moved = 0
            var bytes: Int64 = 0
            var failure: String?
            for item in targets {
                do {
                    let result = try RecoveryEngine.putBack(item: item)
                    moved += 1
                    bytes += result.bytes
                } catch {
                    failure = error.localizedDescription
                    break
                }
            }
            return (moved, bytes, failure)
        }.value

        await reload()
        if outcome.0 > 0 {
            statusMessage = L10n.format("已放回原位置 %d 项，约 %@。", outcome.0, ByteText.string(outcome.1))
        }
        if let failure = outcome.2 {
            errorMessage = failure
        }
    }

    func permanentlyDeleteSelected() async {
        guard !isMutating && !selectedItems.isEmpty else { return }
        let targets = selectedItems
        let home = homeURL
        isMutating = true
        lastRestored = nil
        errorMessage = nil
        statusMessage = nil
        defer { isMutating = false }

        do {
            let deleted = try await Task.detached(priority: .userInitiated) {
                try RecoveryEngine.permanentlyDelete(items: targets, home: home)
            }.value
            await reload()
            statusMessage = L10n.format("已永久删除 %d 项。", deleted)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func emptyTrash() async {
        guard !isMutating && !items.isEmpty else { return }
        let home = homeURL
        isMutating = true
        lastRestored = nil
        errorMessage = nil
        statusMessage = nil
        defer { isMutating = false }

        do {
            let deleted = try await Task.detached(priority: .userInitiated) {
                try RecoveryEngine.emptyTrash(home: home)
            }.value
            selectedIDs.removeAll()
            await reload()
            statusMessage = L10n.format("已清空废纸篓，共 %d 项。", deleted)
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
