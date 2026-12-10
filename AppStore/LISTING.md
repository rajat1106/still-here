# App Store listing copy — Still Here 1.0

Paste these into App Store Connect. Character counts are Apple's hard limits.

---

## App Name (30 max)

```
Still Here
```

**Backup names**, in case `Still Here` is taken:

```
Still Here — Stay Active
Present. Stay Active
Still Here: Presence
```

## Subtitle (30 max)

```
Keep your status light green
```

*29 characters.*

## Promotional Text (170 max, editable without a new build)

```
Your status flips to away the second you stop typing — mid-thought, mid-document, mid-coffee. Still Here keeps your Mac reading as active until you say otherwise.
```

*160 characters.*

## Keywords (100 max, comma separated, no spaces)

```
active,awake,idle,presence,status,jiggler,mouse,caffeine,nosleep,remote,work,timer,menubar,away
```

*94 characters. No competitor trademarks — see REVIEW-NOTES.md for why.*

## Description (4000 max)

```
Your status light is a bad judge of character.

Stop typing for five minutes and it goes yellow. It does not know you are reading a forty-page spec, thinking through a hard problem, on a call on your phone, or refilling your coffee. Everyone who glances at it just sees away — and draws their own conclusion.

Still Here fixes the dot, not you.

────────────────

HOW IT WORKS

Team chat apps decide you are away by reading one number from macOS: how many seconds ago you last touched the keyboard, mouse, or trackpad. Still Here watches that exact number and keeps it near zero while a session is running.

That is the whole idea. No accounts, no background service, no cleverness you have to trust — one number, shown to you live, kept low.

────────────────

THREE WAYS TO HOLD

Ghost Cursor — moves the pointer one pixel and puts it straight back in the same run loop. You will never see it move. The most reliable option.

Phantom Key — taps F15, a key macOS still recognises even though no modern keyboard has one. Nothing can press it by accident, and virtually no software listens for it. Good if you use a drawing tablet or a precision pointer.

Awake Only — no synthetic input at all. Keeps your display and Mac awake using the same power assertions the built-in caffeinate tool uses. Needs no permissions whatsoever.

────────────────

IT KNOWS WHEN TO STOP

Still Here is deliberately hard to leave running by accident.

• It only steps in after you have been genuinely still — 30 seconds by default, adjustable — so it never fights your cursor while you are actually working.
• It stands down the moment you lock your screen.
• It stands down when the battery drops below a floor you set.
• It can sit out entirely whenever the Mac is unplugged.
• Sessions can run for 15 minutes, an hour, or until you stop them.
• A schedule can start it at nine and stop it at five, and leave your Mac alone the rest of the day.

────────────────

IT TELLS YOU THE TRUTH

Most apps in this category ask you to take their word for it. Still Here shows you the same idle clock your chat app is reading, live, in the popover. If a nudge does not land — a stale permission after an update, say — it says so plainly instead of pretending.

────────────────

NOTHING LEAVES YOUR MAC

Still Here goes online once to check your licence, and about once a week after that. No analytics, no crash reporting, no account, nothing else.

• It does not read your keystrokes.
• It does not read your screen.
• It does not know or care which apps you use.
• The only thing it reads is how many seconds ago the last input happened.
• Your history is a per-day second count kept on this Mac, and you can wipe it.

────────────────

DETAILS

• Lives in your menu bar. No Dock icon, no window in your way.
• The menu bar dot mirrors your status, so you can check it without clicking.
• Optional discreet mode for a plain monochrome icon.
• Launch at login, and optionally start holding right away.
• Full Dark Mode and Light Mode.
• Universal — native on Apple silicon and Intel.
• Requires macOS 13 Ventura or later.

Ghost Cursor and Phantom Key ask for the Accessibility permission, because that is what macOS requires to register activity. Awake Only needs nothing at all — you can use Still Here without granting anything.
```

## What's New in This Version (4000 max)

```
The first release of Still Here.

• The dot: a live mirror of what your team's chat app sees, in your menu bar and in the popover.
• Three ways to hold your status — Ghost Cursor, Phantom Key, or power assertions only.
• Guardrails for a locked screen, an unplugged laptop, and a low battery.
• Timed sessions and a working-hours schedule.
• A seven-day record of how long you stayed present, kept on your Mac.
```

## Support URL / Marketing URL

Both are required by App Store Connect. A one-page site is enough:

```
Support URL:    https://<your-domain>/still-here/support
Marketing URL:  https://<your-domain>/still-here
```

## Copyright

```
2026 Rajat Harne
```

## Category

- **Primary:** Productivity
- **Secondary:** Utilities

## Age Rating

4+ — no objectionable content of any kind.

## Pricing

Recommended: **$4.99 one-time**, no subscription, no IAP.

The category is full of $2–3 impulse buys and $30/yr subscriptions. A single
mid-single-digit price reads as "a real tool by someone who is not trying to
rent me a mouse wiggler," which is the whole positioning. A one-time purchase
also means no server, which is what lets the privacy claim be absolute.
