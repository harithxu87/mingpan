import Foundation

public enum AppLanguage: String, CaseIterable, Sendable {
    case english = "en"
    case chinese = "zh-Hans"

    public var displayName: String {
        switch self {
        case .english:
            return "English"
        case .chinese:
            return "简体中文"
        }
    }
}

public enum AppEnvironment {
    /// The app follows the macOS app language (including the per-app language
    /// setting). `MINGDISK_LANG` is a development / CLI override, for example
    /// `MINGDISK_LANG=en swift run mingpan-cli`.
    public static var language: AppLanguage {
        if let override = ProcessInfo.processInfo.environment["MINGDISK_LANG"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
           !override.isEmpty {
            if override.hasPrefix("zh") { return .chinese }
            if override.hasPrefix("en") { return .english }
        }

        let preferred = Bundle.main.preferredLocalizations.first?.lowercased() ?? "en"
        return preferred.hasPrefix("zh") ? .chinese : .english
    }

    public static var isEnglish: Bool {
        language == .english
    }

    public static func text(_ chinese: String, _ english: String) -> String {
        isEnglish ? english : chinese
    }
}
