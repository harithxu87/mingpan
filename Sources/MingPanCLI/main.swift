import Foundation
import MingPanCore

@main
struct MingPanCLI {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if arguments.contains("--help") || arguments.contains("-h") {
            printUsage()
            return
        }

        let showAll = arguments.contains("--all")
        let showExplanations = !arguments.contains("--short")
        let home = FileManager.default.homeDirectoryForCurrentUser

        writeError("明盘 · 只读扫描（不会删除任何文件）\n开始扫描：\(home.path)\n")

        let report = await ScanEngine(maxConcurrentRules: 4).scan(
            rules: Catalog.all,
            home: home,
            progress: { progress in
                if progress.completedRules > 0,
                   progress.completedRules % 4 == 0,
                   progress.completedRules < progress.totalRules {
                    writeError("已分析 \(progress.completedRules)/\(progress.totalRules) 个路径…\n")
                }
            }
        )

        print("")
        print("明盘 · 本机存储扫描")
        print("主目录：\(home.path)")
        print("完成时间：\(report.completedAt.formatted(date: .abbreviated, time: .shortened))")
        if let usage = DiskInfo.usage(for: home) {
            print("磁盘：已用 \(ByteText.string(usage.usedBytes))，可用 \(ByteText.string(usage.freeBytes))，共 \(ByteText.string(usage.totalBytes))")
        }
        print("")
        printSummary(report)

        for category in CleanupCategory.allCases {
            let results = report.results.filter {
                $0.rule.category == category && (!($0.isEmptyAndClean))
            }
            guard !results.isEmpty else { continue }

            print("")
            print("## \(category.title)")

            for result in results {
                printRule(result, home: home, showAll: showAll, showExplanations: showExplanations)
            }
        }

        let permissionIssues = report.results.filter { $0.hasPermissionIssue }
        if !permissionIssues.isEmpty {
            print("")
            print("提示：有 \(permissionIssues.count) 个路径存在权限问题。")
            print("如要看邮件、信息、iOS 备份等受保护目录，请在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中授权后再运行。")
        }

        print("")
        print("这只是只读扫描。清理请打开明盘 App，或在 `swift run MingPan` 后使用界面。")
    }

    private static func printSummary(_ report: ScanReport) {
        let items = report.items
        let safeBytes = items.filter { $0.risk == .safe }.reduce(Int64(0)) { $0 + $1.bytes }
        let cautionBytes = items.filter { $0.risk == .caution }.reduce(Int64(0)) { $0 + $1.bytes }
        let referenceBytes = items.filter { $0.risk == .reference }.reduce(Int64(0)) { $0 + $1.bytes }
        print("可安全清理：\(ByteText.string(safeBytes))   需确认：\(ByteText.string(cautionBytes))   仅供了解：\(ByteText.string(referenceBytes))")
    }

    private static func printRule(
        _ result: RuleScanResult,
        home: URL,
        showAll: Bool,
        showExplanations: Bool
    ) {
        let rule = result.rule
        let badge = result.displayedRisk.compactLabel
        print("")
        print("[\(badge)] \(rule.title)  ·  \(ByteText.string(result.totalBytes))")
        print("  \(rule.pathTemplate)")

        if showExplanations {
            print("  作用：\(rule.purpose)")
            print("  \(rule.isCleanable ? "为什么可以删" : "为什么不要直接删")：\(rule.why)")
            print("  \(rule.isCleanable ? "清理后" : "如果直接删除")：\(rule.impact)")
            if let advice = rule.advice {
                print("  \(rule.isCleanable ? "提示" : "建议")：\(advice)")
            }
        }

        for issue in result.issues {
            print("  ! \(issue.path)：\(issue.message)")
        }

        guard rule.isCleanable, !result.items.isEmpty else { return }

        let visibleItems = showAll ? result.items : Array(result.items.prefix(8))
        for item in visibleItems {
            let suffix = item.isIncomplete ? "（部分内容未读取）" : ""
            print("    - \(item.name)  \(ByteText.string(item.bytes))\(suffix)")
            if rule.expandsChildren {
                print("      \(item.displayPath)")
            }
        }

        if !showAll, result.items.count > visibleItems.count {
            let rest = result.items.dropFirst(visibleItems.count)
            let restBytes = rest.reduce(Int64(0)) { $0 + $1.bytes }
            print("    … 还有 \(rest.count) 项，共 \(ByteText.string(restBytes))；使用 --all 查看全部")
        }
    }

    private static func printUsage() {
        print(
            """
            明盘 CLI — 只读扫描本机常见缓存与说明路径

            用法：
              mingpan-cli [--short] [--all]

            选项：
              --short    不打印每条路径的作用、原因和影响
              --all      展开所有缓存子项（默认只显示前 8 项）
              --help     显示帮助

            该命令不会删除文件；清理请在明盘 App 中进行。
            """
        )
    }

    private static func writeError(_ text: String) {
        FileHandle.standardError.write(Data(text.utf8))
    }
}
