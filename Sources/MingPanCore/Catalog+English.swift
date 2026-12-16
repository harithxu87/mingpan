import Foundation

private struct EnglishRuleText {
    let title: String
    let purpose: String
    let why: String
    let impact: String
    let advice: String?
}

private let englishRuleText: [String: EnglishRuleText] = [
    "user-caches": EnglishRuleText(
        title: "App Caches",
        purpose: "Temporary data apps keep to load faster: web assets, thumbnails, model indexes, download fragments, and more.",
        why: "Apps can regenerate this data. Cleaning it does not delete documents, photos, chat history, or accounts.",
        impact: "The next launch or page load may be slower, and some offline content will need to be downloaded again. Quitting the related apps before cleaning is recommended.",
        advice: "Larger caches such as pip, JetBrains, and Google are listed separately. This entry only covers caches without a dedicated rule."
    ),
    "user-logs": EnglishRuleText(
        title: "App Logs",
        purpose: "Runtime logs and crash reports written by apps, installers, and system components.",
        why: "Logs are only for troubleshooting, not work files; deleting them does not affect normal app operation.",
        impact: "Historical logs that could help diagnose future problems will be reduced.",
        advice: nil
    ),
    "google-cache": EnglishRuleText(
        title: "Chrome / Google Cache",
        purpose: "Web assets, images, and code cached by Chrome and other Google apps.",
        why: "The cache can be regenerated; bookmarks, passwords, extensions, and sign-in state live elsewhere and are not removed by this cleanup.",
        impact: "Pages load more slowly the first time, and some offline content will need a network connection. Quit Chrome first.",
        advice: "Bookmarks, passwords, and similar user data live in Application Support or the keychain, not in this cache directory."
    ),
    "firefox-cache": EnglishRuleText(
        title: "Firefox Cache",
        purpose: "Web assets, images, and code cached by Firefox.",
        why: "The cache can be regenerated; browsing history, bookmarks, passwords, and extension data live elsewhere.",
        impact: "The first page load will be slower, and offline caches will need to be downloaded again.",
        advice: nil
    ),
    "pip-cache": EnglishRuleText(
        title: "pip Download Cache",
        purpose: "Python packages (wheels / sdists) and HTTP responses cached by pip.",
        why: "Packages can be downloaded again from PyPI; this does not uninstall installed packages or delete virtual environments or project code.",
        impact: "The next package installation or upgrade will need to download again; fully offline installs may fail temporarily.",
        advice: "`pip cache purge` does the same thing."
    ),
    "homebrew-cache": EnglishRuleText(
        title: "Homebrew Download Cache",
        purpose: "Cached bottles and source archives downloaded by Homebrew.",
        why: "Packages can be downloaded again from Homebrew; this does not uninstall software or remove configuration.",
        impact: "The next install or upgrade will download again, depending on your network.",
        advice: "Homebrew's own `brew cleanup` can remove old versions automatically."
    ),
    "jetbrains-cache": EnglishRuleText(
        title: "JetBrains IDE Caches",
        purpose: "Indexes, compilation caches, plugin caches, and update caches used by JetBrains IDEs such as IntelliJ IDEA, PyCharm, and WebStorm.",
        why: "IDE caches can be rebuilt; project source, Git history, and IDE settings live in project directories and Application Support, not in this Caches directory.",
        impact: "Reopening a project will rebuild its indexes and feel slower for a while; some plugin caches will download again.",
        advice: "Quit JetBrains IDEs before cleaning."
    ),
    "playwright-cache": EnglishRuleText(
        title: "Playwright Browsers",
        purpose: "Browser binaries downloaded by Playwright, such as Chromium, Firefox, and WebKit.",
        why: "This can be deleted, but it is not an ordinary speed cache: without these binaries, Playwright cannot find a browser until `npx playwright install` downloads them again.",
        impact: "Playwright tests will be unavailable until the browser binaries (hundreds of MB to a few GB) are downloaded again.",
        advice: "Keep this item if you plan to run Playwright tests soon."
    ),
    "swiftpm-cache": EnglishRuleText(
        title: "SwiftPM Dependency Cache",
        purpose: "Dependency repositories and build artifacts cached by Swift Package Manager.",
        why: "Dependencies can be fetched again and the cache can be rebuilt; project sources and Package.swift are untouched.",
        impact: "Dependency resolution will fetch again and the first build will be slower; offline builds may fail.",
        advice: nil
    ),
    "cocoapods-cache": EnglishRuleText(
        title: "CocoaPods Cache",
        purpose: "Cached Pod sources and specs downloaded by CocoaPods.",
        why: "Pods can be downloaded again; this does not delete a project's Pods directory, Podfile, or installed dependencies.",
        impact: "The next `pod install` will re-download some Pods, which may fail offline.",
        advice: nil
    ),
    "yarn-cache": EnglishRuleText(
        title: "Yarn Package Cache",
        purpose: "npm package tarballs cached by Yarn.",
        why: "Packages can be downloaded again from the registry; project node_modules are untouched.",
        impact: "Installing dependencies will need a network connection again.",
        advice: nil
    ),
    "npm-cache": EnglishRuleText(
        title: "npm Download Cache",
        purpose: "Package metadata and tarballs cached by npm.",
        why: "Packages can be fetched again from the registry; installed node_modules and package.json are untouched.",
        impact: "The next npm install will download again; offline installs may fail.",
        advice: "`npm cache clean --force` does the same thing."
    ),
    "gradle-cache": EnglishRuleText(
        title: "Gradle Dependency Cache",
        purpose: "Dependencies, plugins, and build caches downloaded by Gradle.",
        why: "Dependencies can be downloaded again; project source and Gradle configuration are untouched.",
        impact: "The first build will re-download dependencies and be slower; offline builds may fail.",
        advice: "Keep this item if you rely on offline builds."
    ),
    "xcode-derived-data": EnglishRuleText(
        title: "Xcode DerivedData",
        purpose: "Xcode's intermediate build products, indexes, and logs.",
        why: "Source and project files live elsewhere; these intermediate products are regenerated on the next build.",
        impact: "The first rebuild will be noticeably slower and indexes will be rebuilt.",
        advice: "Close the project in Xcode before cleaning if a build is running."
    ),
    "xcode-device-support": EnglishRuleText(
        title: "iOS DeviceSupport",
        purpose: "System symbols generated when an iPhone or iPad is connected for debugging.",
        why: "The symbols can be generated from the device again; device data and installed apps are not affected.",
        impact: "The first debug session after reconnecting a device will take longer while symbols are prepared.",
        advice: nil
    ),
    "simulator-caches": EnglishRuleText(
        title: "Simulator Runtime Cache",
        purpose: "Runtime caches generated by the iOS Simulator.",
        why: "The cache can be regenerated; apps and data inside simulators live in the Devices directory and are not deleted by this cleanup.",
        impact: "The first simulator launch will be slower.",
        advice: nil
    ),
    "xcode-archives": EnglishRuleText(
        title: "Xcode Archives",
        purpose: "App builds you archived, along with debugging symbol files (dSYMs).",
        why: "If old builds are no longer needed, deleting these archives can free a lot of space; source code and versions already uploaded to App Store Connect are not affected.",
        impact: "You will no longer be able to export builds, debug, or symbolicate crash reports from these old archives.",
        advice: "Confirm that no older release needs to be revisited before deleting."
    ),
    "simulator-devices": EnglishRuleText(
        title: "Simulator Devices & Data",
        purpose: "Device data, installed apps, and local files for each simulator.",
        why: "Deleting the entire directory would erase all simulator app data and is not a normal cache cleanup.",
        impact: "All simulator devices and their local app data will disappear and need to be recreated.",
        advice: "Delete unused simulators in Xcode -> Window -> Devices and Simulators, or run `xcrun simctl delete unavailable`."
    ),
    "docker-disk-image": EnglishRuleText(
        title: "Docker Disk Image",
        purpose: "Docker Desktop's Linux VM disk image, which holds local images, containers, volumes, and build cache.",
        why: "Deleting it directly erases all local Docker data and can prevent Docker Desktop from starting correctly; it is not an ordinary cache file.",
        impact: "All local images, containers, volumes, and build cache will be lost.",
        advice: "Do not delete Docker.raw manually. Use the Pro Docker image analysis to inspect and remove specific images and containers, or use Docker Desktop's cleanup tools."
    ),
    "trash": EnglishRuleText(
        title: "Trash",
        purpose: "Files already deleted elsewhere but not permanently removed.",
        why: "This tool will not empty the Trash for you; it may contain files you deleted by mistake, and emptying it cannot be undone.",
        impact: "The files inside will be permanently deleted.",
        advice: "Open the Trash in Finder, review its contents, and empty it manually."
    ),
    "mobile-backup": EnglishRuleText(
        title: "iPhone / iPad Local Backups",
        purpose: "Local backups of iPhone or iPad created through Finder or iTunes.",
        why: "This may be the only complete backup of a device; iCloud backups do not necessarily contain everything, and deleted backups cannot be recovered.",
        impact: "Local device backups will be permanently lost.",
        advice: "Use Finder to confirm which backup is newest, then delete older backups in device management."
    ),
    "mail-data": EnglishRuleText(
        title: "Mail Data",
        purpose: "The local mailbox database, downloaded messages, and attachments used by Mail.",
        why: "Locally archived messages may exist only on this Mac; removing this data forces a resync from the server, and local archives cannot be recovered.",
        impact: "Local messages, attachments, and mailbox indexes will be lost and may need to be downloaded again.",
        advice: "Delete unwanted messages mailbox by mailbox in Mail, or remove unused accounts."
    ),
    "messages-data": EnglishRuleText(
        title: "Messages Data",
        purpose: "Conversation databases, images, and attachments used by Messages.",
        why: "This contains chat history and media; deleted data cannot be fully restored from Apple's servers.",
        impact: "Chat history and attachments on this Mac will be lost.",
        advice: "Delete conversations and attachments you no longer need in Messages."
    ),
    "downloads": EnglishRuleText(
        title: "Downloads",
        purpose: "Files downloaded to this Mac by browsers and apps.",
        why: "These are your personal files, not a cache; they may include work documents, invoices, installers, and other important items.",
        impact: "Files will be permanently deleted and may not be downloadable again.",
        advice: "Sort by modification date and review items yourself; do not delete the entire folder."
    ),
    "steam-games": EnglishRuleText(
        title: "Steam Game Data",
        purpose: "Game files, some local saves, and Workshop content downloaded by Steam.",
        why: "Deleting these files forces games to download again, and saves stored only locally may be lost.",
        impact: "Games will need to download again, and local saves and Workshop content may be lost.",
        advice: "Uninstall games in the Steam client or use Steam's storage management."
    ),
    "library-caches": EnglishRuleText(
        title: "System-wide App Caches",
        purpose: "System-wide application caches shared by all users.",
        why: "This directory requires administrator rights and may be in use by system services or other users; bulk deletion is outside the scope of normal user cleanup.",
        impact: "Running services may misbehave or require administrator rights to repair.",
        advice: "Let macOS and individual apps manage it; this tool will not clean this directory."
    ),
    "system-library-caches": EnglishRuleText(
        title: "macOS System Caches",
        purpose: "macOS's own system caches.",
        why: "This lives on a protected, read-only system volume; a mistake can break the system, and macOS manages these caches itself.",
        impact: "System stability may be affected, and these files usually cannot be modified directly.",
        advice: "No manual cleanup is needed."
    ),
    "swap": EnglishRuleText(
        title: "Swap & Sleep Image",
        purpose: "macOS virtual-memory swap files and the hibernation image.",
        why: "The kernel manages these dynamically; deleting swap affects running processes and system stability.",
        impact: "The system may misbehave, fail to sleep, or need a restart.",
        advice: "No cleanup is needed; the system shrinks these files automatically as memory pressure drops."
    )
]

extension Catalog {
    public static let english: [CatalogRule] = all.map { rule in
        guard let text = englishRuleText[rule.id] else { return rule }
        return CatalogRule(
            id: rule.id,
            category: rule.category,
            title: text.title,
            pathTemplate: rule.pathTemplate,
            symbolName: rule.symbolName,
            risk: rule.risk,
            isCleanable: rule.isCleanable,
            expandsChildren: rule.expandsChildren,
            purpose: text.purpose,
            why: text.why,
            impact: text.impact,
            advice: text.advice
        )
    }

    public static var current: [CatalogRule] {
        AppEnvironment.isEnglish ? english : all
    }

    public static func rules(for language: AppLanguage) -> [CatalogRule] {
        language == .english ? english : all
    }
}
