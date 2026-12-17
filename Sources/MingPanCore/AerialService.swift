import Foundation

public struct AerialAsset: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let englishName: String
    public let category: String
    public let subcategory: String?
    public let previewPath: String?
    public let videoPath: String?
    public let bytes: Int64
    public let isDownloaded: Bool
    public let isCurrent: Bool
    public let includeInShuffle: Bool
    public let downloadedAt: Date?

    public init(
        id: String,
        name: String,
        englishName: String,
        category: String,
        subcategory: String?,
        previewPath: String?,
        videoPath: String?,
        bytes: Int64,
        isDownloaded: Bool,
        isCurrent: Bool,
        includeInShuffle: Bool,
        downloadedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.englishName = englishName
        self.category = category
        self.subcategory = subcategory
        self.previewPath = previewPath
        self.videoPath = videoPath
        self.bytes = bytes
        self.isDownloaded = isDownloaded
        self.isCurrent = isCurrent
        self.includeInShuffle = includeInShuffle
        self.downloadedAt = downloadedAt
    }
}

public struct AerialReport: Sendable, Equatable {
    public let assets: [AerialAsset]
    public let currentAssetID: String?
    public let currentName: String?
    public let isShuffle: Bool
    public let autoDownloadDisabled: Bool
    public let downloadedCount: Int
    public let downloadedBytes: Int64
    public let rootPath: String

    public init(
        assets: [AerialAsset],
        currentAssetID: String?,
        currentName: String?,
        isShuffle: Bool,
        autoDownloadDisabled: Bool,
        downloadedCount: Int,
        downloadedBytes: Int64,
        rootPath: String
    ) {
        self.assets = assets
        self.currentAssetID = currentAssetID
        self.currentName = currentName
        self.isShuffle = isShuffle
        self.autoDownloadDisabled = autoDownloadDisabled
        self.downloadedCount = downloadedCount
        self.downloadedBytes = downloadedBytes
        self.rootPath = rootPath
    }
}

public enum AerialService {
    public static let defaultRoot = URL(
        fileURLWithPath: "/Library/Application Support/com.apple.idleassetsd",
        isDirectory: true
    )
    public static let serviceLabel = "com.apple.idleassetsd"
    public static let guardLabel = "io.github.harithxu87.mingpan.aerialguard"
    public static let guardPlistPath = "/Library/LaunchDaemons/\(guardLabel).plist"
    private static let videoFolder = "Customer/4KSDR240FPS"

