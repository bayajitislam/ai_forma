import 'package:ai_forma/core/services/billing/billing_service.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/auth/models/login_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../helpers/fake_billing_gateway.dart';
import '../../helpers/fake_dio_client.dart';

UserModel _user(int id) => UserModel(
  id: id,
  email: 'u$id@example.com',
  fullName: 'User $id',
  isEmailVerified: true,
  onboardingCompleted: true,
  initialScanCompleted: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeDioClient dio;
  late UserController users;
  late FakeBillingGateway gateway;
  late DateTime clock;

  BillingService build({String? configuredAs}) {
    final service = BillingService(
      gateway,
      users,
      now: () => clock,
      configuredAppUserId: configuredAs,
      onError: (_, _) {},
    );
    service.start();
    addTearDown(service.onClose);
    return service;
  }

  setUp(() {
    Get.testMode = true;
    dio = FakeDioClient();
    users = UserController(dio);
    gateway = FakeBillingGateway();
    clock = DateTime(2026, 12, 19, 10);
  });

  test('logIn on user set', () async {
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    expect(gateway.calls, contains('logIn 42'));
  });

  test('no second logIn for the same user', () async {
    build(configuredAs: '42');
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    expect(gateway.calls.where((c) => c.startsWith('logIn')), isEmpty);
  });

  test('logOut on user cleared when not anonymous', () async {
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    users.currentUser.value = null;
    await pumpEventQueue();
    expect(gateway.calls.last, 'logOut');
  });

  test('no logOut when anonymous', () async {
    gateway.anonymous = true;
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    users.currentUser.value = null;
    await pumpEventQueue();
    expect(gateway.calls, isNot(contains('logOut')));
  });

  test('does nothing when not configured', () async {
    gateway.configured = false;
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    users.currentUser.value = null;
    await pumpEventQueue();
    expect(gateway.calls, isEmpty);
  });

  test('gateway error is swallowed', () async {
    gateway.logInError = Exception('network');
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    expect(gateway.calls, contains('logIn 42'));
  });

  test('failed logIn is retried on the next user update', () async {
    gateway.logInError = Exception('network');
    build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    gateway.logInError = null;
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    expect(gateway.calls.where((c) => c == 'logIn 42').length, 2);
  });

  test('resume refresh throttled to once a minute', () async {
    final service = build();
    users.currentUser.value = _user(42);
    await pumpEventQueue();
    int meCalls() => dio.calls.where((c) => c == 'GET /api/auth/me/').length;

    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    clock = clock.add(const Duration(seconds: 30));
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(meCalls(), 1);

    clock = clock.add(const Duration(seconds: 31));
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(meCalls(), 2);
  });

  test('no resume refresh without a user', () async {
    final service = build();
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(dio.calls, isEmpty);
  });
}
