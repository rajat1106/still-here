#if STILLHERE_SHOTS
import SwiftUI
import AppKit

/// The App Store screenshot set. Each entry renders the real shipping view in a
/// fixed state, so the store listing can never drift from the app.
@MainActor
enum ShotCatalog {

    static func run(outputDirectory: String) {
        let shots: [ScreenshotRenderer.Shot] = [hero, away, presence, guardrails, schedule]
        ScreenshotRenderer.renderAll(to: outputDirectory, shots: shots)
    }

    // MARK: Engines in known states

    private static func engine(configure: (Preferences) -> Void = { _ in }) -> PresenceEngine {
        let prefs = Preferences(defaults: UserDefaults(suiteName: "shots-\(UUID().uuidString)")!)
        configure(prefs)
        let engine = PresenceEngine(preferences: prefs,
                                    permissions: PermissionManager(),
                                    conditions: SystemConditions(),
                                    log: ActivityLog(defaults: UserDefaults(suiteName: "shots-log-\(UUID().uuidString)")!))
        engine.log.seedForPreview([7_200, 12_600, 9_900, 15_300, 6_100, 0, 11_640], today: 11_640)
        engine.permissions.forcePreviewState(.granted)
        return engine
    }

    // MARK: Shots

    private static var hero: ScreenshotRenderer.Shot {
        .init(name: "01-hero",
              caption: "Beat the dot.",
              subcaption: "Your status light says away the moment you stop typing. It is wrong, and everyone reads it anyway. Still Here fixes that.",
              build: {
                  let e = engine()
                  e.applyPreviewState(running: true, idle: 18, nudges: 47,
                                      elapsed: 3 * 3600 + 14 * 60, remaining: nil)
                  return AnyView(PresenceView(engine: e, onOpenSettings: {}, onQuit: {}))
              })
    }

    private static var away: ScreenshotRenderer.Shot {
        .init(name: "02-truth",
              caption: "See what your team sees.",
              subcaption: "Still Here reads the same idle clock your chat app reads, and shows it to you live. No guessing whether it worked.",
              build: {
                  let e = engine()
                  e.applyPreviewState(running: false, idle: 412, nudges: 0,
                                      elapsed: 0, remaining: nil)
                  return AnyView(PresenceView(engine: e, onOpenSettings: {}, onQuit: {}))
              })
    }

    private static var presence: ScreenshotRenderer.Shot {
        .init(name: "03-modes",
              caption: "Three ways to stay visible.",
              subcaption: "A one-pixel cursor nudge, a phantom keypress, or pure power assertions that need no permission at all.",
              build: {
                  let e = engine()
                  e.stopTickingForPreview()
                  return AnyView(SettingsView(engine: e))
              },
              contentWidth: 520,
              contentHeight: 560,
              layout: .window)
    }

    private static var guardrails: ScreenshotRenderer.Shot {
        .init(name: "04-guardrails",
              caption: "It knows when to stand down.",
              subcaption: "Locked screen, unplugged laptop, battery running low — Still Here steps back on its own and picks up where it left off.",
              build: {
                  let e = engine()
                  e.applyPreviewState(running: true, idle: 44, nudges: 12,
                                      elapsed: 1500, remaining: 2100,
                                      pause: .batteryLow(percent: 18))
                  return AnyView(PresenceView(engine: e, onOpenSettings: {}, onQuit: {}))
              })
    }

    private static var schedule: ScreenshotRenderer.Shot {
        .init(name: "05-schedule",
              caption: "Clocks in without you.",
              subcaption: "Set your hours once. Still Here starts at nine, stops at five, and leaves your Mac alone in between.",
              build: {
                  let e = engine { prefs in
                      prefs.scheduleEnabled = true
                      prefs.hasCompletedOnboarding = true
                  }
                  e.stopTickingForPreview()
                  return AnyView(SettingsView(engine: e, initialTab: .schedule))
              },
              contentWidth: 520,
              contentHeight: 560,
              layout: .window)
    }
}
#endif
