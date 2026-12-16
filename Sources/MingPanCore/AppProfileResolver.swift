import Foundation

public enum AppProfileResolver {
    public static func definition(forRuleID ruleID: String) -> AppProfileDefinition? {
        AppProfileCatalog.all.first { $0.ruleIDs.contains(ruleID) }
    }

    public static func definition(forCacheName cacheName: String) -> AppProfileDefinition? {
        let normalized = normalizeName(cacheName)
        if let aliasMatch = AppProfileCatalog.all.first(where: { definition in
            definition.aliases.contains { normalizeName($0) == normalized }
        }) {
            return aliasMatch
        }

        let lower = cacheName.lowercased()
        return AppProfileCatalog.all.first { definition in
            if definition.bundleIdentifiers.contains(where: { bundle in
                lower == bundle.lowercased() || lower.hasPrefix(bundle.lowercased() + ".")
            }) {
                return true
            }
            return definition.bundlePrefixes.contains { prefix in
                lower.hasPrefix(prefix.lowercased())
            }
        }
    }

    public static func resolve(
        cacheName: String,
        cachePath: String,
        rule: CatalogRule? = nil,
        language: AppLanguage = AppEnvironment.language,
        installedApps: [InstalledApplication]? = nil
    ) -> ResolvedAppProfile {
        let apps = installedApps ?? InstalledAppsIndex.shared.all()
        let definition = rule.flatMap { Self.definition(forRuleID: $0.id) }
            ?? Self.definition(forCacheName: cacheName)

        if let definition {
            let text = definition.text(for: language)
            let matchingApps = installedApplications(for: definition, in: apps)
            let note = text.folderNote ?? defaultFolderNote(
                appName: text.name,
                cacheName: cacheName,
                cachePath: cachePath,
                language: language
            )
            return ResolvedAppProfile(
                id: "\(definition.id)::\(cachePath)",
                name: text.name,
                developer: text.developer,
                summary: text.summary,
                folderNote: note,
                website: text.website,
                cacheName: cacheName,
                cachePath: cachePath,
                installedApps: matchingApps,
                isVerified: true,
                symbolName: definition.symbolName
            )
        }

        if let app = installedApplication(matching: cacheName, in: apps) {
            let note = defaultFolderNote(
                appName: app.name,
                cacheName: cacheName,
                cachePath: cachePath,
                language: language
            )
            return ResolvedAppProfile(
                id: "installed::\(app.bundleIdentifier)::\(cachePath)",
                name: app.name,
                developer: app.copyright?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                    ?? AppEnvironment.text("未验证", "Not verified", language: language),
                summary: AppEnvironment.text(
                    "明盘还没有为这个应用收录经过审核的简介。下面的名称、发布者信息和版本来自这台 Mac 上已安装应用的元数据。",
                    "MingDisk does not have a reviewed profile for this app yet. The name, publisher information, and version shown here come from the app bundle installed on this Mac.",
                    language: language
                ),
                folderNote: note,
                website: nil,
                cacheName: cacheName,
                cachePath: cachePath,
                installedApps: [app],
                isVerified: false,
                symbolName: "app"
            )
        }

        return ResolvedAppProfile(
            id: "unknown::\(cachePath)",
            name: cacheName,
            developer: AppEnvironment.text("未验证", "Not verified", language: language),
            summary: AppEnvironment.text(
                "明盘无法把这个缓存目录对应到已收录的应用或已安装的应用。它可能属于辅助进程、已卸载的应用或构建工具；仅凭目录名称无法确认发布者和版本。",
                "MingDisk could not match this cache folder to a reviewed app or an installed application. It may belong to a helper process, an uninstalled app, or a build tool. The folder name alone is not enough to verify its publisher or version.",
                language: language
            ),
            folderNote: AppEnvironment.text(
                "删除前请结合卡片说明和完整路径判断。缓存通常可以重新生成，但目录里也可能有你仍然需要的数据。",
                "Review the card explanation and the full path before deleting this folder. A cache can usually be regenerated, but it can also contain data you still need.",
                language: language
            ),
            website: nil,
            cacheName: cacheName,
            cachePath: cachePath,
            installedApps: [],
            isVerified: false,
            symbolName: "questionmark.folder"
        )
    }

    public static func installedApplications(
        for definition: AppProfileDefinition,
        in apps: [InstalledApplication]
    ) -> [InstalledApplication] {
        let exactIDs = Set(definition.bundleIdentifiers.map { $0.lowercased() })
        let prefixes = definition.bundlePrefixes.map { $0.lowercased() }
        return apps.filter { app in
            let bundle = app.bundleIdentifier.lowercased()
            if exactIDs.contains(bundle) { return true }
            return prefixes.contains { bundle.hasPrefix($0) }
        }
    }

    private static func installedApplication(
        matching cacheName: String,
        in apps: [InstalledApplication]
    ) -> InstalledApplication? {
        let lower = cacheName.lowercased()
        var bundleCandidates = [lower]
        if lower.hasSuffix(".shipit") {
            bundleCandidates.append(String(lower.dropLast(".shipit".count)))
        }
        if lower.hasSuffix(".bundlemigration") {
            bundleCandidates.append(String(lower.dropLast(".bundlemigration".count)))
        }
        if lower.hasSuffix(".app") {
            bundleCandidates.append(String(lower.dropLast(".app".count)))
        }

        if let bundleMatch = apps.first(where: { app in
            bundleCandidates.contains(app.bundleIdentifier.lowercased())
        }) {
            return bundleMatch
        }

        let normalized = normalizeName(cacheName)
        return apps.first { normalizeName($0.name) == normalized }
    }

