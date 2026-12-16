import Foundation

public struct CommandOutput: Sendable, Equatable {
    public let executable: String
    public let arguments: [String]
    public let terminationStatus: Int32
    public let output: String
    public let duration: TimeInterval
    public let wasCancelled: Bool

    public init(
        executable: String,
        arguments: [String],
        terminationStatus: Int32,
        output: String,
        duration: TimeInterval,
        wasCancelled: Bool
    ) {
        self.executable = executable
        self.arguments = arguments
        self.terminationStatus = terminationStatus
        self.output = output
        self.duration = duration
        self.wasCancelled = wasCancelled
    }
}

public enum CommandRunnerError: Error, LocalizedError, Equatable {
    case launchFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .launchFailed(let message):
            return AppEnvironment.text(
                "无法启动系统工具：\(message)",
                "Could not launch the system tool: \(message)"
            )
        case .cancelled:
            return AppEnvironment.text("操作已取消。", "The operation was cancelled.")
        }
    }
}

public enum CommandRunner {
    /// Runs a system tool without a shell and returns combined stdout/stderr.
    public static func run(executable: String, arguments: [String]) throws -> CommandOutput {
        let job = CommandJob(executable: executable, arguments: arguments)
        return try job.run()
    }
}

/// A command that can be cancelled from another thread. Used for long-running
/// volume verification. Only synchronous read-only commands are passed here.
public final class CommandJob: @unchecked Sendable {
    public let executable: String
    public let arguments: [String]

    private let process = Process()
    private let pipe = Pipe()
    private let lock = NSLock()
    private var cancelled = false

    public init(executable: String, arguments: [String]) {
        self.executable = executable
        self.arguments = arguments
    }

    public func cancel() {
        lock.lock()
        cancelled = true
        let running = process.isRunning
        lock.unlock()
        if running {
            process.terminate()
        }
    }

    public func run() throws -> CommandOutput {
        let startedAt = Date()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = pipe

        lock.lock()
        if cancelled {
            lock.unlock()
            throw CommandRunnerError.cancelled
        }
        lock.unlock()

        do {
            try process.run()
        } catch {
            throw CommandRunnerError.launchFailed(error.localizedDescription)
        }

        lock.lock()
        let shouldTerminate = cancelled
        lock.unlock()
        if shouldTerminate, process.isRunning {
            process.terminate()
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        lock.lock()
        let wasCancelled = cancelled
        lock.unlock()

        return CommandOutput(
            executable: executable,
            arguments: arguments,
            terminationStatus: process.terminationStatus,
            output: String(decoding: data, as: UTF8.self),
            duration: Date().timeIntervalSince(startedAt),
            wasCancelled: wasCancelled
        )
    }
}
