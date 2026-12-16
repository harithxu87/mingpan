import Foundation

public struct DockerHostImage: Sendable, Equatable {
    public let path: String
    public let logicalBytes: Int64
    public let allocatedBytes: Int64

    public init(path: String, logicalBytes: Int64, allocatedBytes: Int64) {
        self.path = path
        self.logicalBytes = logicalBytes
        self.allocatedBytes = allocatedBytes
    }
}

public struct DockerSystemUsage: Identifiable, Sendable, Equatable {
    public let rawType: String
    public let totalCount: Int
    public let activeCount: Int
    public let sizeText: String
    public let sizeBytes: Int64
    public let reclaimableText: String
    public let reclaimableBytes: Int64

    public var id: String { rawType }
}

public struct DockerImageSummary: Identifiable, Sendable, Equatable {
    public let id: String
    public let tags: [String]
    public let sizeText: String
    public let sizeBytes: Int64
    public let createdSince: String
    public let reportedContainerCount: Int
    public let containerIDs: [String]
    public let containerNames: [String]

    public var shortID: String {
        DockerService.shortID(id)
    }

    public var displayName: String {
        tags.first ?? "<none>"
    }

    public var isUsed: Bool {
        !containerIDs.isEmpty || reportedContainerCount > 0
    }

    public var usedByTextCount: Int {
        max(reportedContainerCount, containerIDs.count)
    }
}

public struct DockerContainerSummary: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let image: String
    public let imageID: String?
    public let state: String
    public let status: String
    public let sizeText: String
    public let createdSince: String

    public var shortID: String {
        DockerService.shortID(id)
    }

    public var isRunning: Bool {
        state.lowercased() == "running"
    }

    public var isPaused: Bool {
        state.lowercased() == "paused"
    }

    public var isRestarting: Bool {
        state.lowercased() == "restarting"
    }

    public var needsStop: Bool {
        isRunning || isPaused || isRestarting
    }
}

public struct DockerSnapshot: Sendable, Equatable {
    public let dockerCLIPath: String
    public let serverVersion: String
    public let hostImage: DockerHostImage?
    public let usage: [DockerSystemUsage]
    public let images: [DockerImageSummary]
    public let containers: [DockerContainerSummary]
    public let fetchedAt: Date
}

public enum DockerServiceError: Error, LocalizedError, Equatable {
    case cliNotFound
    case daemonUnavailable(String)
    case commandFailed(String)
    case invalidOutput(String)

    public var errorDescription: String? {
        switch self {
        case .cliNotFound:
            return AppEnvironment.text(
                "未找到 Docker 命令行工具。请安装 Docker Desktop，或确认 docker 命令可用。",
                "The Docker CLI was not found. Install Docker Desktop or make the docker command available."
            )
        case .daemonUnavailable(let detail):
            let base = AppEnvironment.text(
                "Docker 未运行，无法读取镜像和容器。请先启动 Docker Desktop。",
                "Docker is not running, so images and containers cannot be read. Start Docker Desktop first."
            )
            return detail.isEmpty ? base : "\(base)\n\(detail)"
        case .commandFailed(let detail):
            return AppEnvironment.text(
                "Docker 命令失败：\(detail)",
                "Docker command failed: \(detail)"
            )
        case .invalidOutput(let detail):
            return AppEnvironment.text(
                "无法解析 Docker 输出：\(detail)",
                "Could not parse Docker output: \(detail)"
            )
        }
    }
}

public enum DockerService {
    public static let candidateCLIPaths: [String] = [
        "/usr/local/bin/docker",
        "/opt/homebrew/bin/docker",
        "/Applications/Docker.app/Contents/Resources/bin/docker",
        "/opt/local/bin/docker"
    ]

    public static let candidateHostImages: [String] = [
        "Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw",
        "Library/Containers/com.docker.docker/Data/com.docker.driver.amd64-linux/Docker.qcow2"
    ]

    public static let dockerDesktopPaths: [String] = [
        "/Applications/Docker.app",
        "~/Applications/Docker.app"
    ]

