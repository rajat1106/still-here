#if STILLHERE_SHOTS
import AppKit
import SwiftUI

/// Development-only. Renders the App Store screenshots off-screen so they are
/// reproducible and always match the shipping views. Excluded from the Xcode
/// target; run with `Scripts/make_screenshots.sh`.
@MainActor
enum ScreenshotRenderer {

    /// The Mac App Store's largest accepted screenshot size.
    static let canvas = CGSize(width: 2880, height: 1800)

    enum Layout {
        /// Hangs the popover off a mock menu bar, headline set beside it.
        case menuBar
        /// A settings window floating under a centred headline.
        case window
    }

    struct Shot {
        let name: String
        let caption: String
        let subcaption: String
        let build: () -> AnyView
        var contentWidth: CGFloat = 340
        /// Leave nil to let the view report its own natural height.
        var contentHeight: CGFloat? = nil
        var layout: Layout = .menuBar
        var appearance: NSAppearance.Name = .darkAqua
    }

    static func renderAll(to directory: String, shots: [Shot]) {
        let url = URL(fileURLWithPath: directory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for shot in shots {
            guard let data = render(shot) else {
                NSLog("failed to render \(shot.name)")
                continue
            }
            try? data.write(to: url.appendingPathComponent("\(shot.name).png"))
            print("✓ \(shot.name).png")
        }
    }

    /// The height the shot's content asks for when only its width is fixed.
    private static func naturalHeight(of shot: Shot) -> CGFloat {
        if let fixed = shot.contentHeight { return fixed }
        let probe = NSHostingView(rootView: shot.build().frame(width: shot.contentWidth))
        probe.appearance = NSAppearance(named: shot.appearance)
        probe.layoutSubtreeIfNeeded()
        return probe.fittingSize.height
    }

    private static func render(_ shot: Shot) -> Data? {
        // Measure what the view actually wants to be, so shots are never
        // stretched or clipped — and so the numbers get reported for review.
        let measured = naturalHeight(of: shot)
        print(String(format: "  %@: %.0f×%.0f pt", shot.name, shot.contentWidth, measured))
        let scene = ShotScene(shot: shot, contentHeight: measured)
        let hosting = NSHostingView(rootView: scene)
        hosting.frame = CGRect(origin: .zero, size: CGSize(width: canvas.width / 2,
                                                           height: canvas.height / 2))
        hosting.appearance = NSAppearance(named: shot.appearance)

        // A real window makes materials, vibrancy and shadows resolve the way
        // they do in the shipping app.
        let window = NSWindow(contentRect: hosting.frame,
                              styleMask: [.borderless],
                              backing: .buffered,
                              defer: false)
        window.appearance = NSAppearance(named: shot.appearance)
        window.contentView = hosting
        // Park the window off every display and make it key: AppKit desaturates
        // switches and selection tints in non-key windows, and a marketing shot
        // should show the colours the user actually sees.
        window.setFrameOrigin(NSPoint(x: -60_000, y: -60_000))
        window.makeKeyAndOrderFront(nil)
        hosting.layoutSubtreeIfNeeded()

        // Let SwiftUI settle its layout and any onAppear work before capturing.
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))

        defer { window.orderOut(nil) }
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return nil }
        rep.size = hosting.bounds.size          // 2x backing, points-sized rep
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}

/// The marketing frame. Menu-bar shots hang the real popover off a mock menu
/// bar so the screenshot reads as "this lives up there" without a caption.
private struct ShotScene: View {
    let shot: ScreenshotRenderer.Shot
    let contentHeight: CGFloat

    private var width: CGFloat { ScreenshotRenderer.canvas.width / 2 }
    private var height: CGFloat { ScreenshotRenderer.canvas.height / 2 }

    var body: some View {
        ZStack(alignment: .top) {
            backdrop

            switch shot.layout {
            case .menuBar: menuBarLayout
            case .window: windowLayout
            }
        }
        .frame(width: width, height: height)
        .preferredColorScheme(.dark)
    }

    // MARK: Backdrop

    private var backdrop: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.055, green: 0.075, blue: 0.095),
                         Color(red: 0.028, green: 0.098, blue: 0.078),
                         Color(red: 0.018, green: 0.028, blue: 0.038)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            RadialGradient(colors: [Theme.live.opacity(0.20), .clear],
                           center: .init(x: 0.74, y: 0.22),
                           startRadius: 30, endRadius: 560)
        }
    }

    // MARK: Layouts

    private var menuBarLayout: some View {
        VStack(spacing: 0) {
            MockMenuBar()
            HStack(alignment: .top, spacing: 56) {
                copyBlock(alignment: .leading)
                    .frame(maxWidth: 520, alignment: .leading)
                    .padding(.top, 118)
                Spacer(minLength: 0)
                chrome
                    .scaleEffect(1.32)
                    // Reserve the space the scaled view actually occupies so the
                    // composition stays balanced instead of overlapping.
                    .frame(width: shot.contentWidth * 1.32,
                           height: contentHeight * 1.32)
            }
            .padding(.horizontal, 76)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var windowLayout: some View {
        VStack(spacing: 30) {
            copyBlock(alignment: .center)
                .frame(maxWidth: 800)
                .padding(.top, 56)
            chrome
                .scaleEffect(1.18)
                .frame(width: shot.contentWidth * 1.18,
                       height: contentHeight * 1.18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 60)
    }

    private func copyBlock(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 14) {
            Text(shot.caption)
                .font(.system(size: 50, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .lineSpacing(2)
            Text(shot.subcaption)
                .font(.system(size: 20))
                .foregroundStyle(.white.opacity(0.60))
                .multilineTextAlignment(alignment == .center ? .center : .leading)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var chrome: some View {
        shot.build()
            .frame(width: shot.contentWidth, height: contentHeight)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(red: 0.115, green: 0.125, blue: 0.135))
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.60), radius: 44, y: 20)
    }
}

/// A stand-in menu bar. Nothing here imitates another product — it exists so
/// the screenshot reads as a menu-bar app at a glance.
private struct MockMenuBar: View {
    var body: some View {
        HStack(spacing: 20) {
            Spacer()
            Circle()
                .fill(Theme.live)
                .frame(width: 10, height: 10)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.white.opacity(0.16)))
            Image(systemName: "wifi").font(.system(size: 12.5))
            Image(systemName: "battery.75").font(.system(size: 13))
            Text("2:41 PM").font(.system(size: 12.5, weight: .medium))
        }
        .foregroundStyle(.white.opacity(0.88))
        .padding(.horizontal, 18)
        .frame(height: 30)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.30))
    }
}
#endif
