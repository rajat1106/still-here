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

Fees are **4% + 40c** per transaction (another +1.5% on non-US cards). On a
$7.50 sale that's about 9%, on $15 about 5% — worth knowing before you settle
on the launch price. Refunds cost $1 each, disputes $30. No monthly fee.

### 1. Sign up and switch to test mode

Sign up at `app.dodopayments.com`. There is one dashboard with a **Live Mode**
toggle in the sidebar — turn it **off** and build everything in test first.

### 2. Create the licence-key entitlement *first*

Licence keys are a reusable entitlement, not a checkbox on the product, so this
comes before the product.

**Entitlements → +  → License Keys**

| Field | Set it to |
|---|---|
| Name | `Still Here — single Mac` |
| Fulfillment Mode | **Automatic** |
| **Activations Limit** | **`1`** |
| License Length | **No expiration** |
| Activation Message | see below |

**Activations Limit = 1 is the entire anti-sharing scheme.** If you leave it
Unlimited, one key unlocks every Mac it's pasted into and the whole thing is
pointless.

**License Length must be No expiration** or you'll be breaking the "lifetime
licence" promise the pricing page makes.

The Activation Message goes out in the delivery email (2,500 chars max):

> Paste this key into Still Here when it asks. It activates one Mac. Moving to
> a new one? Open Settings and choose "Deactivate this Mac" first — that frees
> the key. Lost the old machine? Email me and I'll free it for you.

Click **Create Entitlement**.

### 3. Create the product

**Products → new product.** Pricing model is fixed at creation and can't be
changed later.

- **Pricing Type: One Time**
- Product Name, Description, image (PNG/JPG/WebP, under 3 MB)
- **Tax Category** — required
- **Price** — `15` USD, with **Discount Applicable** set to `50` for the launch
- **Entitlements** section → attach the License Key entitlement from step 2

### 4. Wire up the checkout link

```
https://checkout.dodopayments.com/buy/<product_id>?quantity=1&redirect_url=https://<your-domain>/thanks/
```

`redirect_url` is **required** — the link fails without it. Dodo appends
`payment_id`, `status`, `email` and **`license_key`** to it, which is why
`web/thanks/` shows the key on screen instead of making people dig through
their inbox. Keep the path ending in `/thanks/`.

Paste the finished URL into `web/config.js` as `checkoutUrl`.

### 5. Test the whole flow

Buy it with a Dodo test card — `4242 4242 4242 4242`, expiry `06/32`, CVV `123`.
Check that the thanks page shows a key, then flip `Dodo.mode` to `.test` in
`Sources/StillHere/Core/Licensing.swift` and activate the app with it. Try
activating a second time to confirm you get the "already in use" message.
Put `Dodo.mode` back to `.live` before shipping.

### 6. Verification, before any real money moves

Live payments need the forms in **Verification** approved: Product Information →
Identity (KYC, government ID + selfie via Persona) → Bank. Pick **Individual**
unless you have a registered company, which adds a KYB step.

**Typical verification time is 1–3 business days**, so start it early.

The Product Information form wants a **live website**, so the site has to be
deployed first. Dodo checks it shows all of:

- [x] Pricing — on the home page
- [x] Terms of Service — `/terms`
- [x] Privacy Policy — `/privacy`
- [x] Refund and Cancellation Policy — `/terms#refunds`, linked in every footer
- [x] A contact route — the support email, linked throughout

All five already exist. Set `supportEmail` in `web/config.js` to an address you
actually read before submitting, because they will use it.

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
