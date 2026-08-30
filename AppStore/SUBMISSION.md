# Getting Still Here into the Mac App Store

Everything in this repo is done except the parts that need your Apple account
and a copy of Xcode. This is that list, in order.

## 0. What you need first

| | |
|---|---|
| Xcode 15 or later | This machine has Command Line Tools only. `xcode-select -p` should point inside `/Applications/Xcode.app` when you are done. |
| Apple Developer Program | $99/yr. Required for any App Store submission. |
| A support URL and a privacy policy URL | Both are mandatory fields. `PRIVACY-POLICY.md` is ready to host. |

## 1. Confirm the bundle identifier

Everything is currently built around:

```
com.rajatharne.stillhere
```

If you want something else, change `BUNDLE_ID` in
`Scripts/generate_xcodeproj.py`, then re-run it. Do not hand-edit the project.

## 2. Register the app

1. In the [Developer portal](https://developer.apple.com/account/resources/identifiers/list),
   register the App ID `com.rajatharne.stillhere` for macOS.
2. In [App Store Connect](https://appstoreconnect.apple.com), create a new
   **macOS** app with that bundle ID and the name from `LISTING.md`.

## 3. Open the project and set your team

```bash
open "Xcode/Still Here.xcodeproj"
```

Select the **Still Here** target → **Signing & Capabilities** → tick
*Automatically manage signing* and pick your team. Xcode will provision the
certificates. The App Sandbox capability is already declared via
`App/StillHere.entitlements`; you should see it listed with no exceptions.

Check that **Product → Destination** is *My Mac*, then ⌘R. The app has no Dock
icon by design — look for the dot in your menu bar.

## 4. Archive and upload

1. **Product → Archive**.
2. In the Organizer: **Distribute App → App Store Connect → Upload**.
3. Let Xcode manage signing.

Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in
`Scripts/generate_xcodeproj.py` and regenerate for every subsequent upload —
App Store Connect rejects a repeated build number.

## 5. Fill in the listing

| Field | Where it comes from |
|---|---|
| Name, subtitle, keywords, description, promo text | `LISTING.md` |
| Screenshots | `screenshots/*.png` — already 2880×1800, the size Apple wants |
| App icon | Comes from the asset catalogue in the build; `../App/marketing-1024.png` if a separate upload is asked for |
| Privacy answers | `PRIVACY.md` — the answer is "No data collected" |
| Notes for Reviewer | The paste block at the top of `REVIEW-NOTES.md` |
| Category | Productivity (primary), Utilities (secondary) |
| Age rating | 4+ |
| Price | See the note at the bottom of `LISTING.md` |

Upload the screenshots in numeric order — `01-hero` first. The first one is the
only one most people ever look at.

## 6. Submit

Read `REVIEW-NOTES.md` before you do. It explains the one judgement call a
reviewer could make against this app, what is already built into the app to
answer it, and exactly what to change if the answer comes back no.

---

## The fallback route: notarized direct distribution

If the store route stalls, the same source ships outside it without changes.

```bash
# Build, then sign with your Developer ID instead of the App Store identity
./Scripts/build_app.sh release
codesign --force --options runtime --timestamp \
  --entitlements App/StillHere-DeveloperID.entitlements \
  --sign "Developer ID Application: YOUR NAME (TEAMID)" \
  "build/Still Here.app"

# Notarize
ditto -c -k --keepParent "build/Still Here.app" build/StillHere.zip
xcrun notarytool submit build/StillHere.zip \
  --apple-id you@example.com --team-id TEAMID --password APP_SPECIFIC_PASSWORD \
  --wait
xcrun stapler staple "build/Still Here.app"
```

Notarization needs a Developer ID certificate, which the same $99 membership
covers. Most apps in this category ship this way.
