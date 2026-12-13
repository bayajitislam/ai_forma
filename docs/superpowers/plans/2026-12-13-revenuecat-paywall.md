# RevenueCat Subscriptions (Custom Paywall) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Users can buy Monthly or Annual premium and restore purchases in the app, with the backend confirming access within seconds.

**Architecture:** A backend `POST /api/billing/sync/` pulls the user's state from RevenueCat on demand. In the app:
- A `BillingGateway` interface wraps the `purchases_flutter` SDK.
- A permanent `BillingService` keeps the SDK user in step with `UserController`.
- A `SubscriptionController` runs the screen: plans, purchase, restore, and backend confirmation (sync, then poll status, then sync again).
- The tester screens are replaced by one subscription screen. Every upgrade prompt opens it by route.

**Tech Stack:**
- Backend: Django/DRF, `billing` app.
- App: Flutter with GetX, Dio, dartz `Either`, and `purchases_flutter`.

**Spec:** `docs/superpowers/specs/2026-12-13-revenuecat-paywall-design.md` (app repo).

**Repos and branches:**
- Task 1 is in `/Users/arman/Desktop/aiforma-backend`, branch `feat/billing-sync`, from `origin_sta/main` (9eff2c7).
- Tasks 2–5 are in `/Users/arman/Desktop/aiforma-backend/ai_forma`, branch `feat/revenuecat-paywall`.

## Global Constraints

- Entitlement identifier in RevenueCat: `AI-Forma Pro`. Offering: `current` (`default`). Show only packages of type `monthly` and `annual`.
- Keys come from `--dart-define=REVENUECAT_API_KEY`. Defaults:
  - Android: `goog_HIfQSqhpynsFMmopppxzTfuIBLE`
  - iOS: empty
- The Test Store key `test_NhOoZyvZcjRrjtciKWrWAmhlSWl` is only ever passed by dart-define. It is never a default.
- An empty key means the SDK is not configured. The screen then shows "Subscriptions are not available right now" with no buy button, and nothing crashes.
- App user ID is `UserModel.id.toString()`. Call `logIn` when the id becomes non-null. Call `logOut` when it becomes null, but never when the SDK user is anonymous.
- Premium is decided only by the backend: `is_paid` and `/api/billing/status/` `entitled`. The store's answer never unlocks content by itself.
- Confirmation sequence:
  1. Sync.
  2. If not entitled, poll status every 2 s, up to 10 polls (20 s).
  3. Sync once more.
  - A sync failure counts as "not confirmed yet".
- Exact user-facing copy:
  - "Subscriptions are not available right now"
  - "Purchase pending approval. Premium will unlock once it's approved."
  - "Purchase failed. Please try again."
  - "Welcome to Premium"
  - "Purchase complete. Premium will appear in a moment."
  - "No active subscription found."
  - "Couldn't restore purchases. Please try again."
  - Auto-renew text, as in the spec, using "Apple ID"/"App Store" or "Google Play account"/"Google Play".
- A cancelled purchase shows nothing.
- No "tester", "coming soon", "contact admin" or "alpha" text anywhere in `lib/`.
- Prices always come from the store's `priceString`. None are hard-coded.
- Tools:
  - App: `/Users/arman/flutter/bin/flutter`
  - Backend tests: `/private/tmp/claude-501/s/005129607068/scratchpad/betest.sh billing` (needs the `aiforma-testdb` container running)

## Review Focus

1. **The user logs out mid-purchase, or the 401 interceptor nulls `currentUser`.** The confirmation loop must stop refreshing a user who is gone, and must not call `logIn` again. Test: `confirmation stops when user logs out` (Task 4).
2. **Duplicate taps on Subscribe or Restore while busy.** Only one store call may run. Test: `second purchase tap while busy is ignored` (Task 4).
3. **The app comes back from the store sheet, and the resume refresh fires while confirmation is running.** The refresh must be harmless, and at most one per minute. Test: `resume refresh throttled to once a minute` (Task 2).
4. **`/api/billing/status/` returns `state: "alpha"` or null `expires_at`.** The premium view shows "Premium" with no plan name or date, and never the word "alpha". Test: `alpha state shows plain Premium` (Task 5).
5. **An offering with only Lifetime, or only one of monthly/annual.** Show what remains. Use the unavailable state only when none remain. Annual is the default only when present. Test: `only monthly available is selected` (Task 4).

