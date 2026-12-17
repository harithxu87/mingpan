import AppKit
import Foundation
import MingPanCore

@MainActor
final class ProToolsHubStore: ObservableObject {
    enum Tool: String, CaseIterable, Identifiable {
        case appUninstall
        case folderMap
        case developer
        case snapshots
        case processes
        case startup
        case iosBackups

        var id: String { rawValue }

        var title: String {
            switch self {
            case .appUninstall: return L10n.string("应用与卸载")
            case .folderMap: return L10n.string("大文件夹地图")
            case .developer: return L10n.string("开发工具清理")
            case .snapshots: return L10n.string("APFS 快照")
            case .processes: return L10n.string("磁盘占用进程")
            case .startup: return L10n.string("启动项与后台代理")
            case .iosBackups: return L10n.string("iOS 备份")
            }
        }

        var subtitle: String {
            switch self {
            case .appUninstall: return L10n.string("应用、容器、缓存和启动项放在一起查看")
            case .folderMap: return L10n.string("按文件夹逐层查看占用")
            case .developer: return L10n.string("Xcode、包管理器和 IDE 产生的数据")
            case .snapshots: return L10n.string("本地 APFS 快照和可清除空间")
            case .processes: return L10n.string("已删除但仍被进程占用的文件")
            case .startup: return L10n.string("用户与本机 LaunchAgent / LaunchDaemon")
            case .iosBackups: return L10n.string("本机保存的 iPhone / iPad 备份")
            }
        }

        var symbol: String {
            switch self {
            case .appUninstall: return "app.badge"
            case .folderMap: return "square.split.2x2"
            case .developer: return "hammer"
            case .snapshots: return "clock.arrow.circlepath"
            case .processes: return "waveform.path.ecg"
            case .startup: return "power"
            case .iosBackups: return "iphone"
            }
        }
    }

    let homeURL = FileManager.default.homeDirectoryForCurrentUser

    @Published var tool: Tool = .appUninstall
    @Published var apps: [ProToolApp] = []
    @Published var selectedAppID: String?
    @Published var isLoadingApps = false
    @Published var appError: String?
    @Published var appStatus: String?

    @Published var folderHistory: [URL] = []
    @Published var folderEntries: [ProToolFolder] = []
    @Published var isLoadingFolders = false
    @Published var folderError: String?

    @Published var snapshots: [LocalSnapshot] = []
    @Published var diskSpace: ProToolsDiskSpace?
    @Published var isLoadingSnapshots = false
    @Published var snapshotError: String?

    @Published var deletedOpenFiles: [ProToolDeletedOpenFile] = []
    @Published var isLoadingProcesses = false
    @Published var processError: String?

    @Published var startupItems: [ProToolStartupItem] = []
    @Published var isLoadingStartup = false
    @Published var startupError: String?

    @Published var iosBackups: [ProToolIOSBackup] = []
    @Published var isLoadingBackups = false
    @Published var iosError: String?

    private var loadedTools: Set<Tool> = []

    var folderRoots: [(String, URL)] {
        [
            (L10n.string("用户目录"), homeURL),
            (L10n.string("应用程序"), URL(fileURLWithPath: "/Applications", isDirectory: true)),
            (L10n.string("资源库"), homeURL.appendingPathComponent("Library", isDirectory: true))
        ]
    }

    var currentFolderURL: URL? {
        folderHistory.last
    }

    var selectedApp: ProToolApp? {
        guard let selectedAppID else { return nil }
        return apps.first { $0.id == selectedAppID }
    }

    func load(_ tool: Tool) async {
        guard !loadedTools.contains(tool) else { return }
        loadedTools.insert(tool)
        await reload(tool)
    }

    func reload(_ tool: Tool) async {
        switch tool {
        case .appUninstall:
            await loadApps()
        case .folderMap:
            await loadFolders(root: currentFolderURL ?? homeURL)
        case .developer:
            break
        case .snapshots:
            await loadSnapshots()
        case .processes:
            await loadProcesses()
        case .startup:
            await loadStartup()
        case .iosBackups:
            await loadBackups()
        }
    }

