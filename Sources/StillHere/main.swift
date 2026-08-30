import AppKit

// Still Here runs as an agent: no Dock icon, no menu bar of its own, just the
// status item. `Info.plist` carries `LSUIElement`, and this line keeps the
// SwiftPM build (which has no bundle) behaving the same way.
let application = NSApplication.shared
application.setActivationPolicy(.accessory)

// Top-level code is not implicitly main-actor isolated, but `NSApplication.run`
// has already put us on the main thread, so this is safe to assert.
#if STILLHERE_SHOTS
// Development entry point for regenerating the App Store screenshots.
if let index = CommandLine.arguments.firstIndex(of: "--render-shots"),
   CommandLine.arguments.count > index + 1 {
    let destination = CommandLine.arguments[index + 1]
    MainActor.assumeIsolated { ShotCatalog.run(outputDirectory: destination) }
    exit(0)
}
#endif

MainActor.assumeIsolated {
    let delegate = AppDelegate()
    application.delegate = delegate
    // `NSApplication` holds its delegate weakly.
    objc_setAssociatedObject(application, "StillHereDelegate", delegate, .OBJC_ASSOCIATION_RETAIN)
}
application.run()