---

### Task 1: Backend `POST /api/billing/sync/`

**Files:**
- Modify: `billing/views.py`, `billing/urls.py`, `docs/revenuecat-mobile-integration.md`
- Test: `billing/tests.py`

**Interfaces:**
- Produces: `POST /api/billing/sync/` (URL name `billing-sync`).
  - Needs JWT.
  - 200 returns the body of `subscription_status_for_user(user)`.
  - 503 returns `{"detail": "<message>"}` when RevenueCat is not configured or fails (`BillingError` with any status).
  - 401 is returned without auth.
  - 429 is returned above 10 requests a minute per user.

- [ ] **Step 1: Write the failing tests.** Add class `BillingSyncAPITests(APITestCase)`.
  - `setUp`: copy the user and JWT setup from `BillingStatusAPITests`. Set `self.url = reverse("billing-sync")` and call `django.core.cache.cache.clear()`. The throttle state lives in the default cache.
  - `test_sync_entitled_after_revenuecat_says_active`: patch `billing.services.httpx.get` to return `_subscriber_payload(app_user_id=str(self.user.pk))`, with `override_settings(REVENUECAT_SECRET_API_KEY="sk_test", REVENUECAT_ENTITLEMENT_ID="premium")`. Assert 200, `data["entitled"] is True`, `data["state"]` in `("active", "cancelled_active")`, and `user_has_premium(self.user)`.
  - `test_sync_not_entitled_when_revenuecat_has_nothing`: the mocked GET returns status 404. Assert 200 and `data["entitled"] is False`.
  - `test_sync_revenuecat_failure_returns_503_and_changes_nothing`: the mocked GET raises `httpx.ConnectError("down")`. Assert 503, `"detail" in data`, and `Subscription.objects.filter(user=self.user).count() == 0`.
  - `test_sync_without_secret_key_returns_503`: `override_settings(REVENUECAT_SECRET_API_KEY="")`. Assert 503.
  - `test_sync_requires_auth`: `self.client.credentials()`. Assert 401.
  - `test_sync_is_throttled_per_user`: patch the GET to return 404, POST 11 times, and assert the last one is 429.
- [ ] **Step 2: Run** `betest.sh billing`. Expected: the new tests ERROR with `NoReverseMatch: 'billing-sync'`.
- [ ] **Step 3: Implement.** In `billing/views.py`:
  - `class BillingSyncThrottle(UserRateThrottle)` with `scope = "billing_sync"` and `rate = "10/min"`. Set `rate` on the class, so nothing is needed in settings.
  - `class BillingSyncView(APIView)` with `permission_classes = (IsAuthenticated,)` and `throttle_classes = (BillingSyncThrottle,)`.
  - `post` calls `sync_subscriber_from_revenuecat(str(request.user.id))`.
  - On `BillingError` (any status), log a warning with the user id and return 503 `{"detail": exc.message}`.
  - Otherwise return 200 `subscription_status_for_user(request.user)`.
  - Add `path("billing/sync/", BillingSyncView.as_view(), name="billing-sync")`.
- [ ] **Step 4: Run** `betest.sh billing`. Expected: `OK`, every billing test passing.
- [ ] **Step 5: Docs.** In `docs/revenuecat-mobile-integration.md`, add a "Sync on demand" section covering the endpoint, when the app calls it (after a purchase or restore), the 503 and 429 cases, and the response, which is the same as status.
- [ ] **Step 6: Commit** on `feat/billing-sync`: `git add billing docs/revenuecat-mobile-integration.md && git commit -m "Billing: on-demand RevenueCat sync endpoint for the app."`

### Task 2: SDK, keys, gateway and identity service (app)

