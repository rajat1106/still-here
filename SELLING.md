# Selling Still Here

Open source, paid download. The source is public; what people buy is a signed,
notarized build and a licence key that activates it.

There is **no backend**. The site is static files, checkout is hosted by Dodo
Payments, and the app calls Dodo's licence endpoints directly. Nothing to
deploy, nothing to run, nothing to keep alive at 3am.

```
buyer → Dodo hosted checkout → Dodo emails the licence key
                                      ↓
      buyer pastes key into the app → POST /licenses/activate → key is bound to that Mac
                                      ↓
          app re-checks weekly → POST /licenses/validate
```

## Why this stops key sharing

Dodo caps a key at **one activation**. The first Mac to activate claims it; any
other Mac gets `LICENSE_KEY_LIMIT_REACHED` and a clear message. Moving to a new
Mac is Settings → **Deactivate this Mac**, which frees the activation.

The app re-validates about once a week. If a key is refunded or revoked, the
copy stops at the next check. If it simply can't reach the server, it keeps
working for **30 days** — paying customers should never be locked out of
software they bought because of a flaky connection or an outage on Dodo's side.

The licence key is stored in the macOS **Keychain**, not in `UserDefaults`,
so another process running as the user can't scrape it off disk.

## Dodo dashboard setup

1. Create the product — one-time payment, price `$15`, and a `$7.50` launch
   discount if you want the announcement bar to be true.
2. **Entitlements → License Keys** → enable for the product.
3. Set **Activations Limit** to `1`. This is the whole anti-sharing scheme;
   don't skip it.
4. Leave expiry unset — the terms promise a lifetime licence.
5. Copy the checkout link and paste it into `web/config.js` as `checkoutUrl`,
   keeping `?quantity=1&redirect_url=https://<your-domain>/thanks/`.

Dodo emails the key automatically. No fulfilment work on your side.

## Before the first sale

These are the things that are **not** done yet:

- [ ] **Apple Developer Program ($99/yr)** — without it the build is ad-hoc
      signed, and Gatekeeper shows buyers a scary warning. Sign with a
      Developer ID certificate and notarize (`Scripts/build_app.sh` assembles
      the bundle; signing and `notarytool` still need to be wired in).
- [ ] Set `notarized: true` in `web/config.js` once that's real. It is `false`
      now so the site doesn't claim something untrue.
- [ ] Publish the `.dmg` as a GitHub release and point `downloadUrl` at it.
- [ ] Put the real product id in `checkoutUrl`.
- [ ] Buy the domain and set `supportEmail` to an address you actually read.
- [ ] Set the same refund policy in the Dodo dashboard that `web/terms.html`
      states: **fix-or-refund if it doesn't work, no change-of-mind refunds**.
      Dodo is merchant of record, so their policy is what actually binds — if
      the two disagree, the terms page is the one that's wrong.

## Testing the licence flow

Flip `Dodo.mode` to `.test` in `Sources/StillHere/Core/Licensing.swift`, create
a test product in the Dodo sandbox, and buy it with a test card. Put it back to
`.live` before shipping.

To clear local state and start over:

```bash
security delete-generic-password -s com.rajatharne.stillhere.license
defaults delete com.rajatharne.stillhere licenseInstanceID
defaults delete com.rajatharne.stillhere licenseEmail
defaults delete com.rajatharne.stillhere licenseLastValidated
```

## Running the site locally

```bash
cd web && python3 -m http.server 4399
```

Deploy by pointing Vercel (or anything that serves static files) at `web/`.
`vercel.json` turns on clean URLs so `/privacy` works without the `.html`.