    public static func scan(
        root: URL = defaultRoot,
        language: AppLanguage = AppEnvironment.language,
        currentWallpaperURL: URL? = currentWallpaperURL(),
        indexURL: URL? = defaultIndexURL(),
        autoDownloadDisabled: Bool? = nil
    ) -> AerialReport {
        let entriesURL = root.appendingPathComponent("Customer/entries.json")
        guard let data = try? Data(contentsOf: entriesURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawAssets = json["assets"] as? [[String: Any]] else {
            return AerialReport(
                assets: [],
                currentAssetID: nil,
                currentName: nil,
                isShuffle: false,
                autoDownloadDisabled: autoDownloadDisabled ?? isAutoDownloadDisabled(),
                downloadedCount: 0,
                downloadedBytes: 0,
                rootPath: root.path
            )
        }

        let strings = loadStrings(root: root, language: language)
        let categories = categoryNames(root: root, json: json, strings: strings)
        let currentID = currentWallpaperURL?.lastPathComponent
            .replacingOccurrences(of: ".mov", with: "")
        let shuffle = indexURL.map(isShuffleEnabled(indexURL:)) ?? false
        let serviceDisabled = autoDownloadDisabled ?? isAutoDownloadDisabled()
        let manager = FileManager.default
        let videoDirectory = root.appendingPathComponent(videoFolder, isDirectory: true)
        let previewDirectory = root.appendingPathComponent("snapshots", isDirectory: true)

        let assets: [AerialAsset] = rawAssets.compactMap { raw in
            guard let id = raw["id"] as? String else { return nil }
            let nameKey = raw["localizedNameKey"] as? String
            let englishKey = raw["accessibilityLabel"] as? String
            let shotID = raw["shotID"] as? String
            let localized = nameKey.flatMap { strings[$0] }
            let english = englishKey.flatMap { strings[$0] } ?? englishKey
            let videoPath = videoDirectory.appendingPathComponent("\(id).mov").path
            let previewPath = previewDirectory.appendingPathComponent("asset-preview-\(id).jpg").path
            let hasVideo = manager.fileExists(atPath: videoPath)
            let hasPreview = manager.fileExists(atPath: previewPath)
            let videoURL = URL(fileURLWithPath: videoPath)
            let values = try? videoURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey])
            let bytes = hasVideo ? Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0) : 0
            let categoryID = (raw["categories"] as? [String])?.first
            let subcategoryID = (raw["subcategories"] as? [String])?.first
            let category = categoryID.flatMap { categories[$0] } ?? L10nText.other
            let subcategory = subcategoryID.flatMap { categories[$0] }
            return AerialAsset(
                id: id,
                name: localized ?? english ?? shotID ?? id,
                englishName: english ?? shotID ?? id,
                category: category,
                subcategory: subcategory,
                previewPath: hasPreview ? previewPath : nil,
                videoPath: hasVideo ? videoPath : nil,
                bytes: bytes,
                isDownloaded: hasVideo,
                isCurrent: id.caseInsensitiveCompare(currentID ?? "") == .orderedSame,
                includeInShuffle: raw["includeInShuffle"] as? Bool ?? false,
                downloadedAt: hasVideo ? values?.contentModificationDate : nil
            )
        }

        let downloaded = assets.filter(\.isDownloaded)
        let currentName = assets.first(where: \.isCurrent)?.name
        let sorted = assets.sorted { lhs, rhs in
            if lhs.isCurrent != rhs.isCurrent { return lhs.isCurrent }
            if lhs.isDownloaded != rhs.isDownloaded { return lhs.isDownloaded }
            if lhs.bytes != rhs.bytes { return lhs.bytes > rhs.bytes }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        return AerialReport(
            assets: sorted,
            currentAssetID: currentID,
            currentName: currentName,
            isShuffle: shuffle,
            autoDownloadDisabled: serviceDisabled,
            downloadedCount: downloaded.count,
            downloadedBytes: downloaded.reduce(Int64(0)) { $0 + $1.bytes },
            rootPath: root.path
        )
    }

    public static func currentWallpaperURL() -> URL? {
        guard let string = UserDefaults(suiteName: "com.apple.wallpaper")?
            .string(forKey: "SystemWallpaperURL") else {
            return nil
        }
        return URL(string: string)
    }

    public static func defaultIndexURL() -> URL? {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
    }

    public static func isShuffleEnabled(indexURL: URL) -> Bool {
        guard let data = try? Data(contentsOf: indexURL),
              let root = try? PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
              ) else {
            return false
        }
        return containsActiveShuffle(root)
    }

    public static func isAutoDownloadDisabled() -> Bool {
        if FileManager.default.fileExists(atPath: guardPlistPath) {
            return true
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = ["print-disabled", "system"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0,
                  let output = String(data: data, encoding: .utf8) else {
                return false
            }
            return output.contains("\"\(serviceLabel)\" => disabled")
        } catch {
            return false
        }
    }

    /// Disabling installs a small LaunchDaemon guard. A one-shot
    /// `launchctl disable` is cleared by macOS at reboot, which would let
    /// idleassetsd re-download deleted aerial videos. The guard re-applies
    /// disable/bootout at boot and periodically until it is removed.
    public static func autoDownloadCommand(disabled: Bool) -> String {
        if disabled {
            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
              <key>Label</key>
              <string>\(guardLabel)</string>
              <key>ProgramArguments</key>
              <array>
                <string>/bin/sh</string>
                <string>-c</string>
                <string>/bin/launchctl disable system/\(serviceLabel); /bin/launchctl bootout system/\(serviceLabel) 2>/dev/null || true</string>
              </array>
              <key>RunAtLoad</key>
              <true/>
              <key>StartInterval</key>
              <integer>300</integer>
              <key>StandardOutPath</key>
              <string>/dev/null</string>
              <key>StandardErrorPath</key>
              <string>/dev/null</string>
            </dict>
            </plist>
            """
            return """
            /bin/mkdir -p /Library/LaunchDaemons
            /bin/cat > '\(guardPlistPath)' <<'MINGDISK_AERIAL_GUARD'
            \(plist)
            MINGDISK_AERIAL_GUARD
            /usr/sbin/chown root:wheel '\(guardPlistPath)'
            /bin/chmod 644 '\(guardPlistPath)'
            /bin/launchctl bootout system/\(guardLabel) 2>/dev/null || true
            /bin/launchctl bootstrap system '\(guardPlistPath)'
            /bin/launchctl enable system/\(guardLabel) 2>/dev/null || true
            /bin/launchctl kickstart -k system/\(guardLabel)
            /bin/launchctl disable system/\(serviceLabel)
            /bin/launchctl bootout system/\(serviceLabel) 2>/dev/null || true
            """
        }
        return """
        /bin/launchctl bootout system/\(guardLabel) 2>/dev/null || true
        /bin/rm -f '\(guardPlistPath)'
        /bin/launchctl enable system/\(serviceLabel)
        /bin/launchctl kickstart -k system/\(serviceLabel)
        """
    }

    /// Resolves selected asset IDs to downloaded movie paths. Only UUID-named
    /// movies under the known Customer/4KSDR240FPS directory are accepted.
    public static func removalPaths(for ids: [String], root: URL = defaultRoot) -> [String] {
        let directory = root.appendingPathComponent(videoFolder, isDirectory: true)
        return ids.compactMap { id in
            guard UUID(uuidString: id) != nil else { return nil }
            let url = directory.appendingPathComponent("\(id).mov")
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return url.path
        }
    }

    public static func removalShellCommand(paths: [String]) -> String? {
        guard !paths.isEmpty else { return nil }
        let quoted = paths.map(shellQuote).joined(separator: " ")
        return "/bin/rm -f -- \(quoted)"
    }

    public static func adminAppleScript(shellCommand: String) -> String {
        let escaped = shellCommand
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "do shell script \"\(escaped)\" with administrator privileges"
    }

    private static func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func loadStrings(root: URL, language: AppLanguage) -> [String: String] {
        let bundle = root.appendingPathComponent("Customer/TVIdleScreenStrings.bundle")
        let preferred = language == .chinese ? "zh_CN" : "en"
        for code in [preferred, "en"] {
            let url = bundle.appendingPathComponent("\(code).lproj/Localizable.nocache.strings")
            guard let data = try? Data(contentsOf: url),
                  let plist = try? PropertyListSerialization.propertyList(
                    from: data,
                    options: [],
                    format: nil
                  ),
                  let dictionary = plist as? [String: String] else {
                continue
            }
            return dictionary
        }
        return [:]
    }

    private static func categoryNames(
        root: URL,
        json: [String: Any],
        strings: [String: String]
    ) -> [String: String] {
        var result: [String: String] = [:]
        guard let categories = json["categories"] as? [[String: Any]] else { return result }
        for category in categories {
            if let id = category["id"] as? String {
                let key = category["localizedNameKey"] as? String
                if let name = key.flatMap({ strings[$0] }) ?? category["localizedNameKey"] as? String {
                    result[id] = name
                }
            }
            if let subcategories = category["subcategories"] as? [[String: Any]] {
                for subcategory in subcategories {
                    if let id = subcategory["id"] as? String {
                        let key = subcategory["localizedNameKey"] as? String
                        if let name = key.flatMap({ strings[$0] }) ?? subcategory["localizedNameKey"] as? String {
                            result[id] = name
                        }
                    }
                }
            }
        }
        return result
    }

    private static func containsActiveShuffle(_ value: Any) -> Bool {
        if let dictionary = value as? [String: Any] {
            if let shuffle = dictionary["Shuffle"] as? [String: Any],
               let type = shuffle["Type"] as? String,
               type.lowercased() != "off" {
                return true
            }
            return dictionary.values.contains(where: containsActiveShuffle)
        }
        if let array = value as? [Any] {
            return array.contains(where: containsActiveShuffle)
        }
        return false
    }
}

private enum L10nText {
    static let other = "Other"
}
