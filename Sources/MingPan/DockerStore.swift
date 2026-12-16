import AppKit
import Foundation
import MingPanCore

enum DockerRemovalTarget: Identifiable {
    case image(DockerImageSummary)
    case container(DockerContainerSummary)

    var id: String {
        switch self {
        case .image(let image):
            return "image:\(image.id)"
        case .container(let container):
            return "container:\(container.id)"
        }
    }

    var isImage: Bool {
        if case .image = self { return true }
        return false
    }

    var needsStop: Bool {
        if case .container(let container) = self { return container.needsStop }
        return false
    }

    var name: String {
        switch self {
        case .image(let image):
            return image.displayName
        case .container(let container):
            return container.name
        }
    }

    var subtitle: String {
        switch self {
        case .image(let image):
            return "\(image.shortID) · \(image.sizeText)"
        case .container(let container):
            return "\(container.shortID) · \(container.image) · \(container.state)"
        }
    }

    var title: String {
        switch self {
        case .image:
            return L10n.string("移除 Docker 镜像")
        case .container(let container):
            return container.needsStop
                ? L10n.string("停止并移除 Docker 容器")
                : L10n.string("移除 Docker 容器")
        }
    }

    var actionTitle: String {
        switch self {
        case .image:
            return L10n.string("移除镜像")
        case .container(let container):
            return container.needsStop
                ? L10n.string("停止并移除")
                : L10n.string("移除容器")
        }
    }

    var acknowledgement: String {
        switch self {
        case .image:
            return L10n.string("我确认该镜像及其标签已不再需要，并接受当前操作无法撤销。")
        case .container:
            return L10n.string("我确认该容器已不再需要，并接受当前操作无法撤销。")
        }
    }

    var warningPoints: [String] {
        switch self {
        case .image:
            return [
                L10n.string("Docker 会删除该镜像及其所有标签。这不是移入废纸篓，明盘无法撤销。"),
                L10n.string("使用该镜像的容器必须先单独移除；明盘不会强制停止正在运行的容器。"),
                L10n.string("如果之后还需要这个镜像，可能需要重新拉取、重新构建或从备份恢复。")
            ]
        case .container(let container):
            var points: [String] = []
            if container.needsStop {
                points.append(L10n.string("Docker 会先停止该容器，再将其移除。"))
            }
            points.append(L10n.string("容器的可写层、日志和匿名卷数据会丢失；命名卷默认保留。"))
            points.append(L10n.string("移除容器不会删除其镜像。"))
            points.append(L10n.string("这不是移入废纸篓，明盘无法撤销。"))
            return points
        }
    }
}

@MainActor
final class DockerStore: ObservableObject {
    @Published var snapshot: DockerSnapshot?
    @Published var hostImage: DockerHostImage?
    @Published var cliPath: String?
    @Published var dockerDesktopPath: String?
    @Published var isCLIMissing = false
    @Published var isDaemonUnavailable = false
    @Published var daemonDetail: String?
    @Published var isLoading = false
    @Published var isRemoving = false
    @Published var removingTargetID: String?
    @Published var errorMessage: String?
    @Published var statusMessage: String?

    init() {
        hostImage = DockerService.hostImage()
        cliPath = DockerService.findDockerCLI()
        dockerDesktopPath = DockerService.findDockerDesktop()
    }

    func reload(preserveStatus: Bool = false) async {
        guard !isLoading, !isRemoving else { return }
        isLoading = true
        isCLIMissing = false
        isDaemonUnavailable = false
        daemonDetail = nil
        errorMessage = nil
        if !preserveStatus {
            statusMessage = nil
        }
        defer { isLoading = false }

        hostImage = DockerService.hostImage()
        cliPath = DockerService.findDockerCLI()
        dockerDesktopPath = DockerService.findDockerDesktop()

        guard let cliPath else {
            isCLIMissing = true
            snapshot = nil
            return
        }

        do {
            let newSnapshot = try await DockerService.load(dockerCLI: cliPath)
            snapshot = newSnapshot
            hostImage = newSnapshot.hostImage ?? hostImage
        } catch let error as DockerServiceError {
            snapshot = nil
            switch error {
            case .cliNotFound:
                isCLIMissing = true
            case .daemonUnavailable(let detail):
                isDaemonUnavailable = true
                daemonDetail = detail
            case .commandFailed, .invalidOutput:
                errorMessage = error.localizedDescription
            }
        } catch {
            snapshot = nil
            errorMessage = error.localizedDescription
        }
    }

    func remove(_ target: DockerRemovalTarget) {
        guard !isRemoving else { return }
        if case .image(let image) = target, image.isUsed {
            errorMessage = L10n.string("这个镜像仍被容器使用，请先移除相关容器。")
            return
        }
        guard let cliPath else {
            errorMessage = L10n.string("未找到 Docker 命令行工具，无法移除。")
            return
        }

        isRemoving = true
        removingTargetID = target.id
        errorMessage = nil
        statusMessage = nil

        Task {
            do {
                switch target {
                case .image(let image):
                    _ = try await DockerService.removeImage(
                        dockerCLI: cliPath,
                        id: image.id,
                        tags: image.tags
                    )
                    statusMessage = L10n.format("已移除镜像 %@。", image.displayName)
                case .container(let container):
                    _ = try await DockerService.removeContainer(
                        dockerCLI: cliPath,
                        id: container.id,
                        stopFirst: container.needsStop
                    )
                    statusMessage = L10n.format("已移除容器 %@。", container.name)
                }
                isRemoving = false
                removingTargetID = nil
                await reload(preserveStatus: true)
            } catch {
                errorMessage = error.localizedDescription
                isRemoving = false
                removingTargetID = nil
            }
        }
    }

    func openDockerDesktop() {
        guard let dockerDesktopPath else {
            errorMessage = L10n.string("未找到 Docker Desktop。请手动打开 Docker Desktop 后再刷新。")
            return
        }
        if !NSWorkspace.shared.open(URL(fileURLWithPath: dockerDesktopPath)) {
            errorMessage = L10n.string("无法打开 Docker Desktop，请手动启动。")
        }
    }

    func openDiskUtility() {
        if !NSWorkspace.shared.open(URL(fileURLWithPath: DiskService.diskUtilityPath)) {
            errorMessage = L10n.string("无法打开系统磁盘工具。")
        }
    }

    func revealHostImage() {
        guard let path = hostImage?.path else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
