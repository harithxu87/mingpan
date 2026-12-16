import AppKit
import MingPanCore
import SwiftUI

enum Theme {
    /// A jade green that stays readable in both light and dark appearances.
    static let brand = Color(
        nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(srgbRed: 0.38, green: 0.82, blue: 0.65, alpha: 1)
                : NSColor(srgbRed: 0.055, green: 0.42, blue: 0.325, alpha: 1)
        }
    )

    static let brandDeep = Color(
        nsColor: NSColor(srgbRed: 0.055, green: 0.42, blue: 0.325, alpha: 1)
    )
    static let caution = Color(nsColor: .systemOrange)
    static let reference = Color(nsColor: .systemGray)
    static let recovery = Color(nsColor: .systemBlue)
    static let disk = Color(nsColor: .systemIndigo)
    static let card = Color(nsColor: .controlBackgroundColor)
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let hairline = Color.primary.opacity(0.08)

    static let sidebarWidth: CGFloat = 238

    static func accent(for mode: AppMode) -> Color {
        mode.accent
    }

    static func riskColor(_ risk: RiskLevel) -> Color {
        switch risk {
        case .safe:
            return brand
        case .caution:
            return caution
        case .reference:
            return reference
        }
    }
}

struct CardSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.hairline, lineWidth: 1)
            )
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.16 : 0.045),
                radius: colorScheme == .dark ? 14 : 10,
                x: 0,
                y: 4
            )
    }
}

extension View {
    func cardSurface() -> some View {
        modifier(CardSurface())
    }
}
