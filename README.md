# Still Here

A macOS menu-bar app that keeps your status light green.

Your presence indicator flips to *away* the second you stop typing. It does not
know you are reading a long document, thinking through a hard problem, or
refilling your coffee — and everyone who glances at it draws their own
conclusion. Still Here keeps macOS reading as in-use until you say otherwise.

![The app](AppStore/screenshots/01-hero.png)

## Install

Free and MIT licensed. You build it yourself, which takes under a minute and
means macOS won't treat it as untrusted software from the internet.

You need **macOS 13 or later** and Apple's Command Line Tools. That is not
Xcode — it is about 1 GB of compiler and git, with no IDE. The command that
installs it is confusingly named after Xcode, but Xcode itself is not required
and is never invoked.

Check whether you already have them:

```bash
xcode-select -p
```

If that prints a path, you're set. If it errors:

```bash
xcode-select --install
```

Everything after this is terminal-only. The build runs `swift build`; it never
calls `xcodebuild`.

```bash
git clone https://github.com/rajat1106/still-here.git
cd still-here
./Scripts/build_app.sh
```

Then move it into place:

```bash
open build/
```

Drag **Still Here.app** to your Applications folder and launch it. It lives in
the menu bar — there is no Dock icon.

On first run it asks for **Accessibility** permission. macOS requires that for
any app to register activity, and two of the three modes cannot work without it.
The third, *Awake Only*, needs no permissions at all.

### Updating

```bash
git pull && ./Scripts/build_app.sh
```

macOS ties the Accessibility grant to a build's exact signature, so after
rebuilding you may need to switch Still Here off and on again in **System
Settings → Privacy & Security → Accessibility**. The app detects this and tells
you rather than silently doing nothing. `./Scripts/reset_permission.sh` clears
the stale grant if the toggle alone doesn't fix it.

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

Builds are signed ad-hoc, and an ad-hoc signature's hash changes on every
rebuild. macOS ties the Accessibility grant to that hash, so the old entry stays
visible in System Settings with its switch on while no longer applying to the
new binary. Signing with a paid Developer ID certificate would give a stable
identity across rebuilds and avoid this, which is the one real cost of not
paying Apple.

Regenerate the Xcode project after adding or removing a source file:

```bash
python3 Scripts/generate_xcodeproj.py
```

## If you ever want to ship a binary

Not the plan — this is a build-it-yourself project — but the groundwork exists.
Distributing a download means paying Apple $99/year, because macOS quarantines
anything that arrives from the internet and will refuse to open it unsigned.

`AppStore/` still holds a complete submission kit from when that was the plan:
listing copy, review notes, privacy answers and screenshots. See
[AppStore/SUBMISSION.md](AppStore/SUBMISSION.md).

## Privacy

There is no networking code in this app. It reads how many seconds ago you last
touched an input device, your battery level, and whether your screen is locked.
It stores a per-day second count on your Mac for 30 days. That is everything.

## Licence

MIT — see [LICENSE](LICENSE). Use it, change it, ship your own version.

## Requirements

macOS 13 Ventura or later, Apple silicon or Intel. `build_app.sh` builds for
your own architecture; pass `--universal` if you have full Xcode installed.
