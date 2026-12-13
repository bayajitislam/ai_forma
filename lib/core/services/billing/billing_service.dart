import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/auth/models/login_model.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Keeps the RevenueCat user in step with the signed-in user, and refreshes
/// the profile when the app returns to the foreground (at most once a minute)
/// so a late purchase confirmation shows up without a restart.
class BillingService extends GetxService with WidgetsBindingObserver {
  BillingService(
    this.gateway,
    this.users, {
    DateTime Function()? now,
    String? configuredAppUserId,
    void Function(Object error, StackTrace stack)? onError,
  }) : _now = now ?? DateTime.now,
       _identifiedAs = configuredAppUserId,
       _onError = onError ?? _recordToCrashlytics;

  static const Duration resumeRefreshInterval = Duration(minutes: 1);

  final BillingGateway gateway;
  final UserController users;
  final DateTime Function() _now;
  final void Function(Object, StackTrace) _onError;

  String? _identifiedAs;
  DateTime? _lastResumeRefresh;
  Worker? _userWorker;
  bool _observing = false;

  void start() {
    _userWorker ??= ever<UserModel?>(users.currentUser, _syncIdentity);
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
  }

  Future<void> _syncIdentity(UserModel? user) async {
    if (!gateway.isConfigured) return;
    try {
      if (user != null) {
        final id = user.id.toString();
        if (id == _identifiedAs) return;
        await gateway.logIn(id);
        // Set only on success, so a failed logIn is retried next time.
        _identifiedAs = id;
      } else {
        _identifiedAs = null;
        // Logging out an anonymous RevenueCat user throws.
        if (await gateway.isAnonymous()) return;
        await gateway.logOut();
      }
    } catch (error, stack) {
      _onError(error, stack);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (users.currentUser.value == null) return;
    final now = _now();
    final last = _lastResumeRefresh;
    if (last != null && now.difference(last) < resumeRefreshInterval) return;
    _lastResumeRefresh = now;
    users.fetchProfile();
  }

  @override
  void onClose() {
    _userWorker?.dispose();
    _userWorker = null;
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    super.onClose();
  }

  static void _recordToCrashlytics(Object error, StackTrace stack) {
    try {
      FirebaseCrashlytics.instance.recordError(error, stack, reason: 'billing');
    } catch (_) {}
  }
}
