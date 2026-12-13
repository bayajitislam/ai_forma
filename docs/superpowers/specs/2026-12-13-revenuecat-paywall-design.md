# In-app subscriptions with RevenueCat (custom paywall)

## Why

Apple rejected the app under guideline 2.1, because premium could not be bought
in the app, and under 2.2, because of the tester / "in-app purchases are coming
soon" screens. Public launch needs users to buy, restore and keep premium inside
the app. Premium for closed-test users ends on 2026-12-18 and will not be
extended, so after that date this flow is the only way to get premium.

## Goals

- Users can buy **Monthly** or **Annual** premium in the app, on iOS and Android.
- Users can **restore** an earlier purchase.
- A purchase or restore is confirmed by the backend within seconds, even when
  RevenueCat sends no webhook.
- Premium access is decided by the **backend** (`is_paid`, `GET /api/billing/status/`).
  The app never unlocks content from the store's answer alone.
- Every upgrade prompt in the app leads to this one subscription screen.
- The screen carries what Apple checks under 3.1.2: plan name, length and price,
  the auto-renew disclosure, a restore button, and working Terms and Privacy links.
- All tester and "coming soon" wording is gone (2.2).

## Non-goals

- Showing the backend's locked preview of the second-scan analysis
  (`progress_analysis_preview`), and handling the API's 402 `paywall_required`
  error. Both are noted as follow-ups.
- Changing when the app shows the paywall. The app's current gates stay as they
  are, by the user's decision: the weekly scan card and the dashboard's `weekly`
  case still send users who aren't `isPaid` to the paywall, even on Scan 2 day.
- Creating store products, the iOS app in RevenueCat, or dashboard changes. Those
  are the client's (see Dependencies).
- Free trials, introductory offers, promo codes, a lifetime plan.
- Backend changes other than the sync endpoint below. The backend contract is
  `docs/revenuecat-mobile-integration.md` in `aiforma-backend`.

## Anti-goals

- The app must never show premium as active when the backend says it isn't, or
  the reverse, for longer than the confirmation wait below.
- A cancelled purchase must not show an error.
- A store or network failure must never change the user's access.

## Constraints

- Flutter app (`ai_forma`), GetX for state and routing, Dio + dartz `Either` for
  API calls (follow `CheckInRepository`), `AppSnackbar` for messages. iOS 15+.
- RevenueCat SDK: `purchases_flutter` (latest stable that supports iOS 15).
- RevenueCat project `proj58e4c749`. Entitlement `AI-Forma Pro` (the backend treats
  it as `premium`). Offering `default`, packages `$rc_monthly`, `$rc_annual` and
  `$rc_lifetime`.
- App user ID contract: after login, `Purchases.logIn("<user.id>")` with the id from
  `GET /api/auth/me/`. On logout or account deletion, `Purchases.logOut()`.
- Public SDK keys (safe to ship in the app):
  - Test Store: `test_NhOoZyvZcjRrjtciKWrWAmhlSWl`
  - Google Play: `goog_HIfQSqhpynsFMmopppxzTfuIBLE`
  - iOS App Store: not created yet (client).
- Prices are the client's: Monthly $29.99 AUD and Annual $299.99 AUD. The screen
  always shows the store's localised `priceString`, never hard-coded prices.

## Approaches

- **(a) RevenueCat's ready-made paywall** (`purchases_ui_flutter`). It's designed
  in the RevenueCat dashboard and handles restore and the legal wording.
  Rejected: it needs the client's dashboard access to build, and it looks unlike
  the app.
- **(b) Custom paywall in the app's own design (chosen by the user).** It reuses
  the existing subscription screen and card style, calls the SDK for products,
  purchase and restore, and adds the required wording itself.

## Design

### Backend: sync on demand (`aiforma-backend`, its own PR and deploy)

- Add `POST /api/billing/sync/`, JWT-authenticated. It calls the existing
  `billing.services.sync_subscriber_from_revenuecat(str(request.user.id))`, then
  returns the same JSON as `GET /api/billing/status/` for that user.
- If RevenueCat isn't configured or the call fails, return 503 with an error
  message and change nothing. Log the failure.
- Throttle it per user, for example 10 calls a minute, so it can't be used to
  hammer RevenueCat.
- Tests cover these cases:
  - Entitled after a sync.
  - Not entitled.
  - The RevenueCat call fails, which returns 503 and leaves data unchanged.
  - A request without auth, which returns 401.
  - The throttle.
