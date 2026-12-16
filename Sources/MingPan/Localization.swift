import Foundation

/// UI string lookup. The source strings are the Chinese defaults; English
/// translations live in `Resources/en.lproj/Localizable.strings`. If a
/// translation is missing, the Chinese source string is used.
enum L10n {
    static func string(_ key: String) -> String {
        NSLocalizedString(key, tableName: nil, bundle: .main, value: key, comment: "")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        let format = NSLocalizedString(key, tableName: nil, bundle: .main, value: key, comment: "")
        return String(format: format, locale: Locale.current, arguments: arguments)
    }
}
