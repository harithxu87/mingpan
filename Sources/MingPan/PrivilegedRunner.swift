import Foundation
import MingPanCore

enum PrivilegedRunner {
    struct Failure: LocalizedError {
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
                    throw Failure(message: L10n.string("管理员操作已取消。"))
                }
                let message = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                throw Failure(message: message.isEmpty ? L10n.string("管理员操作失败。") : message)
            }
            return stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }
}
