import 'package:ai_forma/core/failure/failure.dart';
import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/widgets/app_snackbar.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/check_in/controllers/check_in_controller.dart';
import 'package:ai_forma/features/dashboard/controllers/home_controller.dart';
import 'package:ai_forma/features/profile/constants/profile_strings.dart';
import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:ai_forma/features/profile/repositories/billing_repository.dart';
import 'package:dartz/dartz.dart';
import 'package:get/get.dart';

enum BackendConfirmation { entitled, timedOut, userGone }

/// Subscription screen state: plans, purchase, restore, and confirming the
/// result with the backend. The backend decides access; the store's answer
/// alone never unlocks anything.
class SubscriptionController extends GetxController {
  SubscriptionController(
    this._gateway,
    this._repo,
    this._users, {
    Future<void> Function(Duration)? wait,
    void Function(String message)? notify,
    void Function()? close,
  }) : _wait = wait ?? Future.delayed,
       _notify = notify ?? AppSnackbar.showInfo,
       _close = close ?? Get.back;

  static const Duration pollInterval = Duration(seconds: 2);
  static const int maxPolls = 10;

  final BillingGateway _gateway;
  final BillingRepository _repo;
  final UserController _users;
  final Future<void> Function(Duration) _wait;
  final void Function(String) _notify;
  final void Function() _close;

  final RxBool loading = false.obs;
  final RxBool busy = false.obs;
  final RxBool unavailable = false.obs;
  final RxList<BillingPlan> plans = <BillingPlan>[].obs;
  final Rxn<BillingPlan> selected = Rxn<BillingPlan>();
  final Rxn<BillingStatusModel> status = Rxn<BillingStatusModel>();
  final RxnString managementUrl = RxnString();

  /// Access comes from the backend's `is_paid`, never from the store.
  bool get isPremium => _users.currentUser.value?.isPaid ?? false;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    loading(true);
    final result = await _repo.getStatus();
    result.fold((_) {}, (value) => status.value = value);
    await _loadPlans();
    try {
      managementUrl.value =
          _gateway.isConfigured ? await _gateway.managementUrl() : null;
    } catch (_) {
      managementUrl.value = null;
    }
    loading(false);
  }

  Future<void> _loadPlans() async {
    List<BillingPlan> offered = const [];
    if (_gateway.isConfigured) {
      try {
        offered = await _gateway.loadPlans();
      } catch (_) {
        offered = const [];
      }
    }
    final shown = [
      ...offered.where((p) => p.period == BillingPlanPeriod.annual),
      ...offered.where((p) => p.period == BillingPlanPeriod.monthly),
    ];
    plans.assignAll(shown);
    selected.value = shown.isEmpty ? null : shown.first;
    unavailable(shown.isEmpty);
  }

  Future<void> retry() => load();

  void select(BillingPlan plan) {
    if (!busy.value) selected.value = plan;
  }

  Future<void> subscribe() async {
    final plan = selected.value;
    if (busy.value || plan == null) return;
    busy(true);
    try {
      switch (await _gateway.purchase(plan)) {
        case PurchaseStatus.cancelled:
          break;
        case PurchaseStatus.pending:
          _notify(ProfileStrings.purchasePending);
        case PurchaseStatus.failed:
          _notify(ProfileStrings.purchaseFailed);
        case PurchaseStatus.success:
          await _confirmAndFinish();
      }
    } finally {
      busy(false);
    }
  }

  Future<void> restore() async {
    if (busy.value) return;
    busy(true);
    try {
      switch (await _gateway.restore()) {
        case RestoreStatus.notEntitled:
          _notify(ProfileStrings.noActiveSubscription);
        case RestoreStatus.failed:
          _notify(ProfileStrings.restoreFailed);
        case RestoreStatus.entitled:
          await _confirmAndFinish();
      }
    } finally {
      busy(false);
    }
  }

  /// Sync, then poll status every [pollInterval] up to [maxPolls] times, then
  /// sync once more. A failed call counts as "not confirmed yet".
  Future<BackendConfirmation> confirmWithBackend() async {
    bool userGone() => _users.currentUser.value == null;

    if (userGone()) return BackendConfirmation.userGone;
    if (await _isEntitled(_repo.sync)) return BackendConfirmation.entitled;
    for (var i = 0; i < maxPolls; i++) {
      await _wait(pollInterval);
      if (userGone()) return BackendConfirmation.userGone;
      if (await _isEntitled(_repo.getStatus)) {
        return BackendConfirmation.entitled;
      }
    }
    if (userGone()) return BackendConfirmation.userGone;
    if (await _isEntitled(_repo.sync)) return BackendConfirmation.entitled;
    return BackendConfirmation.timedOut;
  }

  Future<bool> _isEntitled(
    Future<Either<Failure, BillingStatusModel>> Function() call,
  ) async {
    final result = await call();
    return result.fold((_) => false, (value) {
      status.value = value;
      return value.entitled;
    });
  }

  Future<void> _confirmAndFinish() async {
    final outcome = await confirmWithBackend();
    if (outcome == BackendConfirmation.userGone) return;
    await _refreshAccess();
    if (_users.currentUser.value == null) return;
    _notify(
      outcome == BackendConfirmation.entitled
          ? ProfileStrings.welcomeToPremium
          : ProfileStrings.purchaseCompleteSoon,
    );
    _close();
  }

  Future<void> _refreshAccess() async {
    await _users.fetchProfile();
    if (Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().fetchHomeData(force: true);
    }
    if (Get.isRegistered<CheckInController>()) {
      Get.find<CheckInController>().fetchStatusData(force: true);
    }
  }
}