- Document it in `docs/revenuecat-mobile-integration.md`.

### Keys and configuration

- The key is chosen at build time with `--dart-define=REVENUECAT_API_KEY=<key>`.
  Without it, the default is the platform store key: Android uses the Google key,
  and iOS has an empty default until the client creates the iOS app.
- Debug and QA builds pass the Test Store key, which works on simulators and
  emulators on both platforms. QA runs against **production**, with a dedicated
  test account, by the user's decision. Purchases made there with the Test Store
  key give that account real premium on prod, through the sync endpoint. Release
  builds must never default to the Test Store key.
- If the key is empty, the SDK is not configured, and the screen shows
  "Subscriptions are not available right now" with no buy button. The app must
  not crash.
- Configure the SDK at startup, after Firebase and before `runApp`. If a user is
  already stored on the device, pass their id as `appUserID`, so no anonymous
  user is created.

### Identity

- A single billing service (a `GetxService`) owns the SDK. It watches
  `UserController.currentUser`.
- When the user id changes to a non-null value, it calls `Purchases.logIn(id)`.
- When the user becomes null (logout, account deletion, a 401 redirect), it calls
  `Purchases.logOut()`. It skips this if the SDK user is anonymous, because
  logging out an anonymous user throws.
- Errors here are logged to Crashlytics and never shown to the user.

### Plans shown

- Read `getOfferings().current`, and show only the packages whose type is
  `monthly` or `annual`. Lifetime and anything else is ignored, even if it is in
  the offering.
- Annual is selected by default, and labelled "Best value" when both plans exist.
- Each plan shows its name, length and `priceString`. Annual also shows its
  per-month equivalent from the store product.
- If the offering is missing or empty, show "Subscriptions are not available
  right now" with a Retry button.

### Subscription screen (replaces the current one, same route `RoutesName.subscription`)

**Free user:**

- The header and the feature list from the existing plan card. Keep the existing
  features except "Priority Processing" and "Export Progress Reports", which
  don't exist in the app.
- The two plan options and a "Subscribe" button for the selected plan.
- A "Restore purchases" text button.
- The auto-renew disclosure: "Payment is charged to your Apple ID / Google Play
  account at confirmation. The subscription renews automatically at the same
  price for the same period unless cancelled at least 24 hours before the end of
  the current period. Manage or cancel any time in your App Store / Google Play
  account settings." Use the platform's own store name.
- Terms and Privacy links, using the existing `ApiEndpoint.termsOfService`
  and `ApiEndpoint.privacyPolicy`, opened with `url_launcher` as
  `ProfileController` already does.

**Premium user** (`is_paid` true): the plan card in its premium style, the plan
name and renewal or expiry date from `/api/billing/status/` (`state`,
`expires_at`), and a "Manage subscription" button that opens
`CustomerInfo.managementURL`. It is hidden when that is null.

