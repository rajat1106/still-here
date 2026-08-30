import SwiftUI

/// One place for every colour, radius and font in the app, so light mode, dark
/// mode and the menu-bar icon can never drift apart.
enum Theme {

    // MARK: Status colours

    /// The green. This is the whole product, so it gets to be exact.
    static let live = Color(light: Color(red: 0.13, green: 0.74, blue: 0.44),
                            dark: Color(red: 0.22, green: 0.87, blue: 0.55))

    /// Shown while the idle clock is climbing toward the away threshold.
    static let slipping = Color(light: Color(red: 0.87, green: 0.61, blue: 0.16),
                                dark: Color(red: 0.98, green: 0.74, blue: 0.31))

    /// Off, paused, or genuinely away.
    static let dormant = Color(light: Color(red: 0.60, green: 0.61, blue: 0.64),
                               dark: Color(red: 0.45, green: 0.46, blue: 0.50))

    static let alert = Color(light: Color(red: 0.83, green: 0.30, blue: 0.27),
                             dark: Color(red: 0.95, green: 0.42, blue: 0.38))

    // MARK: Surfaces

    static let card = Color(light: Color.black.opacity(0.035),
                            dark: Color.white.opacity(0.055))
    static let cardStroke = Color(light: Color.black.opacity(0.07),
                                  dark: Color.white.opacity(0.08))
    static let hairline = Color(light: Color.black.opacity(0.09),
                                dark: Color.white.opacity(0.11))

    // MARK: Type

    static func numerals(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    static func rounded(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static let corner: CGFloat = 12
}

extension Color {
    /// Resolves per-appearance without needing an asset catalogue, so the
    /// SwiftPM build and the Xcode build look identical.
    init(light: Color, dark: Color) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(isDark ? dark : light)
        })
    }
}

extension PresenceVerdict {
    var color: Color {
        switch self {
        case .active: return Theme.live
        case .slipping: return Theme.slipping
        case .away: return Theme.dormant
        }
    }
}

/// A soft, bordered container used for every grouped block in the app.
struct Panel<Content: View>: View {
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(Theme.cardStroke, lineWidth: 1)
            )
    }
}
