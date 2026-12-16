import Foundation
import MingPanCore

@MainActor
final class AerialStore: ObservableObject {
    @Published var report: AerialReport?
    @Published var keepIDs: Set<String> = []
    @Published var isLoading = false
    @Published var isBusy = false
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

        let fresh = await Task.detached(priority: .userInitiated) {
            AerialService.scan()
        }.value
        report = fresh

        let downloaded = Set(fresh.assets.filter(\.isDownloaded).map(\.id))
        if keepIDs.isEmpty {
            keepIDs = downloaded
        } else {
            keepIDs.formIntersection(downloaded)
        }
        if let current = fresh.assets.first(where: \.isCurrent), current.isDownloaded {
            keepIDs.insert(current.id)
        }
    }

    func applyRecommended() {
        guard let report else { return }
        keepIDs = Set(report.assets.filter(\.isCurrent).map(\.id))
        successMessage = nil
        errorMessage = nil
    }

    func keepAll() {
        guard let report else { return }
        keepIDs = Set(report.assets.filter(\.isDownloaded).map(\.id))
        successMessage = nil
        errorMessage = nil
    }

    var removalAssets: [AerialAsset] {
        guard let report else { return [] }
        return report.assets.filter { asset in
            asset.isDownloaded && !asset.isCurrent && !keepIDs.contains(asset.id)
        }
    }

    var removalBytes: Int64 {
        removalAssets.reduce(Int64(0)) { $0 + $1.bytes }
    }

    func isKept(_ asset: AerialAsset) -> Bool {
        asset.isCurrent || keepIDs.contains(asset.id)
    }

    func toggleKeep(_ asset: AerialAsset) {
        guard asset.isDownloaded, !asset.isCurrent else { return }
        if keepIDs.contains(asset.id) {
            keepIDs.remove(asset.id)
        } else {
            keepIDs.insert(asset.id)
        }
    }

    func setAutoDownload(disabled: Bool) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        successMessage = nil
        defer { isBusy = false }

        do {
            _ = try await AerialAdmin.run(
                shellCommand: AerialService.autoDownloadCommand(disabled: disabled)
            )
            successMessage = disabled
                ? L10n.string("已禁用动态壁纸自动下载服务。现有视频仍可播放。")
                : L10n.string("已恢复动态壁纸自动下载服务。")
            await scan()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeSelected() async {
        guard !isBusy else { return }
        let ids = removalAssets.map(\.id)
        guard !ids.isEmpty else { return }
        let paths = AerialService.removalPaths(for: ids)
        guard let command = AerialService.removalShellCommand(paths: paths) else { return }

        isBusy = true
        errorMessage = nil
        successMessage = nil
        defer { isBusy = false }

        do {
            _ = try await AerialAdmin.run(shellCommand: command)
            successMessage = L10n.format("已移除 %d 个动态壁纸视频。", paths.count)
            await scan()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private enum AerialAdmin {
    struct AdminError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func run(shellCommand: String) async throws -> String {
        let script = AerialService.adminAppleScript(shellCommand: shellCommand)
        return try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script]
            let output = Pipe()
            let errorPipe = Pipe()
            process.standardOutput = output
            process.standardError = errorPipe
            try process.run()
            process.waitUntilExit()

            let stdout = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let stderr = String(data: errorPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            if process.terminationStatus != 0 {
                let lower = stderr.lowercased()
                if lower.contains("-128") || lower.contains("user canceled") || lower.contains("用户取消") {
                    throw AdminError(message: L10n.string("管理员操作已取消。"))
                }
                let message = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                throw AdminError(message: message.isEmpty ? L10n.string("管理员操作失败。") : message)
            }
            return stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }
}