The view is chosen by `is_paid`. On prod, `ALPHA_MODE` makes every user premium
until 2026-12-18 23:59 UTC (`state: "alpha"`). Until then the screen shows the
premium view to everyone, and the purchase flow can only be tested on prod from
2026-12-19. For `alpha` and any other state without a plan, show "Premium" with
no plan name or date. Never show the word "alpha" or "tester". (Claude's call.)

**Removed:** `SubscriptionTesterBanner`, `SubscriptionTesterDialog`, the dialog
that opens on screen start, and their strings. That includes `testerContactEmail`
and every "tester", "coming soon" and "contact admin" string.

### Buying

1. Tap Subscribe. The button shows progress, and the screen can't be left
   mid-purchase.
2. Call `Purchases.purchasePackage`.
   - **Cancelled by the user:** do nothing, with no message.
   - **Pending** (Ask to Buy, or a deferred payment): show "Purchase pending
     approval. Premium will unlock once it's approved."
   - **Any other error:** show "Purchase failed. Please try again." and leave
     access unchanged.
3. **On success, confirm with the backend.**
   - Call `POST /api/billing/sync/` first.
   - If that doesn't return `entitled: true`, poll `GET /api/billing/status/`
     every 2 seconds for up to 20 seconds.
   - Then call sync once more before giving up.
   - A sync failure (503 or a network error) counts as "not confirmed yet"; carry
     on with the next step.
   - **Entitled:** refresh `/api/auth/me/` (`UserController.fetchProfile`), home
     (`HomeController.fetchHomeData(force: true)` if it is registered) and the
     check-in status (`CheckInController.fetchStatusData` if it is registered).
     Show "Welcome to Premium", then close the screen.
   - **Timed out:** show "Purchase complete. Premium will appear in a moment.",
     then refresh as above and close.
4. When the app comes back to the foreground, refresh `/api/auth/me/` at most
   once a minute. This lets a late confirmation show up without a restart.
   (Claude's call.)

### Restoring

1. Call `Purchases.restorePurchases`.
2. If the returned customer info has the `AI-Forma Pro` entitlement active, run
   the same backend confirmation as buying. The sync endpoint covers a restore
   that sends no webhook. If RevenueCat moves the purchase from another
   account, the old account keeps premium until its next webhook or expiry.
   That's accepted for now.
3. If it isn't active, show "No active subscription found."
4. On an error, show "Couldn't restore purchases. Please try again."

### Entry points

All of these open the subscription screen with `Get.toNamed(RoutesName.subscription)`,
so the route binding provides the controller:

- `DashboardDialogs.showPremium`'s confirm button. Today it pushes a
  `MaterialPageRoute`, which is changed.
- The weekly scan card's paywall tap. Its gate is unchanged (see Non-goals).
- The `analysis_locked` and `paywall_required` phases in `dashboard_view.dart`.
  These already call `showPremium`.
- Profile → Subscription.

### Structure (the builder can adjust names)

- `lib/core/services/billing/` holds the SDK config (keys) and the billing service:
  configure, identity sync, current plans, purchase, restore, management URL. It
  sits behind an interface so tests can fake it.
- `lib/features/profile/`:
  - a billing status model and repository for `GET /api/billing/status/` and
    `POST /api/billing/sync/` (endpoints added to `ApiEndpoint`)
  - a `SubscriptionController` for screen state, purchase, restore and backend
    confirmation
  - the rewritten view and its widgets

### Tests

- **Controller unit tests,** with a fake billing service and a fake repository.
  Use a time source the test controls, so polling doesn't really wait:
  - a successful purchase that sync confirms at once doesn't poll, and refreshes
  - when sync isn't entitled, the app polls until entitled
  - a sync failure falls back to polling
  - a cancelled purchase shows no message
  - a pending purchase shows the pending message
  - a failure leaves access unchanged
  - a timeout shows the "in a moment" message
  - restore when not entitled shows "No active subscription found"
  - restore when entitled confirms with the backend
  - Lifetime is filtered out, and Annual is the default
  - an empty offering shows the not-available state
- **Model test:** the `/api/billing/status/` JSON is parsed, including null fields.
- **Widget test:** a free user sees both plans, Subscribe, Restore, the auto-renew
  text and both legal links, and no "tester" or "coming soon" text anywhere.
  A premium user sees "Manage subscription".
- **Manual QA,** on prod from 2026-12-19, once alpha has ended. Use a dedicated
  test account, the Test Store key, the iOS simulator and an Android emulator.
  Buy, cancel, fail and restore, and check `/api/billing/status/` after each.
  Confirmation goes through the sync endpoint, because the only RevenueCat
  webhook today points at staging.

## Dependencies (client)

- **iOS App Store app in RevenueCat.** Link App Store Connect (in-app purchase key
  and shared secret), and get the iOS public SDK key for release builds.
- **Store products.** Create the Monthly and Annual auto-renewing subscriptions in
  App Store Connect and Google Play, import them into RevenueCat, attach them to
  `AI-Forma Pro` and the `default` offering, and sign the Paid Apps agreement.
- **Remove Lifetime** from the `default` offering. The app ignores it either way.
- **A production webhook.** RevenueCat's only webhook sends Test Store events to
  staging (`aiformapi.sobhoy.com`). Before launch, prod needs a webhook for the
  App Store and Play apps, pointing at `https://api.ai-forma.net/api/billing/revenuecat/webhook/`
  with prod's `REVENUECAT_WEBHOOK_AUTH`. Renewals, cancellations and refunds
  only reach the backend through it.
- **App Store review notes** must explain how to reach the paywall, and the build
  must be a release build with the iOS store key.

## Left to the builder

- Widget layout and styling within the existing design (`AppColors`, Nunito,
  `PrimaryButton`).
- File and class names, beyond the route and endpoint above.
- Exact SDK calls for the installed `purchases_flutter` version.