**Files:**
- Modify: `pubspec.yaml` (`flutter pub add purchases_flutter`), `ios/Podfile.lock` (`cd ios && pod install`), `lib/main.dart`, `lib/core/bindings/initial_binding.dart`
- Create:
  - `lib/core/services/billing/billing_config.dart`
  - `lib/core/services/billing/billing_gateway.dart`
  - `lib/core/services/billing/revenuecat_billing_gateway.dart`
  - `lib/core/services/billing/billing_service.dart`
- Test: `test/core/services/billing_service_test.dart`, `test/core/services/billing_config_test.dart`, `test/helpers/fake_billing_gateway.dart`

**Interfaces:**
- Produces, in `billing_config.dart`:
  - `String resolveRevenueCatKey({required String fromEnvironment, required bool isAndroid})`. It returns `fromEnvironment` if that is non-empty. Otherwise it returns the Google key on Android and `''` elsewhere.
  - `const String kEntitlementId = 'AI-Forma Pro';`
- Produces, in `billing_gateway.dart`:
  - `enum BillingPlanPeriod { monthly, annual, other }`
  - `class BillingPlan { final String id; final BillingPlanPeriod period; final String title; final String priceString; final String? pricePerMonthString; }`
  - `enum PurchaseStatus { success, cancelled, pending, failed }`
  - `enum RestoreStatus { entitled, notEntitled, failed }`
  - `abstract class BillingGateway` with these members:
    - `bool get isConfigured`
    - `Future<void> configure(String apiKey, {String? appUserId})`
    - `Future<bool> isAnonymous()`
    - `Future<void> logIn(String appUserId)`
    - `Future<void> logOut()`
    - `Future<List<BillingPlan>> loadPlans()` (every package of `current`; throws on SDK error)
    - `Future<PurchaseStatus> purchase(BillingPlan plan)`
    - `Future<RestoreStatus> restore()`
    - `Future<String?> managementUrl()`
- Produces: `class BillingService extends GetxService with WidgetsBindingObserver`.
  - Constructor: `BillingService(BillingGateway gateway, UserController users, {DateTime Function() now = DateTime.now})`.
  - `gateway` getter.
  - `void start()`: registers an `ever` on `users.currentUser`, and registers itself as a lifecycle observer.
  - Resume refresh: on `AppLifecycleState.resumed`, call `users.fetchProfile()` only if a user is set and 60 s have passed since the last resume refresh.
- `test/helpers/fake_billing_gateway.dart` holds `FakeBillingGateway implements BillingGateway`. It records calls in `List<String> calls`, has settable results, and has a `Completer`-controllable purchase. Tasks 4 and 5 use it.

- [ ] **Step 1: Write the failing tests.**
  - `billing_config_test.dart`:
    - `env key wins`
    - `android default is google key`
    - `ios default is empty`
    - `test store key is never a default` (`resolveRevenueCatKey(fromEnvironment: '', isAndroid: x)` never starts with `test_` for either platform)
  - `billing_service_test.dart` (a `Get.testMode = true` setup, with a `UserController` built on `FakeDioClient`):
    - `logIn on user set` (currentUser = user id 42 → `calls` contains `logIn 42`)
    - `logOut on user cleared when not anonymous`
    - `no logOut when anonymous`
    - `does nothing when not configured`
    - `gateway error is swallowed` (logIn throws, no exception escapes)
    - `resume refresh throttled to once a minute` (two resumes 30 s apart → one `GET /api/auth/me/`; a third at 61 s → two)
- [ ] **Step 2: Run** `flutter test test/core/services/billing_config_test.dart test/core/services/billing_service_test.dart`. Expected: compile errors, because the symbols are missing.
- [ ] **Step 3: Implement** the config, gateway types, `BillingService`, and `RevenueCatBillingGateway`:
  - `configure`: `Purchases.configure(PurchasesConfiguration(apiKey)..appUserID = appUserId)`.
  - `loadPlans`: map `PackageType.monthly`/`annual` to the period, everything else to `other`. Map `storeProduct.priceString`, and for annual `storeProduct.pricePerMonthString`.
  - `purchase`: map `PurchasesErrorCode.purchaseCancelledError` to `cancelled` and `paymentPendingError` to `pending`. Any other error is `failed`. Success means the returned customer info has `kEntitlementId` active; otherwise it is `failed`.
  - `restore`: map the active entitlement to `entitled` or `notEntitled`; an error is `failed`.
  - Use the SDK calls of the installed version. Log errors to Crashlytics in the service only, never in the UI.
