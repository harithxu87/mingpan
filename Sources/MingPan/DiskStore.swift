import AppKit
import Foundation
import MingPanCore

@MainActor
final class DiskStore: ObservableObject {
    @Published var inventory: DiskInventory?
    @Published var isLoading = false
    @Published var errorMessage: String?

    @Published var verifyTarget: DiskVolume?
    @Published var verifyOutput: CommandOutput?
    @Published var isVerifying = false

    private var verifyJob: CommandJob?

    func reload() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            inventory = try await DiskService.loadInventory()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func verify(_ volume: DiskVolume) {
        guard !isVerifying else { return }
        let job = DiskService.verifyJob(for: volume.deviceIdentifier)
        verifyJob = job
        verifyTarget = volume
        verifyOutput = nil
        isVerifying = true
        errorMessage = nil

        Task {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try job.run()
                }.value
                verifyOutput = result
            } catch {
                errorMessage = error.localizedDescription
            }
            isVerifying = false
            verifyJob = nil
        }
    }

    func cancelVerification() {
        verifyJob?.cancel()
    }

    func clearVerification() {
        verifyJob?.cancel()
        verifyTarget = nil
        verifyOutput = nil
        isVerifying = false
    }

    func openDiskUtility() {
        NSWorkspace.shared.open(URL(fileURLWithPath: DiskService.diskUtilityPath))
    }

    func openVolumeInFinder(_ volume: DiskVolume) {
        guard let mountPoint = volume.mountPoint else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: mountPoint, isDirectory: true))
    }
}
