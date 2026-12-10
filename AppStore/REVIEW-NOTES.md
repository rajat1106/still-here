# App Review notes

Paste the **"Notes for Reviewer"** block below into App Store Connect verbatim.
Everything after it is context for you, not for Apple.

No demo account is needed. There is no sign-in, no server, and no paid tier.

---

## Notes for Reviewer (paste this)

```
Still Here keeps macOS registering as "in use" so that a user's presence
indicator in team-chat software does not show them as away while they are
reading, thinking, or briefly away from the keyboard.

HOW TO TEST
1. Launch the app. It is an LSUIElement agent — look for the circular dot
   icon in the menu bar, not in the Dock.
2. Click the dot to open the popover. The "Idle right now" row is a live
   readout of CGEventSource.secondsSinceLastEventType, the system idle clock.
3. To test without granting any permission, open Settings > Presence and
   select "Awake Only". Click "Stay present". The app holds IOPMAssertion
   power assertions only; you can confirm with `pmset -g assertions`.
4. To test the full behaviour, select "Ghost Cursor" and grant Accessibility
   when prompted. Click "Stay present", then leave the Mac untouched for
   longer than the "Step in after" value (30 seconds by default). The idle
   readout will reset to zero and the nudge counter will increment.

APIs USED — all public and documented
• CGEventSource.secondsSinceLastEventType — reads the system idle clock.
• CGEvent(mouseEventSource:) / CGEvent(keyboardEventSource:) posted to
  .cghidEventTap — synthesises the activity. This is why the app requests
  the Accessibility permission.
• IOPMAssertionCreateWithName and IOPMAssertionDeclareUserActivity — the
  power assertions used by the "Awake Only" mode.
• IOPSCopyPowerSourcesInfo — battery level, for the low-battery guardrail.
• CGSessionCopyCurrentDictionary — screen-lock state, so the app stands
  down when the user locks their Mac.
• SMAppService — the optional "Launch at login" setting.
No private APIs, no dynamic code loading, no code downloaded at runtime.

ACCESSIBILITY PERMISSION
The permission is used for exactly one purpose: posting the synthetic input
event described above. The app does not install an event tap, does not read
input, and does not inspect the accessibility tree of any other application.
Two of the three modes require it; the third ("Awake Only") does not, and
the app is fully usable in that mode, so the permission is never forced.
The permission is explained in plain language during onboarding before it
is requested.

PRIVACY
The app's only network use is licence activation and validation against Dodo
Payments (the payment processor). It collects nothing,
transmits nothing, and has no analytics or crash-reporting SDK. The only
persisted data is a per-day count of seconds in UserDefaults, on device.

SANDBOX
The App Store build is fully sandboxed with no temporary exceptions and no
entitlements beyond com.apple.security.app-sandbox.
```

---

## Context for you (do not paste)

### Where the risk is

The one reviewable judgement call is whether App Review accepts the
Accessibility permission being used to synthesise input. Nothing here breaks a
written rule — the APIs are public (2.5.1), nothing is downloaded (2.5.2), and
no data is collected (5.1.1) — but "app that makes you look busy" is a concept
a reviewer can bounce on taste rather than on a citation.

Three things in the build are deliberate hedges against that:

1. **"Awake Only" ships as a first-class mode.** The app is genuinely useful
   with zero permissions, so the permission is an enhancement, not a gate. If a
   reviewer objects to the synthetic-input modes specifically, you can ship the
   Awake Only build rather than losing the listing.
2. **The app never hides what it does.** The idle clock is shown live, the
   nudge count is visible, and the onboarding explains the mechanism before
   asking for anything. There is nothing to characterise as deceptive.
3. **A Developer ID escape hatch is already wired.** `App/StillHere-DeveloperID.entitlements`
   plus `ENABLE_HARDENED_RUNTIME` means the identical source notarises for
   direct distribution if the store route stalls. Most apps in this category
   ship that way already.

### If it is rejected

Ask for the specific guideline. The two likely citations and the answer to each:

- **4.2 Minimum Functionality** — point at the schedule, the guardrails, the
  live idle readout, and the seven-day history. This is not a one-button
  wrapper around `caffeinate`.
- **2.5.1 / Accessibility misuse** — point at the fact that the permission is
  optional, is used for one narrow documented purpose, and that the app neither
  installs an event tap nor reads any other application's UI.

If the synthetic-input modes are refused outright, change the default `style`
in `Preferences.swift` to `.awakeOnly`, remove the other two cases from
`NudgeStyle`, and resubmit. That is a contained change — the engine, the UI and
the guardrails all keep working, because `.awakeOnly` is already a supported
path through them.

### Trademarks

The listing copy deliberately never names another company's product. "Your
status light" and "team chat" do the work without putting someone else's
trademark in your metadata, which is both a rejection risk and a bad look.