- [ ] **Step 4: Wire startup.** In `main.dart`, after `Firebase.initializeApp` and before `InitialBinding.init()`:
  - Read the stored user with `AuthStorage.getUser()`.
  - Resolve the key with `String.fromEnvironment('REVENUECAT_API_KEY')` and `Platform.isAndroid`.
  - If the key is non-empty, `await gateway.configure(key, appUserId: storedUser?.id.toString())`, wrapped in try/catch so a failure leaves it unconfigured.
  - `InitialBinding.init()` then does `Get.put(BillingService(gateway, Get.find<UserController>()), permanent: true)..start()`.
- [ ] **Step 5: Run** the two test files (expect all pass), then `flutter analyze lib test` (expect "No issues found").
- [ ] **Step 6: Commit:** `git add pubspec.yaml pubspec.lock ios/Podfile.lock lib/main.dart lib/core test && git commit -m "Billing: RevenueCat SDK setup, gateway and user identity sync."`

### Task 3: Billing status model and repository (app)

**Files:**
- Modify: `lib/core/constants/api_endpoint.dart` (`billingStatus = '/api/billing/status/'`, `billingSync = '/api/billing/sync/'`)
- Create: `lib/features/profile/models/billing_status_model.dart`, `lib/features/profile/repositories/billing_repository.dart`
- Test: `test/features/profile/billing_repository_test.dart`

**Interfaces:**
- Produces: `class BillingStatusModel`.
  - Fields: `String state`, `bool entitled`, `DateTime? expiresAt`, `String? status`, `String? productId`, `String? store`.
  - `fromJson`: a missing or null field gives `state ''`, `entitled false`, and null for the rest.
  - `bool get hasPlanDetails => productId != null && state != 'alpha'`.
- Produces: `class BillingRepository`, constructor `BillingRepository(DioClient)`.
  - `Future<Either<Failure, BillingStatusModel>> getStatus()`
  - `Future<Either<Failure, BillingStatusModel>> sync()`
  - It follows the error mapping in `CheckInRepository.getCheckInStatus`.

- [ ] **Step 1: Write the failing tests:**
  - `parses full status`: state `active`, entitled true, expiresAt `2027-01-13T00:00:00Z`, productId `monthly`, store `app_store`.
  - `parses nulls`
  - `alpha has no plan details`
  - `sync posts to billing sync`: `FakeDioClient(data: {...})`, then `calls == ['POST /api/billing/sync/']`.
  - `sync 503 is a Left`: `FakeDioClient(statusCode: 503, data: {'detail': 'x'})`. The repository treats any non-200/201 response as a `Left`. Leave `FakeDioClient` unchanged, because other tests rely on it.
- [ ] **Step 2: Run** `flutter test test/features/profile/billing_repository_test.dart`. Expected: compile errors.
- [ ] **Step 3: Implement** the model, repository and endpoints.
- [ ] **Step 4: Run** the same test (expect pass) and `flutter analyze lib test` (expect no issues).
- [ ] **Step 5: Commit:** `git add lib/core/constants/api_endpoint.dart lib/features/profile test && git commit -m "Billing: status model and repository for status and sync."`

### Task 4: SubscriptionController (app)

**Files:**
- Create: `lib/features/profile/controllers/subscription_controller.dart`
- Test: `test/features/profile/subscription_controller_test.dart`

**Interfaces:**
- Consumes: `BillingGateway` and its types (Task 2), `BillingRepository` and `BillingStatusModel` (Task 3), and `UserController`.
- Produces: `class SubscriptionController extends GetxController`. Constructor:
  ```dart
  SubscriptionController(
    BillingGateway gateway,
    BillingRepository repo,
    UserController users, {
    Future<void> Function(Duration) wait = Future.delayed,
    void Function(String message) notify = _snackbar,
    void Function() close = _back,
  })
  ```
