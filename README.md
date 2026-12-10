# Still Here

A macOS menu-bar app that keeps your status light green.

Your presence indicator flips to *away* the second you stop typing. It does not
know you are reading a long document, thinking through a hard problem, or
refilling your coffee — and everyone who glances at it draws their own
conclusion. Still Here keeps macOS reading as in-use until you say otherwise.

![The app](AppStore/screenshots/01-hero.png)

## How it works

Team chat software decides you are away by reading one number from macOS: how
many seconds ago the last keyboard, mouse, or trackpad event happened
(`CGEventSource.secondsSinceLastEventType`). Still Here watches that exact
number and keeps it near zero while a session runs.

There are three ways it can do that:

| Mode | What it does | Needs Accessibility |
|---|---|---|
| **Ghost Cursor** | Moves the pointer one pixel and returns it in the same run loop | Yes |
| **Phantom Key** | Taps F15 — a keycode macOS reserves but no modern keyboard has | Yes |
| **Awake Only** | `IOPMAssertion` power assertions only — no synthetic input | No |

Both synthetic modes are verified working: on an idle Mac, Ghost Cursor took the
idle clock from 65.1s to 0.29s and put the cursor back on the exact same pixel;
Phantom Key took it from 38.2s to 0.29s.

The engine only steps in **after** you have been genuinely still (30s by
default), so it never fights your cursor while you are actually working.

## Layout

```
Sources/StillHere/
  Core/           The engine. No UIKit/SwiftUI in here.
    PresenceEngine.swift    The run loop and every decision it makes
    IdleMonitor.swift       Reads the number chat apps read
    InputNudger.swift       Synthesises the smallest possible activity
    PowerAssertions.swift   IOKit sleep prevention
    PermissionManager.swift Accessibility, plus empirical verification
    SystemConditions.swift  Screen lock, battery
    ScheduleEvaluator.swift Working-hours windows, including overnight
    ActivityLog.swift       30-day local history
  UI/             SwiftUI, hosted in AppKit windows
  Debug/          Screenshot tooling. Compiled only under STILLHERE_SHOTS.
App/              Info.plists, entitlements, icon, asset catalogue
Xcode/            Generated project — archive from here, never hand-edit
AppStore/         Listing copy, review notes, privacy answers, screenshots
Scripts/          Build, icon, screenshots, project generation
```

## Building

Development loop — fast, no Xcode required:

```bash
./Scripts/build_app.sh
open "build/Still Here.app"
```

This builds for your own architecture and signs ad-hoc — fine for testing, not
for distribution. Pass `--universal` if you have full Xcode installed; the
App Store build produced from `Xcode/` is universal regardless.

Regenerate the App Store screenshots from the real views:

```bash
./Scripts/make_screenshots.sh
```

Regenerate the icon:

```bash
./Scripts/make_icon.sh
```

If the app keeps asking for Accessibility after a rebuild, clear the stale grant
and let it prompt again:

```bash
./Scripts/reset_permission.sh
```

Development builds are signed ad-hoc, and an ad-hoc signature's hash changes on
every rebuild. macOS ties the Accessibility grant to that hash, so the old entry
stays visible in System Settings with its switch on while no longer applying to
the new binary. Shipping builds carry a stable Developer ID or App Store
identity, so this only affects local development.

Regenerate the Xcode project after adding or removing a source file:

```bash
python3 Scripts/generate_xcodeproj.py
```

## Shipping

See [AppStore/SUBMISSION.md](AppStore/SUBMISSION.md). The short version: install
Xcode, open `Xcode/Still Here.xcodeproj`, set your team, Archive, upload. The
listing copy, review notes and privacy answers are all written and sitting in
`AppStore/`.

Read [AppStore/REVIEW-NOTES.md](AppStore/REVIEW-NOTES.md) before submitting — it
covers the one judgement call a reviewer could make against this app and what
is already built in to answer it.

## Privacy

The only thing this app ever sends is your licence key, once when you activate
and roughly once a week after that, to Dodo Payments' licence endpoint. There is
no analytics, no crash reporting, no account, and no telemetry of any kind.

Apart from that, it reads how many seconds ago you last
touched an input device, your battery level, and whether your screen is locked.
It stores a per-day second count on your Mac for 30 days. That is everything.

## Requirements

macOS 13 Ventura or later. The shipping build is universal (Apple silicon and Intel).
