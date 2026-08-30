import SwiftUI

/// The hero. A dot that mirrors the one your team is looking at, wrapped in a
/// ring that fills as your idle clock climbs toward "away".
struct StatusDot: View {
    let verdict: PresenceVerdict
    /// How much of your away budget is spent: 0 just after any input, 1 at the
    /// moment a chat app would flip you to away.
    let progress: Double
    let isHolding: Bool
    /// Set while a session is running but something is holding it back. The dot
    /// goes amber so "paused" never looks like "working".
    var attention: Bool = false
    var diameter: CGFloat = 132

    @State private var breathing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ringWidth: CGFloat { max(3, diameter * 0.045) }
    private var coreDiameter: CGFloat { diameter * (isHolding ? 0.42 : 0.30) }
    private var tint: Color { attention ? Theme.slipping : verdict.color }

    var body: some View {
        ZStack {
            if isHolding {
                Circle()
                    .fill(
                        RadialGradient(colors: [tint.opacity(0.34), tint.opacity(0)],
                                       center: .center,
                                       startRadius: coreDiameter * 0.3,
                                       endRadius: diameter * 0.62)
                    )
                    .frame(width: diameter * 1.35, height: diameter * 1.35)
                    .blur(radius: diameter * 0.06)
            }

            Circle()
                .strokeBorder(Theme.dormant.opacity(0.18), lineWidth: ringWidth)
                .frame(width: diameter, height: diameter)

            // The ring is headroom, not elapsed time: full when you have just
            // moved, draining away as the idle clock climbs. A nearly-full ring
            // reads as "safe" at a glance, which a lone stub never does.
            Circle()
                .trim(from: 0, to: max(0, 1 - min(progress, 1)))
                .stroke(
                    AngularGradient(colors: [tint.opacity(0.55), tint],
                                    center: .center,
                                    startAngle: .degrees(-90),
                                    endAngle: .degrees(270)),
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: diameter, height: diameter)
                .animation(.easeInOut(duration: 0.6), value: progress)

            Circle()
                .fill(
                    LinearGradient(colors: [tint.opacity(isHolding ? 1 : 0.5),
                                            tint.opacity(isHolding ? 0.78 : 0.38)],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .frame(width: coreDiameter, height: coreDiameter)
                .overlay(
                    Circle().strokeBorder(Color.white.opacity(isHolding ? 0.30 : 0.10),
                                          lineWidth: max(1, diameter * 0.008))
                )
                .shadow(color: tint.opacity(isHolding ? 0.55 : 0),
                        radius: diameter * 0.12, y: diameter * 0.02)
                .scaleEffect(breathing && isHolding && !reduceMotion ? 1.055 : 1.0)
                .animation(.easeInOut(duration: 0.36), value: isHolding)
        }
        .frame(width: diameter, height: diameter)
        .onAppear { startBreathing() }
        .onChange(of: isHolding) { _ in startBreathing() }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func startBreathing() {
        guard isHolding, !reduceMotion else {
            breathing = false
            return
        }
        withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
            breathing = true
        }
    }

    private var accessibilityText: String {
        if attention { return "Paused" }
        switch verdict {
        case .active: return "Showing as active"
        case .slipping: return "Still active, close to going away"
        case .away: return "Showing as away"
        }
    }
}

/// The tiny version drawn into the menu bar, as a `View` for previews and as an
/// `NSImage` for `NSStatusItem`.
enum MenuBarDot {
    static func image(holding: Bool, verdict: PresenceVerdict, discreet: Bool) -> NSImage {
        let size = NSSize(width: 15, height: 15)
        let image = NSImage(size: size, flipped: false) { rect in
            let inset: CGFloat = 2.0
            let box = rect.insetBy(dx: inset, dy: inset)
            let path = NSBezierPath(ovalIn: box)

            if discreet {
                // Template mode: a monochrome glyph that adopts the menu bar's
                // own tint, filled when holding and outlined when not.
                NSColor.black.setStroke()
                NSColor.black.setFill()
                if holding { path.fill() } else { path.lineWidth = 1.4; path.stroke() }
                return true
            }

            let color: NSColor
            switch (holding, verdict) {
            case (false, _): color = NSColor(Theme.dormant)
            case (true, .slipping): color = NSColor(Theme.slipping)
            case (true, .away): color = NSColor(Theme.slipping)
            case (true, _): color = NSColor(Theme.live)
            }

            if holding {
                color.setFill()
                path.fill()
            } else {
                color.withAlphaComponent(0.85).setStroke()
                path.lineWidth = 1.5
                path.stroke()
            }
            return true
        }
        image.isTemplate = discreet
        return image
    }
}