- Observable state:
  - `RxBool loading`
  - `RxBool busy`
  - `RxBool unavailable`
  - `RxList<BillingPlan> plans` (monthly and annual only, annual first)
  - `Rxn<BillingPlan> selected`
  - `Rxn<BillingStatusModel> status`
  - `RxnString managementUrl`
- Methods:
  - `Future<void> load()`, called from `onInit`:
    - Fetch the status, the plans (only if `gateway.isConfigured`) and the management URL.
    - Set `unavailable` when the gateway is not configured, plans are empty, or `loadPlans` throws.
  - `Future<void> retry()`
  - `void select(BillingPlan)`
  - `Future<void> subscribe()`
  - `Future<void> restore()`
  - `Future<bool> confirmWithBackend()`, which runs the sequence in Global Constraints.
- After the outcome is known:
  - **Entitled:** run `users.fetchProfile()`, then `HomeController.fetchHomeData(force: true)` and `CheckInController.fetchStatusData(force: true)` if each is registered. Then notify "Welcome to Premium" and `close()`.
  - **Timed out:** notify "Purchase complete. Premium will appear in a moment.", refresh the same way, and `close()`.
  - **User gone:** if `users.currentUser.value == null` at any point, stop without refreshing or closing.

- [ ] **Step 1: Write the failing tests.** Use `FakeBillingGateway` and a `FakeBillingRepository` with queued results. `wait` records durations and returns at once, and `notify`/`close` are captured.
  - `lifetime filtered, annual default`
  - `only monthly available is selected`
  - `empty offering is unavailable`
  - `unconfigured gateway is unavailable`
  - `purchase confirmed by first sync does not poll` (no waits; profile refreshed; notify "Welcome to Premium"; close called)
  - `sync not entitled then polling finds entitlement` (waits are all 2 s)
  - `sync failure falls back to polling`
  - `timeout after 10 polls then final sync` (10 waits; 2 sync calls; notify "Purchase complete. Premium will appear in a moment."; close called)
  - `cancelled purchase shows nothing` (no notify; no sync)
  - `pending purchase shows pending message`
  - `failed purchase leaves access unchanged` (notify "Purchase failed. Please try again."; no sync; no profile fetch)
  - `restore not entitled` (notify "No active subscription found.")
  - `restore entitled confirms with backend`
  - `restore error` (notify "Couldn't restore purchases. Please try again.")
  - `second purchase tap while busy is ignored` (a Completer-held purchase plus two `subscribe()` calls → one gateway purchase)
  - `confirmation stops when user logs out` (null the user after the first sync → no profile fetch, no close)
- [ ] **Step 2: Run** `flutter test test/features/profile/subscription_controller_test.dart`. Expected: compile errors.
- [ ] **Step 3: Implement** `SubscriptionController`.
- [ ] **Step 4: Run** the same test (expect all pass) and `flutter analyze lib test` (expect no issues).
- [ ] **Step 5: Commit:** `git add lib/features/profile/controllers/subscription_controller.dart test && git commit -m "Billing: subscription controller with purchase, restore and backend confirmation."`

### Task 5: Subscription screen, cleanup and entry points (app)

**Files:**
- Rewrite: `lib/features/profile/view/pages/subscription_view.dart`
- Modify:
  - `lib/features/profile/view/widgets/subscription_plan_card.dart` (a premium subtitle from the status)
  - `lib/features/profile/constants/profile_strings.dart`
  - `lib/routes/app_routes.dart` (`binding: SubscriptionBinding()`)
  - `lib/features/dashboard/view/widgets/dashboard_dialogs.dart`
- Create: `lib/features/profile/bindings/subscription_binding.dart`, `lib/features/profile/view/widgets/subscription_plan_option.dart`
- Delete: `lib/features/profile/view/widgets/subscription_tester_banner.dart`, `lib/features/profile/view/widgets/subscription_tester_dialog.dart`
- Test: `test/features/profile/subscription_view_test.dart`