    private static func defaultFolderNote(
        appName: String,
        cacheName: String,
        cachePath: String,
        language: AppLanguage
    ) -> String {
        let lowerPath = cachePath.lowercased()
        let note: String
        if lowerPath.contains("/library/logs/") || lowerPath.contains("/logs/") {
            note = AppEnvironment.text(
                "这个目录是 \(appName) 或其辅助组件使用的日志目录，保存诊断日志，而不是用户文档。",
                "This is a log folder used by \(appName) or one of its helper components. It stores diagnostic logs, not user documents.",
                language: language
            )
        } else if lowerPath.contains("/library/caches/") || lowerPath.contains("/caches/") {
            note = AppEnvironment.text(
                "这个目录是 \(appName) 或其辅助组件使用的缓存目录，应用通常可以重新生成它。",
                "This is a cache folder used by \(appName) or one of its helper components. The app can normally regenerate it.",
                language: language
            )
        } else if lowerPath.contains("/library/developer/") {
            note = AppEnvironment.text(
                "这个目录是 \(appName) 使用的开发者数据目录。",
                "This is a developer data folder used by \(appName).",
                language: language
            )
        } else if lowerPath.contains("/library/containers/") || lowerPath.contains("/application support/") {
            note = AppEnvironment.text(
                "这个目录保存 \(appName) 的应用数据，可能混合了缓存、设置和其他本地数据。",
                "This folder stores application data for \(appName) and may mix caches, settings, and other local data.",
                language: language
            )
        } else {
            note = AppEnvironment.text(
                "这个路径与 \(appName) 相关。",
                "This path is associated with \(appName).",
                language: language
            )
        }

        let lowerName = cacheName.lowercased()
        if lowerName.hasSuffix("shipit") {
            return note + " " + AppEnvironment.text(
                "名称中的 ShipIt 是 Squirrel 自动更新器的下载缓存标识，不是独立应用。",
                "The ShipIt suffix is the Squirrel auto-updater's download cache, not a standalone app.",
                language: language
            )
        }
        if lowerName.hasSuffix("bundlemigration") {
            return note + " " + AppEnvironment.text(
                "名称中的 BundleMigration 是应用包迁移或更新时产生的缓存标识。",
                "The BundleMigration suffix is a cache created while the app bundle was migrated or updated.",
                language: language
            )
        }
        if lowerName.contains(".helper") || lowerName.hasSuffix("helper") {
            return note + " " + AppEnvironment.text(
                "这个名称属于应用的辅助组件。",
                "This name belongs to a helper component of the app.",
                language: language
            )
        }
        return note
    }

    private static func normalizeName(_ value: String) -> String {
        value
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{3000}", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: ".app", with: "")
    }
}

// MARK: - Installed app metadata

public final class InstalledAppsIndex: @unchecked Sendable {
    public static let shared = InstalledAppsIndex()

    private var cached: [InstalledApplication]?
    private let lock = NSLock()

    private init() {}

    public func warmUp() {
        _ = all()
    }

    public func all() -> [InstalledApplication] {
        lock.lock()
        if let cached {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let scanned = Self.scanInstalledApplications()

        lock.lock()
        if let cached {
            lock.unlock()
            return cached
        }
        cached = scanned
        lock.unlock()
        return scanned
    }

    private static func scanInstalledApplications() -> [InstalledApplication] {
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        let roots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            home.appendingPathComponent("Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true)
        ]

        var apps: [InstalledApplication] = []
        var seenPaths = Set<String>()

        for root in roots where fileManager.fileExists(atPath: root.path) {
            let options: FileManager.DirectoryEnumerationOptions = [
                .skipsHiddenFiles,
                .skipsPackageDescendants
            ]
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                options: options
            ) else {
                continue
            }

            for case let url as URL in enumerator {
                guard url.pathExtension.lowercased() == "app" else { continue }
                let standardized = url.standardizedFileURL
                guard seenPaths.insert(standardized.path).inserted else { continue }
                guard let app = Self.loadApplication(at: standardized) else { continue }
                apps.append(app)
            }
        }

        return apps.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            if order == .orderedSame {
                return $0.path < $1.path
            }
            return order == .orderedAscending
        }
    }

    private static func loadApplication(at appURL: URL) -> InstalledApplication? {
        let infoURL = appURL
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Info.plist")
        guard let data = try? Data(contentsOf: infoURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let info = plist as? [String: Any],
              let bundleIdentifier = info["CFBundleIdentifier"] as? String,
              !bundleIdentifier.isEmpty
        else {
            return nil
        }

        let fallbackName = appURL.deletingPathExtension().lastPathComponent
        let name = (info["CFBundleDisplayName"] as? String)
            .flatMap { $0.nilIfEmpty }
            ?? (info["CFBundleName"] as? String).flatMap { $0.nilIfEmpty }
            ?? fallbackName
        let version = stringValue(info["CFBundleShortVersionString"])
            ?? stringValue(info["CFBundleVersion"])
        let build = stringValue(info["CFBundleVersion"])
        let copyright = (info["NSHumanReadableCopyright"] as? String)?.nilIfEmpty
        let category = (info["LSApplicationCategoryType"] as? String)?.nilIfEmpty

        return InstalledApplication(
            id: appURL.path,
            name: name,
            version: version,
            build: build,
            bundleIdentifier: bundleIdentifier,
            path: appURL.path,
            copyright: copyright,
            category: category
        )
    }

    private static func stringValue(_ value: Any?) -> String? {
        if let string = value as? String, let value = string.nilIfEmpty {
            return value
        }
        if let number = value as? NSNumber {
            return number.stringValue
        }
        return nil
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}

private extension AppEnvironment {
    static func text(_ chinese: String, _ english: String, language: AppLanguage) -> String {
        language == .english ? english : chinese
    }
}
