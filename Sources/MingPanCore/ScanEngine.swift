import Foundation

public struct ScanEngine: Sendable {
    public let maxConcurrentRules: Int

    public init(maxConcurrentRules: Int = 4) {
        self.maxConcurrentRules = max(1, maxConcurrentRules)
    }

    private struct IndexedResult: Sendable {
        let index: Int
        let result: RuleScanResult
    }

    public func scan(
        rules: [CatalogRule],
        home: URL,
        progress: @escaping @Sendable (ScanProgress) async -> Void = { _ in },
        ruleFinished: @escaping @Sendable (RuleScanResult) async -> Void = { _ in }
    ) async -> ScanReport {
        let normalizedHome = home.standardizedFileURL
        let normalizedRules = rules
        let ruleRoots = Set(
            normalizedRules.map {
                PathResolver.resolve($0.pathTemplate, home: normalizedHome).path
            }
        )

        await progress(
            ScanProgress(completedRules: 0, totalRules: normalizedRules.count, currentRuleTitle: nil)
        )

        let indexedResults = await withTaskGroup(of: IndexedResult.self) { group -> [IndexedResult] in
            var nextIndex = 0
            var inFlight = 0
            var completed = 0
            var collected: [IndexedResult] = []

            while nextIndex < normalizedRules.count || inFlight > 0 {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }

                while inFlight < maxConcurrentRules && nextIndex < normalizedRules.count {
                    let index = nextIndex
                    let rule = normalizedRules[index]
                    nextIndex += 1
                    inFlight += 1
                    group.addTask {
                        let result = await self.scanRule(
                            rule,
                            home: normalizedHome,
                            allRuleRoots: ruleRoots
                        )
                        return IndexedResult(index: index, result: result)
                    }
                }

                guard let finished = await group.next() else { break }
                inFlight -= 1
                completed += 1
                collected.append(finished)
                await ruleFinished(finished.result)
                await progress(
                    ScanProgress(
                        completedRules: completed,
                        totalRules: normalizedRules.count,
                        currentRuleTitle: finished.result.rule.title
                    )
                )
            }

            return collected
        }

        if !Task.isCancelled {
            await progress(
                ScanProgress(
                    completedRules: normalizedRules.count,
                    totalRules: normalizedRules.count,
                    currentRuleTitle: nil
                )
            )
        }

        let orderedResults = indexedResults
            .sorted { $0.index < $1.index }
            .map { $0.result }

        return ScanReport(
            results: orderedResults,
            totalRules: normalizedRules.count,
            completedAt: Date()
        )
    }

    private func scanRule(
        _ rule: CatalogRule,
        home: URL,
        allRuleRoots: Set<String>
    ) async -> RuleScanResult {
        let fileManager = FileManager.default
        let root = PathResolver.resolve(rule.pathTemplate, home: home)
        var issues: [ScanIssue] = []

        guard fileManager.fileExists(atPath: root.path) else {
            return RuleScanResult(rule: rule, items: [], issues: [])
        }

        guard !Task.isCancelled, !SizeCalculator.isSymbolicLink(url: root) else {
            return RuleScanResult(rule: rule, items: [], issues: [])
        }

        if rule.expandsChildren {
            let children: [URL]
            do {
                children = try fileManager.contentsOfDirectory(
                    at: root,
                    includingPropertiesForKeys: [.isSymbolicLinkKey],
                    options: []
                )
            } catch {
                issues.append(makeIssue(for: root, home: home, error: error))
                return RuleScanResult(rule: rule, items: [], issues: issues)
            }

            var items: [CleanupItem] = []

            for child in children {
                if Task.isCancelled { break }
                if child.lastPathComponent == ".DS_Store" { continue }

                let childPath = child.standardizedFileURL.path
                if allRuleRoots.contains(childPath) { continue }

                let measurement = SizeCalculator.measure(url: child, fileManager: fileManager)
                if measurement.isSymbolicLink { continue }

                if measurement.errorCount > 0 && measurement.fileCount == 0 && measurement.bytes == 0 {
                    issues.append(
                        ScanIssue(
                            path: PathResolver.displayPath(for: child, home: home),
                            message: measurement.permissionDenied
                                ? AppEnvironment.text("没有读取权限。", "No read permission.")
                                : AppEnvironment.text("读取失败，未纳入清理列表。", "Read failed; not included in the cleanup list."),
                            isPermission: measurement.permissionDenied
                        )
                    )
                    continue
                }

                if measurement.bytes == 0 && measurement.fileCount == 0 && measurement.errorCount == 0 {
                    continue
                }

                items.append(
                    makeItem(
                        rule: rule,
                        name: child.lastPathComponent,
                        url: child,
                        home: home,
                        measurement: measurement
                    )
                )
            }

            items.sort {
                if $0.bytes != $1.bytes { return $0.bytes > $1.bytes }
                return $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }

            return RuleScanResult(rule: rule, items: items, issues: issues)
        }

        let measurement = SizeCalculator.measure(url: root, fileManager: fileManager)
        if measurement.isSymbolicLink {
            return RuleScanResult(rule: rule, items: [], issues: [])
        }

        if measurement.errorCount > 0 && measurement.fileCount == 0 && measurement.bytes == 0 {
            issues.append(
                ScanIssue(
                    path: PathResolver.displayPath(for: root, home: home),
                    message: measurement.permissionDenied
                                ? AppEnvironment.text("没有读取权限。", "No read permission.")
                                : AppEnvironment.text("读取失败，未纳入清理列表。", "Read failed; not included in the cleanup list."),
                    isPermission: measurement.permissionDenied
                )
            )
            return RuleScanResult(rule: rule, items: [], issues: issues)
        }

        if measurement.bytes == 0 && measurement.fileCount == 0 && measurement.errorCount == 0 {
            return RuleScanResult(rule: rule, items: [], issues: [])
        }

        if measurement.errorCount > 0 {
            issues.append(
                ScanIssue(
                    path: PathResolver.displayPath(for: root, home: home),
                    message: AppEnvironment.text("部分内容无法读取，显示的大小可能偏小。", "Some content could not be read; the reported size may be too small."),
                    isPermission: measurement.permissionDenied
                )
            )
        }

        let item = makeItem(
            rule: rule,
            name: rule.title,
            url: root,
            home: home,
            measurement: measurement
        )
        return RuleScanResult(rule: rule, items: [item], issues: issues)
    }

    private func makeItem(
        rule: CatalogRule,
        name: String,
        url: URL,
        home: URL,
        measurement: SizeMeasurement
    ) -> CleanupItem {
        let normalizedURL = url.standardizedFileURL
        return CleanupItem(
            id: "\(rule.id)::\(normalizedURL.path)",
            ruleID: rule.id,
            name: name,
            url: normalizedURL,
            displayPath: PathResolver.displayPath(for: normalizedURL, home: home),
            bytes: measurement.bytes,
            fileCount: measurement.fileCount,
            risk: rule.isCleanable ? rule.risk : .reference,
            isIncomplete: measurement.isIncomplete,
            permissionDenied: measurement.permissionDenied
        )
    }

    private func makeIssue(for url: URL, home: URL, error: Error) -> ScanIssue {
        let permissionDenied = SizeCalculator.isPermissionError(error)
        return ScanIssue(
            path: PathResolver.displayPath(for: url, home: home),
            message: permissionDenied
                ? AppEnvironment.text("没有读取权限。", "No read permission.")
                : AppEnvironment.text("读取失败：\(error.localizedDescription)", "Read failed: \(error.localizedDescription)"),
            isPermission: permissionDenied
        )
    }
}
