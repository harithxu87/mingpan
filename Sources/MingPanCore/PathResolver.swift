import Foundation

public enum PathResolver {
    /// Expands a catalog path. Only `~` and `~/...` are treated as home-relative.
    public static func resolve(_ template: String, home: URL) -> URL {
        let normalizedHome = home.standardizedFileURL
        if template == "~" {
            return normalizedHome
        }
        if template.hasPrefix("~/") {
            let relative = String(template.dropFirst(2))
            return normalizedHome.appendingPathComponent(relative).standardizedFileURL
        }
        return URL(fileURLWithPath: template).standardizedFileURL
    }

    public static func displayPath(for url: URL, home: URL) -> String {
        let homePath = home.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        if path == homePath { return "~" }
        if path.hasPrefix(homePath + "/") {
            return "~" + path.dropFirst(homePath.count)
        }
        return path
    }

    public static func isDescendant(_ child: URL, of parent: URL) -> Bool {
        let childComponents = child.standardizedFileURL.pathComponents
        let parentComponents = parent.standardizedFileURL.pathComponents
        guard childComponents.count > parentComponents.count else { return false }
        return Array(childComponents.prefix(parentComponents.count)) == parentComponents
    }

    public static func isDirectChild(_ child: URL, of parent: URL) -> Bool {
        let childComponents = child.standardizedFileURL.pathComponents
        let parentComponents = parent.standardizedFileURL.pathComponents
        guard childComponents.count == parentComponents.count + 1 else { return false }
        return Array(childComponents.prefix(parentComponents.count)) == parentComponents
    }

    public static func isSamePath(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.standardizedFileURL.path == rhs.standardizedFileURL.path
    }
}
