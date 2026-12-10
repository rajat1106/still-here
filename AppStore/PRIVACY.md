# Privacy — answers for App Store Connect

## App Privacy questionnaire

**"Do you or your third-party partners collect data from this app?"**

> **No.**

That is the entire questionnaire. Selecting *No* is accurate and verifiable:

- The only network call in the binary is licence activation and validation
  against Dodo Payments. It sends the licence key and this Mac's name, and
  nothing else. There is no analytics, crash reporting, or third-party SDK.
- There is no analytics, no crash reporter, no attribution SDK, no ad SDK.
- The App Store build is sandboxed with only `com.apple.security.app-sandbox` —
  it holds only the outgoing-connection entitlement that licence checks need.

## What the app stores, and where

Everything lives in `UserDefaults` under `com.rajatharne.stillhere`, on device:

| Key | What it is |
|---|---|
| `dailyHeldSeconds` | A dictionary of `yyyy-MM-dd` → seconds held. Pruned to 30 days. |
| Settings keys | Your preferences: style, timings, guardrails, schedule. |

Deleting the app removes all of it. There is no export, no sync, no backup to
anything you do not control.

## What the app reads from the system

| Read | Why | Is it personal data? |
|---|---|---|
| Seconds since last input event | The entire purpose of the app | No. A single integer with no content — it says *when*, never *what*. |
| Battery percentage and charging state | The low-battery guardrail | No |
| Screen-lock state | To stand down while locked | No |

The app does **not** read keystrokes, screen contents, window titles, the list
of running applications, the clipboard, files, contacts, location, or anything
else.

## Privacy policy

App Store Connect requires a hosted privacy policy URL even when the answer is
"we collect nothing". `PRIVACY-POLICY.md` in this folder is a ready-to-host
version — put it at a stable URL and paste that URL into App Store Connect.
