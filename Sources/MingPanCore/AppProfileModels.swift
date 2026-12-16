import Foundation

/// Text for one language. The catalog carries both languages so the app can
/// follow the macOS app language without a network lookup.
public struct AppProfileText: Sendable {
    public let name: String
    public let developer: String
    public let summary: String
    public let folderNote: String?
    public let website: URL?

    public init(
        name: String,
        developer: String,
        summary: String,
        folderNote: String? = nil,
        website: URL? = nil
    ) {
        self.name = name
        self.developer = developer
        self.summary = summary
        self.folderNote = folderNote
        self.website = website
    }
}

/// A reviewed description of an application, helper, or developer tool.
public struct AppProfileDefinition: Identifiable, Sendable {
    public let id: String
    public let english: AppProfileText
    public let chinese: AppProfileText
    public let aliases: [String]
    public let bundleIdentifiers: [String]
    public let bundlePrefixes: [String]
    public let ruleIDs: [String]
    public let symbolName: String

    public init(
        id: String,
        english: AppProfileText,
        chinese: AppProfileText,
        aliases: [String] = [],
        bundleIdentifiers: [String] = [],
        bundlePrefixes: [String] = [],
        ruleIDs: [String] = [],
        symbolName: String
    ) {
        self.id = id
        self.english = english
        self.chinese = chinese
        self.aliases = aliases
        self.bundleIdentifiers = bundleIdentifiers
        self.bundlePrefixes = bundlePrefixes
        self.ruleIDs = ruleIDs
        self.symbolName = symbolName
    }

    public func text(for language: AppLanguage) -> AppProfileText {
        language == .english ? english : chinese
    }
}

/// An application found in a standard Applications folder on this Mac.
/// Versions are read from the app bundle, never guessed from a cache name.
public struct InstalledApplication: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let version: String?
    public let build: String?
    public let bundleIdentifier: String
    public let path: String
    public let copyright: String?
    public let category: String?

    public init(
        id: String,
        name: String,
        version: String?,
        build: String?,
        bundleIdentifier: String,
        path: String,
        copyright: String?,
        category: String?
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.build = build
        self.bundleIdentifier = bundleIdentifier
        self.path = path
        self.copyright = copyright
        self.category = category
    }
}

/// Everything the profile window needs. The profile is intentionally
/// read-only: it never changes cleanup rules or selection.
public struct ResolvedAppProfile: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let developer: String
    public let summary: String
    public let folderNote: String
    public let website: URL?
    public let cacheName: String
    public let cachePath: String
    public let installedApps: [InstalledApplication]
    public let isVerified: Bool
    public let symbolName: String

    public init(
        id: String,
        name: String,
        developer: String,
        summary: String,
        folderNote: String,
        website: URL?,
        cacheName: String,
        cachePath: String,
        installedApps: [InstalledApplication],
        isVerified: Bool,
        symbolName: String
    ) {
        self.id = id
        self.name = name
        self.developer = developer
        self.summary = summary
        self.folderNote = folderNote
        self.website = website
        self.cacheName = cacheName
        self.cachePath = cachePath
        self.installedApps = installedApps
        self.isVerified = isVerified
        self.symbolName = symbolName
    }
}