    func refreshCurrent() async {
        loadedTools.remove(tool)
        await reload(tool)
        loadedTools.insert(tool)
    }

    func loadApps() async {
        guard !isLoadingApps else { return }
        isLoadingApps = true
        appError = nil
        appStatus = nil
        let home = homeURL
        let items = await Task.detached(priority: .userInitiated) {
            ProToolsInventory.installedApps(home: home)
        }.value
        apps = items
        if let selectedAppID, !items.contains(where: { $0.id == selectedAppID }) {
            self.selectedAppID = nil
        }
        isLoadingApps = false
    }

    func moveAppToTrash(_ app: ProToolApp) async {
        guard selectedAppID == app.id else { return }
        appError = nil
        appStatus = nil
        let paths = [app.path] + app.related.map(\.path)
        let outcome = await Task.detached(priority: .userInitiated) {
            var succeeded = 0
            var failed = 0
            for path in paths {
                do {
                    try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
                    succeeded += 1
                } catch {
                    failed += 1
                }
            }
            return (succeeded, failed)
        }.value
        if outcome.1 == 0 {
            appStatus = L10n.format("已将 %d 个路径移入废纸篓。", outcome.0)
        } else {
            appError = L10n.format("已移入 %d 个路径，%d 个失败；可能需要授权或关闭正在使用的应用。", outcome.0, outcome.1)
        }
        selectedAppID = nil
        await loadApps()
    }

    func loadFolders(root: URL) async {
        guard !isLoadingFolders else { return }
        isLoadingFolders = true
        folderError = nil
        if folderHistory.last?.standardizedFileURL != root.standardizedFileURL {
            folderHistory = [root.standardizedFileURL]
        }
        let entries = await Task.detached(priority: .userInitiated) {
            ProToolsInventory.folderChildren(of: root)
        }.value
        folderEntries = entries
        isLoadingFolders = false
    }

    func openFolder(_ entry: ProToolFolder) async {
        guard entry.isDirectory else { return }
        let url = URL(fileURLWithPath: entry.path, isDirectory: true)
        folderHistory.append(url)
        isLoadingFolders = false
        await loadFolders(root: url)
    }

    func goUpFolder() async {
        guard folderHistory.count > 1 else { return }
        folderHistory.removeLast()
        guard let root = folderHistory.last else { return }
        isLoadingFolders = false
        await loadFolders(root: root)
    }

    func selectRoot(_ url: URL) async {
        folderHistory = [url]
        folderEntries = []
        await loadFolders(root: url)
    }

    func loadSnapshots() async {
        guard !isLoadingSnapshots else { return }
        isLoadingSnapshots = true
        snapshotError = nil
        let (items, space) = await Task.detached(priority: .userInitiated) {
            let snapshots = await ProToolsInventory.snapshots()
            return (snapshots, ProToolsInventory.diskSpace())
        }.value
        snapshots = items
        diskSpace = space
        isLoadingSnapshots = false
    }

    func loadProcesses() async {
        guard !isLoadingProcesses else { return }
        isLoadingProcesses = true
        processError = nil
        let items = await Task.detached(priority: .userInitiated) {
            ProToolsInventory.deletedOpenFiles()
        }.value
        deletedOpenFiles = items
        isLoadingProcesses = false
    }

    func loadStartup() async {
        guard !isLoadingStartup else { return }
        isLoadingStartup = true
        startupError = nil
        let home = homeURL
        let items = await Task.detached(priority: .userInitiated) {
            ProToolsInventory.startupItems(home: home)
        }.value
        startupItems = items
        isLoadingStartup = false
    }

    func loadBackups() async {
        guard !isLoadingBackups else { return }
        isLoadingBackups = true
        iosError = nil
        let home = homeURL
        let items = await Task.detached(priority: .userInitiated) {
            ProToolsInventory.iosBackups(home: home)
        }.value
        iosBackups = items
        isLoadingBackups = false
    }

    func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