**Interfaces:**
- Consumes: `SubscriptionController` (Task 4) and `BillingService.gateway` (Task 2).
- Produces: `SubscriptionBinding`, which puts a `SubscriptionController(Get.find<BillingService>().gateway, BillingRepository(Get.find<DioClient>()), Get.find<UserController>())`.
- Strings:
  - Remove `premiumSubtitle`'s tester text, all `tester*` strings, `testerContactEmail`, `emailCopiedToastPrefix` (if unused elsewhere), `featurePriorityProcessing` and `featureExportReports`.
  - Add the copy from Global Constraints, plus: `subscribe = 'Subscribe'`, `restorePurchases = 'Restore purchases'`, `manageSubscription = 'Manage subscription'`, `bestValue = 'Best value'`, `retry = 'Retry'`, `termsOfService = 'Terms of Service'`, `privacyPolicy = 'Privacy Policy'`, `premiumAllFeatures = 'All features unlocked'`.
  - Renewal line: `'Renews on <date>'` when state is `active`, and `'Access until <date>'` for `cancelled_active` or `billing_grace`, formatted with `AppDateFormatter`.
- Behaviour:
  - Free view: plan card, plan options, Subscribe, Restore, auto-renew text, and Terms and Privacy links. The links use `launchUrl(Uri.parse(ApiEndpoint.termsOfService|privacyPolicy), mode: LaunchMode.externalApplication)`.
  - Premium view (`users.currentUser.isPaid`): premium card, a plan line only if `status.hasPlanDetails`, and Manage subscription only if `managementUrl != null`.
  - While `busy`, the back button and `PopScope` are disabled and the Subscribe button shows progress.
  - `DashboardDialogs.showPremium`'s confirm button does `Navigator.pop(ctx); Get.toNamed(RoutesName.subscription);`.

- [ ] **Step 1: Write the failing widget tests.** Put a fake-backed controller with `Get.put`, and pump `SubscriptionView` inside `GetMaterialApp`.
  - `free user sees plans, subscribe, restore, disclosure and legal links` (find texts: the annual and monthly `priceString`s, "Subscribe", "Restore purchases", "renews automatically", "Terms of Service", "Privacy Policy")
  - `no tester or coming soon text` (walk all `Text` widgets; none contain `tester`, `coming soon`, `contact admin` or `alpha`, ignoring case)
  - `unavailable shows message and retry, no subscribe`
  - `premium user sees manage subscription`
  - `alpha state shows plain Premium` (status state `alpha`, user isPaid → no "alpha" text, no plan line)
- [ ] **Step 2: Run** `flutter test test/features/profile/subscription_view_test.dart`. Expected: FAIL, because the old view has no plan options.
- [ ] **Step 3: Implement** the view, plan option widget, binding, route binding, strings, dialog change and deletions.
- [ ] **Step 4: Run** `flutter test` (the whole suite) and expect all pass. Run `flutter analyze` and expect no issues. Run `grep -rniE "tester|coming soon|contact admin" lib` and expect no output.
- [ ] **Step 5: Commit:** `git add -A lib test && git commit -m "Billing: subscription screen with plans, restore and legal text; remove tester screens."`

## Closing checks

1. **Simulator run with the Test Store key.** Run against a local or staging API, never prod before 2026-12-19:
   `flutter run -d <iOS simulator> --dart-define=REVENUECAT_API_KEY=test_NhOoZyvZcjRrjtciKWrWAmhlSWl --dart-define=API_URL=<staging>`.
   Expected:
   - The subscription screen lists Monthly and Annual with Test Store prices.
   - Cancelling in the Test Store sheet shows nothing.
   - Restore with no purchase shows "No active subscription found."
2. **Android debug build:** `flutter build apk --debug`. Expected: it builds.
3. **iOS simulator build:** `flutter build ios --simulator --debug`. Expected: it builds.
4. **Backend PR** (`feat/billing-sync`) is merged and deployed before the app build that calls `/api/billing/sync/` is released.
5. **App PR** goes to `bayajitislam/ai_forma` from `feat/revenuecat-paywall`. The PR description lists the client dependencies from the spec and the manual QA steps for 2026-12-19.
