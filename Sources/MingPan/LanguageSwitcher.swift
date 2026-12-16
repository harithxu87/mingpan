import AppKit
import Foundation
import MingPanCore
import SwiftUI

enum LanguagePreference: String, CaseIterable, Identifiable {
    case system
    case chinese
    case english

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            return L10n.string("跟随系统")
        case .chinese:
            return AppLanguage.chinese.displayName
        case .english:
            return AppLanguage.english.displayName
        }
    }
}

@MainActor
enum LanguageManager {
    private static let appleLanguagesKey = "AppleLanguages"

    static var currentLanguage: AppLanguage {
        let preferred = Bundle.main.preferredLocalizations.first?.lowercased() ?? "en"
        return preferred.hasPrefix("zh") ? .chinese : .english
    }

    /// The app's own AppleLanguages value is the same per-app preference that
    /// System Settings writes. Reading the persistent app domain keeps the
    /// global system language from being mistaken for an app override.
    static var preference: LanguagePreference {
        let domain = Bundle.main.bundleIdentifier ?? "io.github.harithxu87.mingpan"
        guard let languages = UserDefaults.standard
            .persistentDomain(forName: domain)?[appleLanguagesKey] as? [String],
            let first = languages.first?.lowercased()
        else {
            return .system
        }
        if first.hasPrefix("zh") { return .chinese }
        if first.hasPrefix("en") { return .english }
        return .system
    }

    static func apply(_ preference: LanguagePreference) {
        let defaults = UserDefaults.standard
        // Remove the old in-app-only key from earlier builds.
        defaults.removeObject(forKey: "MingDisk.languagePreference")

        switch preference {
        case .system:
            defaults.removeObject(forKey: appleLanguagesKey)
        case .chinese:
            defaults.set(["zh-Hans"], forKey: appleLanguagesKey)
        case .english:
            defaults.set(["en"], forKey: appleLanguagesKey)
        }

        // The new process must be able to read the preference immediately.
        defaults.synchronize()
        relaunch()
    }

    private static func relaunch() {
        let appURL = Bundle.main.bundleURL
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.createsNewApplicationInstance = true
        var environment = ProcessInfo.processInfo.environment
        environment.removeValue(forKey: "MINGDISK_LANG")
        configuration.environment = environment

        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
            DispatchQueue.main.async {
                if error == nil {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
    }
}
