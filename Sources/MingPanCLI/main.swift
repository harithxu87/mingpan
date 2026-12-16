import Foundation
import MingPanCore

private func L(_ chinese: String, _ english: String) -> String {
    AppEnvironment.text(chinese, english)
}

private func LF(_ chinese: String, _ english: String, _ arguments: CVarArg...) -> String {
    let format = AppEnvironment.text(chinese, english)
    return String(format: format, locale: Locale.current, arguments: arguments)
}

@main
struct MingPanCLI {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())
        _ = configureLanguage(arguments: arguments)

        if arguments.contains("--help") || arguments.contains("-h") {
            printUsage()
            return
        }

        let showAll = arguments.contains("--all")
        let showExplanations = !arguments.contains("--short")
        let home = FileManager.default.homeDirectoryForCurrentUser
        let rules = Catalog.current

        writeError(
            L(
                "明盘 · 只读扫描（不会删除任何文件）",
                "MingDisk · read-only scan (no files will be deleted)"
            )
            + "\n"
            + LF("开始扫描：%@", "Scanning: %@", home.path)
            + "\n"
        )

        let report = await ScanEngine(maxConcurrentRules: 4).scan(
            rules: rules,
            home: home,
            progress: { progress in
                if progress.completedRules > 0,
                   progress.completedRules % 4 == 0,
                   progress.completedRules < progress.totalRules {
                    writeError(
                        LF(
                            "已分析 %d/%d 个路径…",
                            "Analyzed %d/%d paths…",
                            progress.completedRules,
                            progress.totalRules
                        ) + "\n"
                    )
                }
            }
        )

        print("")
        print(L("明盘 · 本机存储扫描", "MingDisk · local storage scan"))
        print(LF("主目录：%@", "Home: %@", home.path))
        print(
            LF(
                "完成时间：%@",
                "Completed: %@",
                formatTimestamp(report.completedAt)
            )
        )
        if let usage = DiskInfo.usage(for: home) {
            print(
                LF(
                    "磁盘：已用 %@，可用 %@，共 %@",
                    "Disk: used %@ · available %@ · total %@",
                    ByteText.string(usage.usedBytes),
                    ByteText.string(usage.freeBytes),
                    ByteText.string(usage.totalBytes)
                )
            )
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
                printRule(result, showAll: showAll, showExplanations: showExplanations)
            }
        }

        let permissionIssues = report.results.filter { $0.hasPermissionIssue }
        if !permissionIssues.isEmpty {
            print("")
            print(
                LF(
                    "提示：有 %d 个路径存在权限问题。",
                    "Note: %d paths have permission issues.",
                    permissionIssues.count
                )
            )
            print(
                L(
                    "如要看邮件、信息、iOS 备份等受保护目录，请在“系统设置 → 隐私与安全性 → 完全磁盘访问权限”中授权后再运行。",
                    "To inspect Mail, Messages, iOS backups, and other protected folders, grant Full Disk Access in System Settings > Privacy & Security, then run again."
                )
            )
        }

        print("")
        print(
            L(
                "这只是只读扫描。清理请打开明盘 App，或在 `swift run MingPan` 后使用界面。",
                "This was a read-only scan. To clean, open the MingDisk app, or run `swift run MingPan` and use the UI."
            )
        )
    }

    private static func printSummary(_ report: ScanReport) {
        let items = report.items
        let safeBytes = items.filter { $0.risk == .safe }.reduce(Int64(0)) { $0 + $1.bytes }
        let cautionBytes = items.filter { $0.risk == .caution }.reduce(Int64(0)) { $0 + $1.bytes }
        let referenceBytes = items.filter { $0.risk == .reference }.reduce(Int64(0)) { $0 + $1.bytes }
        print(
            LF(
                "可安全清理：%@   需确认：%@   仅供了解：%@",
                "Safe to clean: %@   Needs review: %@   Reference only: %@",
                ByteText.string(safeBytes),
                ByteText.string(cautionBytes),
                ByteText.string(referenceBytes)
            )
        )
    }

    private static func printRule(
        _ result: RuleScanResult,
        showAll: Bool,
        showExplanations: Bool
    ) {
        let rule = result.rule
        let badge = result.displayedRisk.compactLabel
        print("")
        print("[\(badge)] \(rule.title)  ·  \(ByteText.string(result.totalBytes))")
        print("  \(rule.pathTemplate)")

        if showExplanations {
            print("  \(L("作用", "What it is")): \(rule.purpose)")
            print(
                "  \(L(rule.isCleanable ? "为什么可以删" : "为什么不要直接删", rule.isCleanable ? "Why it's safe" : "Why not delete")): \(rule.why)"
            )
            print(
                "  \(L(rule.isCleanable ? "清理后" : "如果直接删除", rule.isCleanable ? "After cleaning" : "If deleted")): \(rule.impact)"
            )
            if let advice = rule.advice {
                print(
                    "  \(L(rule.isCleanable ? "提示" : "建议", rule.isCleanable ? "Tip" : "Better option")): \(advice)"
                )
            }
        }

        for issue in result.issues {
            print("  ! \(issue.path): \(issue.message)")
        }

        guard rule.isCleanable, !result.items.isEmpty else { return }

        let visibleItems = showAll ? result.items : Array(result.items.prefix(8))
        for item in visibleItems {
            let suffix = item.isIncomplete ? L("（部分内容未读取）", " (partly unreadable)") : ""
            print("    - \(item.name)  \(ByteText.string(item.bytes))\(suffix)")
            if rule.expandsChildren {
                print("      \(item.displayPath)")
            }
        }

        if !showAll, result.items.count > visibleItems.count {
            let rest = result.items.dropFirst(visibleItems.count)
            let restBytes = rest.reduce(Int64(0)) { $0 + $1.bytes }
            print(
                LF(
                    "    … 还有 %d 项，共 %@；使用 --all 查看全部",
                    "    … %d more items, %@; use --all to see everything",
                    rest.count,
                    ByteText.string(restBytes)
                )
            )
        }
    }

    private static func printUsage() {
        print(
            L(
                """
                明盘 CLI — 只读扫描本机常见缓存与说明路径

                用法：
                  mingpan-cli [--short] [--all] [--lang en|zh-Hans]

                选项：
                  --short    不打印每条路径的作用、原因和影响
                  --all      展开所有缓存子项（默认只显示前 8 项）
                  --lang     输出语言（en 或 zh-Hans；默认跟随系统）
                  --help     显示帮助

                该命令不会删除文件；清理请在明盘 App 中进行。
                """,
                """
                MingDisk CLI — read-only scan of common caches and informative paths

                Usage:
                  mingpan-cli [--short] [--all] [--lang en|zh-Hans]

                Options:
                  --short    Omit the purpose, reason, and impact for each path
                  --all      Expand every cache item (default shows the first 8)
                  --lang     Output language (en or zh-Hans; defaults to your system)
                  --help     Show this help

                This command never deletes files. Use the MingDisk app to clean.
                """
            )
        )
    }

    private static func configureLanguage(arguments: [String]) -> AppLanguage {
        let environmentValue = ProcessInfo.processInfo.environment["MINGDISK_LANG"]
        let argumentValue = languageArgument(from: arguments)
        let fallback = Locale.preferredLanguages.first ?? "en"
        let raw = (argumentValue ?? environmentValue ?? fallback).lowercased()
        let language: AppLanguage = raw.hasPrefix("zh") ? .chinese : .english
        setenv("MINGDISK_LANG", language.rawValue, 1)
        return language
    }

    private static func languageArgument(from arguments: [String]) -> String? {
        for (index, argument) in arguments.enumerated() {
            if argument == "--lang", index + 1 < arguments.count {
                return arguments[index + 1]
            }
            if argument.hasPrefix("--lang=") {
                return String(argument.dropFirst("--lang=".count))
            }
        }
        return nil
    }

    private static func formatTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    private static func writeError(_ text: String) {
        FileHandle.standardError.write(Data(text.utf8))
    }
}
