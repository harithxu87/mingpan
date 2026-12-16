import Foundation
import Testing
@testable import MingPanCore

@Suite("Docker 镜像分析")
struct DockerServiceTests {
    private struct Fixture {
        let root: URL
        let cli: URL
        let log: URL
    }

    @Test("解析 Docker 大小")
    func parsesSizes() {
        #expect(DockerService.parseSize("1.2GB") == 1_200_000_000)
        #expect(DockerService.parseSize("22.4MB (50%)") == 22_400_000)
        #expect(DockerService.parseSize("1024KiB") == 1_048_576)
        #expect(DockerService.parseSize("N/A") == 0)
        #expect(DockerService.parseSize("0B") == 0)
    }

    @Test("从样例输出读取镜像、容器和引用关系")
    func loadsSnapshot() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.root) }

        let snapshot = try await DockerService.load(dockerCLI: fixture.cli.path)

        #expect(snapshot.serverVersion == "29.1.3")
        #expect(snapshot.usage.count == 2)
        #expect(snapshot.images.count == 2)
        #expect(snapshot.containers.count == 1)
        #expect(snapshot.containers.first?.name == "web")
        #expect(snapshot.containers.first?.needsStop == true)

        let used = try #require(snapshot.images.first { $0.id.contains("aaaa") })
        #expect(used.tags == ["repo:latest"])
        #expect(used.containerNames == ["web"])
        #expect(used.isUsed)

        let unused = try #require(snapshot.images.first { $0.id.contains("bbbb") })
        #expect(unused.isUsed == false)
        #expect(unused.tags == ["<none>:<none>"])
    }

    @Test("镜像和容器移除使用精确的 Docker 子命令")
    func removesWithExactCommands() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.root) }

        let imageID = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        let imageOutput = try await DockerService.removeImage(
            dockerCLI: fixture.cli.path,
            id: imageID,
            tags: [
                "docker.1ms.run/langfuse/langfuse:4",
                "docker.langfuse.com/langfuse/langfuse:4"
            ]
        )
        let containerOutput = try await DockerService.removeContainer(
            dockerCLI: fixture.cli.path,
            id: "cid1",
            stopFirst: true
        )

        #expect(imageOutput.contains("Deleted"))
        #expect(containerOutput.contains("stop"))
        #expect(containerOutput.contains("rm"))

        let lines = try String(contentsOf: fixture.log, encoding: .utf8)
            .split(whereSeparator: \.isNewline)
            .map(String.init)
        #expect(lines == [
            "image rm docker.1ms.run/langfuse/langfuse:4 docker.langfuse.com/langfuse/langfuse:4",
            "container stop cid1",
            "container rm cid1"
        ])
    }

    @Test("无标签镜像回退到镜像 ID")
    func removesUntaggedImageByID() async throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.root) }

        let imageID = "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
        _ = try await DockerService.removeImage(
            dockerCLI: fixture.cli.path,
            id: imageID,
            tags: ["<none>:<none>"]
        )

        let lines = try String(contentsOf: fixture.log, encoding: .utf8)
            .split(whereSeparator: \.isNewline)
            .map(String.init)
        #expect(lines == ["image rm \(imageID)"])
    }

    @Test("Docker 守护进程未运行时返回明确错误")
    func reportsDaemonUnavailable() async throws {
        let fixture = try makeFixture(daemonAvailable: false)
        defer { TestSupport.remove(fixture.root) }

        do {
            _ = try await DockerService.load(dockerCLI: fixture.cli.path)
            Issue.record("应当抛出 Docker 未运行错误")
        } catch let error as DockerServiceError {
            guard case .daemonUnavailable = error else {
                Issue.record("错误类型不符合预期：\(error)")
                return
            }
        }
    }

    @Test("读取 Docker.raw 的逻辑大小和实际占用")
    func readsHostImageSizes() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let relative = "Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw"
        let image = home.appendingPathComponent(relative)
        try FileManager.default.createDirectory(
            at: image.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(repeating: 0x5A, count: 4096).write(to: image)

        let info = try #require(DockerService.hostImage(home: home))
        #expect(info.logicalBytes == 4096)
        #expect(info.allocatedBytes >= 0)
        #expect(info.path.hasSuffix(relative))
    }

    @Test("可以通过环境变量指定 Docker CLI")
    func supportsCLIOverride() throws {
        let fixture = try makeFixture()
        defer { TestSupport.remove(fixture.root) }
        #expect(
            DockerService.findDockerCLI(
                environment: ["MINGDISK_DOCKER_CLI": fixture.cli.path]
            ) == fixture.cli.path
        )
    }

    private func makeFixture(daemonAvailable: Bool = true) throws -> Fixture {
        let root = try TestSupport.makeTemporaryHome()
        let cli = root.appendingPathComponent("docker")
        let log = root.appendingPathComponent("calls.log")
        let imageID = "sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        let danglingID = "sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

        let system = """
        {"Type":"Images","TotalCount":"2","Active":"1","Size":"1.2GB","Reclaimable":"600MB (50%)"}
        {"Type":"Containers","TotalCount":"1","Active":"1","Size":"10MB","Reclaimable":"0B"}
        """
        let images = """
        {"ID":"\(imageID)","Repository":"repo","Tag":"latest","Size":"1.2GB","CreatedSince":"2 days ago","Containers":"1"}
        {"ID":"\(danglingID)","Repository":"<none>","Tag":"<none>","Size":"10MB","CreatedSince":"3 days ago","Containers":"0"}
        """
        let containers = """
        {"ID":"cid1","Names":"web","Image":"repo:latest","State":"running","Status":"Up 2 hours","Size":"0B","CreatedSince":"2 hours ago"}
        """

        try system.write(to: root.appendingPathComponent("system.json"), atomically: true, encoding: .utf8)
        try images.write(to: root.appendingPathComponent("images.json"), atomically: true, encoding: .utf8)
        try containers.write(to: root.appendingPathComponent("containers.json"), atomically: true, encoding: .utf8)

        let versionBody: String
        if daemonAvailable {
            versionBody = """
            case "$1" in
              version) echo "29.1.3" ;;
              system) cat "$DIR/system.json" ;;
              image)
                if [ "$2" = "ls" ]; then cat "$DIR/images.json"
                elif [ "$2" = "rm" ]; then
                  printf 'image rm' >> "$LOG"
                  shift 2
                  for arg in "$@"; do printf ' %s' "$arg" >> "$LOG"; done
                  echo >> "$LOG"
                  echo "Deleted"
                else echo "unexpected image $2" >&2; exit 1; fi ;;
              ps) cat "$DIR/containers.json" ;;
              inspect) printf 'cid1\\tsha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\\n' ;;
              container) echo "container $2 $3" >> "$LOG"; echo "$2 $3" ;;
              *) echo "unexpected command $*" >&2; exit 1 ;;
            esac
            """
        } else {
            versionBody = """
            case "$1" in
              version)
                echo "Cannot connect to the Docker daemon at unix:///tmp/docker.sock. Is the docker daemon running?"
                exit 1 ;;
              *) echo "Docker daemon unavailable" >&2; exit 1 ;;
            esac
            """
        }

        let script = """
        #!/bin/sh
        DIR="$(cd "$(dirname "$0")" && pwd)"
        LOG="$DIR/calls.log"
        \(versionBody)
        """
        try script.write(to: cli, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cli.path)
        return Fixture(root: root, cli: cli, log: log)
    }
}
