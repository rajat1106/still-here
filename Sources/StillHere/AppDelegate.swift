import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var engine: PresenceEngine!
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var licenseWindow: NSWindow?
    private var eventMonitor: Any?
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        engine = PresenceEngine()
        engine.isLicensed = { [weak self] in self?.engine.license.isActive ?? false }
        Notifier.prepare()

        buildStatusItem()
        buildPopover()
        observeEngine()

        NotificationCenter.default.addObserver(
            forName: .stillHereNeedsLicense, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.showLicense() }
        }

        // Re-check quietly in the background; never block launch on the network.
        Task { await engine.license.refreshIfDue() }

        guard engine.license.isActive else {
            showLicense()
            return
        }

        if engine.preferences.hasCompletedOnboarding {
            if engine.preferences.startOnLaunch { engine.start() }
        } else {
            showOnboarding()
        }
    }

    @MainActor
    func showLicense() {
        popover?.performClose(nil)
        if let window = licenseWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = Self.makeWindow(
            title: "Still Here",
            content: LicenseView(license: engine.license, onActivated: { [weak self] in
                self?.finishLicensing()
            }),
            size: NSSize(width: 520, height: 460)
        )
        window.delegate = WindowCloser.shared
        WindowCloser.shared.onClose[ObjectIdentifier(window)] = { [weak self] in
            self?.licenseWindow = nil
        }
        licenseWindow = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private func finishLicensing() {
        licenseWindow?.close()
        licenseWindow = nil
        if !engine.preferences.hasCompletedOnboarding { showOnboarding() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.prepareForTermination()
    }

    /// Menu-bar apps have no dock icon, so there is no window to reopen — but
    /// re-launching from Spotlight should still surface the popover.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if onboardingWindow == nil { togglePopover(nil) }
        return true
    }

    // MARK: Status item

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusItemClicked(_:))
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refreshStatusItem()
    }

    private func observeEngine() {
        engine.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshStatusItem() }
            .store(in: &bag)
    }

    private var lastRenderedIcon: String = ""

    private func refreshStatusItem() {
        guard let button = statusItem?.button else { return }
        let prefs = engine.preferences
        let holding = engine.isHolding

        let signature = "\(holding)-\(engine.verdict.isGreen)-\(prefs.discreetIcon)"
        if signature != lastRenderedIcon {
            button.image = MenuBarDot.image(holding: holding,
                                            verdict: engine.verdict,
                                            discreet: prefs.discreetIcon)
            button.image?.size = NSSize(width: 15, height: 15)
            lastRenderedIcon = signature
        }

        if prefs.showIdleClockInMenuBar {
            button.title = " " + Format.clock(engine.idleSeconds)
            button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        } else if !button.title.isEmpty {
            button.title = ""
        }

        button.toolTip = holding
            ? "Still Here — holding your status"
            : "Still Here — not holding"
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showContextMenu()
        } else {
            togglePopover(sender)
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let toggle = NSMenuItem(title: engine.isRunning ? "Stop holding" : "Stay present",
                                action: #selector(toggleEngine), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)
        menu.addItem(.separator())

        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(title: "Quit Still Here", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func toggleEngine() { engine.toggle() }

    // MARK: Popover

    private func buildPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let root = PresenceView(
            engine: engine,
            onOpenSettings: { [weak self] in self?.showSettings() },
            onQuit: { [weak self] in self?.quit() }
        )
        let controller = NSHostingController(rootView: root)
        // The popover follows the SwiftUI content's own height, so it grows when
        // the permission banner appears and shrinks again when it is resolved.
        controller.sizingOptions = [.preferredContentSize]
        popover.contentViewController = controller
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: Windows

    @objc func showSettings() {
        popover.performClose(nil)
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let window = Self.makeWindow(
            title: "Still Here Settings",
            content: SettingsView(engine: engine),
            size: NSSize(width: 520, height: 560)
        )
        window.delegate = WindowCloser.shared
        WindowCloser.shared.onClose[ObjectIdentifier(window)] = { [weak self] in
            self?.settingsWindow = nil
        }
        settingsWindow = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func showOnboarding() {
        let window = Self.makeWindow(
            title: "Welcome to Still Here",
            content: OnboardingView(engine: engine, onFinish: { [weak self] in
                self?.finishOnboarding()
            }),
            size: NSSize(width: 560, height: 520)
        )
        window.delegate = WindowCloser.shared
        WindowCloser.shared.onClose[ObjectIdentifier(window)] = { [weak self] in
            self?.onboardingWindow = nil
            self?.engine.preferences.hasCompletedOnboarding = true
        }
        onboardingWindow = window
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func finishOnboarding() {
        engine.preferences.hasCompletedOnboarding = true
        onboardingWindow?.close()
        onboardingWindow = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.togglePopover(nil)
        }
    }

    private static func makeWindow<Content: View>(title: String,
                                                  content: Content,
                                                  size: NSSize) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.contentView = NSHostingView(rootView: content)
        window.isReleasedWhenClosed = false
        return window
    }

    @objc private func quit() {
        engine.prepareForTermination()
        NSApp.terminate(nil)
    }
}

/// A single shared window delegate; menu-bar apps keep no window controllers,
/// so this is where "the user closed it" turns back into model state.
final class WindowCloser: NSObject, NSWindowDelegate {
    static let shared = WindowCloser()
    var onClose: [ObjectIdentifier: () -> Void] = [:]

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        onClose.removeValue(forKey: ObjectIdentifier(window))?()
    }
}
