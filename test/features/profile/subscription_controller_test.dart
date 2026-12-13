import 'dart:async';

import 'package:ai_forma/core/failure/failure.dart';
import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/auth/models/login_model.dart';
import 'package:ai_forma/features/profile/controllers/subscription_controller.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../helpers/fake_billing_gateway.dart';
import '../../helpers/fake_billing_repository.dart';
import '../../helpers/fake_dio_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeBillingGateway gateway;
  late FakeBillingRepository repo;
  late FakeDioClient dio;
  late UserController users;
  late List<Duration> waits;
  late List<String> messages;
  late int closes;

  int profileFetches() => dio.calls.where((c) => c == 'GET /api/auth/me/').length;

  late DateTime clock;
  late Duration waitAdvance;

  Future<SubscriptionController> build() async {
    final controller = SubscriptionController(
      gateway,
      repo,
      users,
      now: () => clock,
      wait: (d) async {
        waits.add(d);
        clock = clock.add(waitAdvance);
      },
      notify: messages.add,
      close: () => closes++,
    );
    await controller.load();
    return controller;
  }

  setUp(() {
    Get.testMode = true;
    Get.reset();
    gateway = FakeBillingGateway()..plans = const [monthlyPlan, annualPlan, lifetimePlan];
    repo = FakeBillingRepository();
    dio = FakeDioClient();
    users = UserController(dio);
    users.currentUser.value = UserModel(
      id: 7,
      email: 'buyer@example.com',
      fullName: 'Buyer',
      isEmailVerified: true,
      onboardingCompleted: true,
      initialScanCompleted: true,
    );
    waits = [];
    messages = [];
    closes = 0;
    clock = DateTime(2026, 12, 19, 10);
    waitAdvance = SubscriptionController.pollInterval;
  });

  group('identity and access', () {
    test('purchase logs the store in as the signed-in user first', () async {
      gateway.appUserIdValue = r'$RCAnonymousID:abc';
      final c = await build();
      await c.subscribe();
      final calls = gateway.calls;
      expect(calls, contains('logIn 7'));
      expect(calls.indexOf('logIn 7'), lessThan(calls.indexOf(r'purchase $rc_annual')));
    });

    test('purchase is not started when the store login fails', () async {
      gateway.appUserIdValue = r'$RCAnonymousID:abc';
      gateway.logInError = Exception('network');
      final c = await build();
      await c.subscribe();
      expect(gateway.calls.where((x) => x.startsWith('purchase')), isEmpty);
      expect(messages, ['Purchase failed. Please try again.']);
      expect(c.busy.value, isFalse);
    });

    test('restore is not started when the store login fails', () async {
      gateway.logInError = Exception('network');
      final c = await build();
      await c.restore();
      expect(gateway.calls, isNot(contains('restore')));
      expect(messages, ["Couldn't restore purchases. Please try again."]);
    });

    test('no extra login when the store already has the user', () async {
      gateway.appUserIdValue = '7';
      final c = await build();
      await c.subscribe();
      expect(gateway.calls.where((x) => x.startsWith('logIn')), isEmpty);
    });

    test('backend entitled but profile not paid refreshes the profile on load', () async {
      repo.statusResults.add(const Right(entitledStatus));
      await build();
      expect(profileFetches(), 1);
    });

    test('no profile refresh on load when backend and profile agree', () async {
      await build();
      expect(profileFetches(), 0);
    });
  });

  group('confirmation time limit', () {
    testWidgets('a stalled network still ends within the deadline', (tester) async {
      repo.hang = true;
      final c = SubscriptionController(
        gateway,
        repo,
        users,
        now: tester.binding.clock.now,
        wait: (d) async => waits.add(d),
        notify: messages.add,
        close: () => closes++,
      );
      final done = c.confirmWithBackend();
      BackendConfirmation? outcome;
      done.then((v) => outcome = v);
      await tester.pump(SubscriptionController.confirmDeadline);
      await tester.pump(const Duration(seconds: 1));
      expect(outcome, BackendConfirmation.timedOut);
    });

    test('slow polling stops at the overall deadline', () async {
      waitAdvance = const Duration(seconds: 10);
      final c = await build();
      await c.subscribe();
      expect(waits.length, lessThan(SubscriptionController.maxPolls));
      expect(messages, ['Purchase complete. Premium will appear in a moment.']);
      expect(closes, 1);
    });
  });

  group('plans', () {
    test('lifetime filtered, annual default', () async {
      final c = await build();
      expect(c.plans.map((p) => p.period), [
        BillingPlanPeriod.annual,
        BillingPlanPeriod.monthly,
      ]);
      expect(c.selected.value?.period, BillingPlanPeriod.annual);
      expect(c.unavailable.value, isFalse);
    });

    test('only monthly available is selected', () async {
      gateway.plans = const [monthlyPlan, lifetimePlan];
      final c = await build();
      expect(c.plans.single.period, BillingPlanPeriod.monthly);
      expect(c.selected.value?.period, BillingPlanPeriod.monthly);
    });

    test('empty offering is unavailable', () async {
      gateway.plans = const [lifetimePlan];
      final c = await build();
      expect(c.unavailable.value, isTrue);
      expect(c.selected.value, isNull);
    });

    test('plans error is unavailable', () async {
      gateway.loadPlansError = Exception('offline');
      final c = await build();
      expect(c.unavailable.value, isTrue);
    });

    test('unconfigured gateway is unavailable', () async {
      gateway.configured = false;
      final c = await build();
      expect(c.unavailable.value, isTrue);
      expect(gateway.calls, isNot(contains('loadPlans')));
    });
  });

  group('purchase', () {
    test('purchase confirmed by first sync does not poll', () async {
      repo.syncResults.add(const Right(entitledStatus));
      final c = await build();
      await c.subscribe();
      expect(gateway.calls, contains(r'purchase $rc_annual'));
      expect(waits, isEmpty);
      expect(profileFetches(), 1);
      expect(messages, ['Welcome to Premium']);
      expect(closes, 1);
    });

    test('sync not entitled then polling finds entitlement', () async {
      final c = await build();
      repo.statusResults.addAll([
        const Right(notEntitledStatus),
        const Right(notEntitledStatus),
        const Right(entitledStatus),
      ]);
      await c.subscribe();
      expect(waits, List.filled(3, const Duration(seconds: 2)));
      expect(repo.syncCalls, 1);
      expect(messages, ['Welcome to Premium']);
      expect(closes, 1);
    });

    test('sync failure falls back to polling', () async {
      final c = await build();
      repo.syncResults.add(Left(ServerFailure()));
      repo.statusResults.add(const Right(entitledStatus));
      await c.subscribe();
      expect(waits.length, 1);
      expect(messages, ['Welcome to Premium']);
    });

    test('timeout after 10 polls then final sync', () async {
      final c = await build();
      await c.subscribe();
      expect(waits.length, 10);
      expect(repo.syncCalls, 2);
      expect(messages, ['Purchase complete. Premium will appear in a moment.']);
      expect(profileFetches(), 1);
      expect(closes, 1);
    });

    test('final sync can still confirm', () async {
      final c = await build();
      repo.syncResults.addAll([const Right(notEntitledStatus), const Right(entitledStatus)]);
      await c.subscribe();
      expect(messages, ['Welcome to Premium']);
    });

    test('cancelled purchase shows nothing', () async {
      gateway.purchaseResult = PurchaseStatus.cancelled;
      final c = await build();
      await c.subscribe();
      expect(messages, isEmpty);
      expect(repo.syncCalls, 0);
      expect(closes, 0);
      expect(c.busy.value, isFalse);
    });

    test('pending purchase shows pending message', () async {
      gateway.purchaseResult = PurchaseStatus.pending;
      final c = await build();
      await c.subscribe();
      expect(messages, [
        "Purchase pending approval. Premium will unlock once it's approved.",
      ]);
      expect(repo.syncCalls, 0);
    });

    test('failed purchase leaves access unchanged', () async {
      gateway.purchaseResult = PurchaseStatus.failed;
      final c = await build();
      await c.subscribe();
      expect(messages, ['Purchase failed. Please try again.']);
      expect(repo.syncCalls, 0);
      expect(profileFetches(), 0);
      expect(closes, 0);
    });

    test('second purchase tap while busy is ignored', () async {
      gateway.purchaseCompleter = Completer<PurchaseStatus>();
      final c = await build();
      final first = c.subscribe();
      await c.subscribe();
      expect(c.busy.value, isTrue);
      gateway.purchaseCompleter!.complete(PurchaseStatus.cancelled);
      await first;
      expect(gateway.calls.where((x) => x.startsWith('purchase')).length, 1);
      expect(c.busy.value, isFalse);
    });

    test('confirmation stops when user logs out', () async {
      repo.statusResults.add(const Right(notEntitledStatus));
      var polls = 0;
      final controller = SubscriptionController(
        gateway,
        repo,
        users,
        wait: (d) async {
          polls++;
          if (polls == 1) users.currentUser.value = null;
        },
        notify: messages.add,
        close: () => closes++,
      );
      await controller.load();
      await controller.subscribe();
      expect(polls, 1);
      expect(profileFetches(), 0);
      expect(messages, isEmpty);
      expect(closes, 0);
      expect(controller.busy.value, isFalse);
    });
  });

  group('restore', () {
    test('restore not entitled', () async {
      final c = await build();
      await c.restore();
      expect(messages, ['No active subscription found.']);
      expect(repo.syncCalls, 0);
    });

    test('restore entitled confirms with backend', () async {
      gateway.restoreResult = RestoreStatus.entitled;
      repo.syncResults.add(const Right(entitledStatus));
      final c = await build();
      await c.restore();
      expect(repo.syncCalls, 1);
      expect(profileFetches(), 1);
      expect(messages, ['Welcome to Premium']);
      expect(closes, 1);
    });

    test('restore error', () async {
      gateway.restoreResult = RestoreStatus.failed;
      final c = await build();
      await c.restore();
      expect(messages, ["Couldn't restore purchases. Please try again."]);
    });
  });
}