    public static func findDockerCLI(environment: [String: String] = ProcessInfo.processInfo.environment) -> String? {
        let fileManager = FileManager.default
        if let override = environment["MINGDISK_DOCKER_CLI"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !override.isEmpty,
           fileManager.isExecutableFile(atPath: NSString(string: override).expandingTildeInPath) {
            return NSString(string: override).expandingTildeInPath
        }

        let home = fileManager.homeDirectoryForCurrentUser
        var candidates = candidateCLIPaths
        candidates.append(home.appendingPathComponent(".docker/bin/docker").path)
        return candidates.first { fileManager.isExecutableFile(atPath: $0) }
    }

    public static func findDockerDesktop() -> String? {
        let fileManager = FileManager.default
        return dockerDesktopPaths
            .map { NSString(string: $0).expandingTildeInPath }
            .first { fileManager.fileExists(atPath: $0) }
    }

    public static func hostImage(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> DockerHostImage? {
        let fileManager = FileManager.default
        for relativePath in candidateHostImages {
            let url = home.appendingPathComponent(relativePath)
            guard fileManager.fileExists(atPath: url.path) else { continue }
            let keys: Set<URLResourceKey> = [.fileSizeKey, .totalFileAllocatedSizeKey]
            guard let values = try? url.resourceValues(forKeys: keys),
                  let logical = values.fileSize
            else {
                continue
            }
            let allocated = values.totalFileAllocatedSize ?? logical
            return DockerHostImage(
                path: url.path,
                logicalBytes: Int64(logical),
                allocatedBytes: Int64(max(0, allocated))
            )
        }
        return nil
    }

    public static func load(dockerCLI: String) async throws -> DockerSnapshot {
        try await Task.detached(priority: .userInitiated) {
            try loadSync(dockerCLI: dockerCLI)
        }.value
    }

    public static func removeImage(
        dockerCLI: String,
        id: String,
        tags: [String] = []
    ) async throws -> String {
        // Docker refuses to delete an image by ID when it is referenced by
        // multiple repositories/tags. Remove via every tag instead of using
        // --force, so a mistargeted image can never be force-deleted.
        let references = tags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.contains("<none>") }
        let targets = references.isEmpty ? [id] : references
        return try await Task.detached(priority: .userInitiated) {
            try runChecked(dockerCLI, ["image", "rm"] + targets).output
        }.value
    }

    public static func removeContainer(
        dockerCLI: String,
        id: String,
        stopFirst: Bool
    ) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            var combined = ""
            if stopFirst {
                combined += try runChecked(dockerCLI, ["container", "stop", id]).output
            }
            combined += try runChecked(dockerCLI, ["container", "rm", id]).output
            return combined
        }.value
    }

    // MARK: - Loading

    private static func loadSync(dockerCLI: String) throws -> DockerSnapshot {
        let version = try runRaw(dockerCLI, ["version", "--format", "{{.Server.Version}}"])
        let versionText = version.output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard version.terminationStatus == 0, !versionText.isEmpty else {
            throw failure(from: version)
        }
        let serverVersion = versionText.components(separatedBy: .newlines).last ?? versionText

        let systemOutput = try runChecked(dockerCLI, ["system", "df", "--format", "{{json .}}"])
        let usage = try parseSystemUsage(systemOutput.output)

        let imageOutput = try runChecked(
            dockerCLI,
            ["image", "ls", "--no-trunc", "--format", "{{json .}}"]
        )
        let imageLines = try parseLines(imageOutput.output, command: "docker image ls")

        let psOutput = try runChecked(
            dockerCLI,
            ["ps", "-a", "--no-trunc", "--size", "--format", "{{json .}}"]
        )
        let containerLines = try parseLines(psOutput.output, command: "docker ps")

        let containerIDs = containerLines.compactMap { $0["ID"] as? String }
        let imageIDByContainerID = inspectContainerImages(
            dockerCLI: dockerCLI,
            containerIDs: containerIDs
        )

        let containers = buildContainers(
            from: containerLines,
            imageIDByContainerID: imageIDByContainerID
        )
        let images = buildImages(
            from: imageLines,
            containers: containers
        )

        return DockerSnapshot(
            dockerCLIPath: dockerCLI,
            serverVersion: serverVersion,
            hostImage: hostImage(),
            usage: usage,
            images: images,
            containers: containers,
            fetchedAt: Date()
        )
    }

    private static func inspectContainerImages(
        dockerCLI: String,
        containerIDs: [String]
    ) -> [String: String] {
        guard !containerIDs.isEmpty else { return [:] }
        let output = try? runRaw(
            dockerCLI,
            ["inspect", "--type", "container", "--format", "{{.Id}}\t{{.Image}}"] + containerIDs
        )
        guard let output, output.terminationStatus == 0 else { return [:] }

        var mapping: [String: String] = [:]
        for line in output.output.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { continue }
            mapping[String(parts[0])] = String(parts[1])
        }
        return mapping
    }

    private static func buildContainers(
        from lines: [[String: Any]],
        imageIDByContainerID: [String: String]
    ) -> [DockerContainerSummary] {
        lines.compactMap { line in
            guard let id = string(line["ID"]), !id.isEmpty else { return nil }
            let name = string(line["Names"]) ?? string(line["Name"]) ?? shortID(id)
            return DockerContainerSummary(
                id: id,
                name: name,
                image: string(line["Image"]) ?? "—",
                imageID: imageIDByContainerID[id],
                state: string(line["State"]) ?? "",
                status: string(line["Status"]) ?? "",
                sizeText: string(line["Size"]) ?? "—",
                createdSince: string(line["CreatedSince"]) ?? string(line["RunningFor"]) ?? "—"
            )
        }
        .sorted {
            if $0.isRunning != $1.isRunning { return $0.isRunning }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private static func buildImages(
        from lines: [[String: Any]],
        containers: [DockerContainerSummary]
    ) -> [DockerImageSummary] {
        struct Accumulator {
            var tags: [String] = []
            var sizeText: String = "—"
            var sizeBytes: Int64 = 0
            var createdSince: String = "—"
            var reportedCount: Int = 0
        }

        var grouped: [String: Accumulator] = [:]
        for line in lines {
            guard let id = string(line["ID"]), !id.isEmpty else { continue }
            var accumulator = grouped[id] ?? Accumulator()
            let repository = string(line["Repository"]) ?? "<none>"
            let tag = string(line["Tag"]) ?? "<none>"
            let displayTag: String
            if repository == "<none>" && tag == "<none>" {
                displayTag = "<none>:<none>"
            } else if tag == "<none>" {
                displayTag = repository
            } else {
                displayTag = "\(repository):\(tag)"
            }
            if !accumulator.tags.contains(displayTag) {
                accumulator.tags.append(displayTag)
            }
            if accumulator.sizeText == "—", let size = string(line["Size"]) {
                accumulator.sizeText = size
                accumulator.sizeBytes = parseSize(size)
            }
            if accumulator.createdSince == "—", let created = string(line["CreatedSince"]) {
                accumulator.createdSince = created
            }
            if let count = optionalInt(line["Containers"]) {
                accumulator.reportedCount = max(accumulator.reportedCount, count)
            }
            grouped[id] = accumulator
        }

        let tagToImageID = Dictionary(
            grouped.flatMap { id, accumulator in
                accumulator.tags.map { ($0, id) }
            },
            uniquingKeysWith: { first, _ in first }
        )

        return grouped.map { id, accumulator in
            let matchingContainers = containers.filter { container in
                if let imageID = container.imageID {
                    return imageID == id
                }
                if let byTag = tagToImageID[container.image] {
                    return byTag == id
                }
                return container.image.hasPrefix(id) || id.hasPrefix(container.image)
            }

            return DockerImageSummary(
                id: id,
                tags: accumulator.tags.sorted(),
                sizeText: accumulator.sizeText,
                sizeBytes: accumulator.sizeBytes,
                createdSince: accumulator.createdSince,
                reportedContainerCount: accumulator.reportedCount,
                containerIDs: matchingContainers.map(\.id),
                containerNames: matchingContainers.map(\.name)
            )
        }
        .sorted {
            if $0.sizeBytes != $1.sizeBytes { return $0.sizeBytes > $1.sizeBytes }
            return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    // MARK: - Parsing

    static func parseSystemUsage(_ output: String) throws -> [DockerSystemUsage] {
        let lines = try parseLines(output, command: "docker system df")
        var rows: [DockerSystemUsage] = []
        for line in lines {
            guard let type = string(line["Type"]), !type.isEmpty else { continue }
            let sizeText = string(line["Size"]) ?? "—"
            let reclaimableText = string(line["Reclaimable"]) ?? "—"
            rows.append(
                DockerSystemUsage(
                    rawType: type,
                    totalCount: optionalInt(line["TotalCount"]) ?? 0,
                    activeCount: optionalInt(line["Active"]) ?? 0,
                    sizeText: sizeText,
                    sizeBytes: parseSize(sizeText),
                    reclaimableText: reclaimableText,
                    reclaimableBytes: parseSize(reclaimableText)
                )
            )
        }
        return rows
    }

    static func parseSize(_ text: String) -> Int64 {
        let cleaned = text
            .components(separatedBy: "(").first?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !cleaned.isEmpty, cleaned.uppercased() != "N/A" else { return 0 }

        var numberPart = ""
        var unitPart = ""
        for character in cleaned {
            if character.isNumber || character == "." {
                if unitPart.isEmpty {
                    numberPart.append(character)
                }
            } else if character.isWhitespace {
                continue
            } else {
                unitPart.append(character)
            }
        }
        guard let value = Double(numberPart), value > 0 else { return 0 }

        let unit = unitPart.lowercased()
        let multiplier: Double
        switch unit {
        case "", "b":
            multiplier = 1
        case "kb":
            multiplier = 1_000
        case "kib":
            multiplier = 1_024
        case "mb":
            multiplier = 1_000_000
        case "mib":
            multiplier = 1_024 * 1_024
        case "gb":
            multiplier = 1_000_000_000
        case "gib":
            multiplier = 1_024 * 1_024 * 1_024
        case "tb":
            multiplier = 1_000_000_000_000
        case "tib":
            multiplier = 1_024 * 1_024 * 1_024 * 1_024
        case "pb":
            multiplier = 1_000_000_000_000_000
        case "pib":
            multiplier = 1_024 * 1_024 * 1_024 * 1_024 * 1_024
        default:
            return 0
        }
        return Int64(value * multiplier)
    }

    static func shortID(_ id: String) -> String {
        var value = id
        if value.hasPrefix("sha256:") {
            value.removeFirst("sha256:".count)
        }
        return String(value.prefix(12))
    }

    private static func parseLines(_ output: String, command: String) throws -> [[String: Any]] {
        var result: [[String: Any]] = []
        let rawLines = output.split(whereSeparator: \.isNewline)
        for raw in rawLines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            guard let data = line.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                throw DockerServiceError.invalidOutput(
                    "\(command): \(line.prefix(180))"
                )
            }
            result.append(object)
        }
        return result
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }

    private static func optionalInt(_ value: Any?) -> Int? {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String { return Int(value) }
        return nil
    }

    // MARK: - Command helpers

    private static func runRaw(_ executable: String, _ arguments: [String]) throws -> CommandOutput {
        do {
            return try CommandRunner.run(executable: executable, arguments: arguments)
        } catch {
            throw DockerServiceError.commandFailed(error.localizedDescription)
        }
    }

    private static func runChecked(_ executable: String, _ arguments: [String]) throws -> CommandOutput {
        let output = try runRaw(executable, arguments)
        guard output.terminationStatus == 0 else {
            throw failure(from: output)
        }
        return output
    }

    private static func failure(from output: CommandOutput) -> DockerServiceError {
        let message = sanitized(output.output)
        let lower = message.lowercased()
        if lower.contains("cannot connect to the docker daemon")
            || lower.contains("is the docker daemon running")
            || lower.contains("error during connect")
        {
            return .daemonUnavailable(message)
        }
        return .commandFailed(message)
    }

    private static func sanitized(_ output: String) -> String {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 600 else { return trimmed }
        return String(trimmed.prefix(600)) + "…"
    }
}
