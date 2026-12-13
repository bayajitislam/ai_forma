import 'package:ai_forma/core/material.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/auth/models/login_model.dart';
import 'package:ai_forma/features/profile/controllers/subscription_controller.dart';
import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:ai_forma/features/profile/view/pages/subscription_view.dart';
import 'package:ai_forma/features/profile/view/widgets/subscription_plan_option.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../helpers/fake_billing_gateway.dart';
import '../../helpers/fake_billing_repository.dart';
import '../../helpers/fake_dio_client.dart';

void main() {
  late FakeBillingGateway gateway;
  late FakeBillingRepository repo;
  late UserController users;

  UserModel user({required bool paid}) => UserModel(
    id: 3,
    email: 'u@example.com',
    fullName: 'U',
    isEmailVerified: true,
    onboardingCompleted: true,
    initialScanCompleted: true,
    isPaid: paid,
  );

  Future<void> pumpView(WidgetTester tester) async {
    Get.put(SubscriptionController(gateway, repo, users));
    await tester.pumpWidget(const GetMaterialApp(home: SubscriptionView()));
    await tester.pumpAndSettle();
  }

  Iterable<String> allText(WidgetTester tester) => [
    ...tester.widgetList<Text>(find.byType(Text)).map(
      (t) => t.data ?? t.textSpan?.toPlainText() ?? '',
    ),
    ...tester.widgetList<RichText>(find.byType(RichText)).map(
      (t) => t.text.toPlainText(),
    ),
  ];

  setUp(() {
    Get.testMode = true;
    Get.reset();
    gateway = FakeBillingGateway()..plans = const [monthlyPlan, annualPlan, lifetimePlan];
    repo = FakeBillingRepository();
    users = UserController(FakeDioClient());
  });

  testWidgets('free user sees plans, subscribe, restore, disclosure and legal links', (
    tester,
  ) async {
    users.currentUser.value = user(paid: false);
    await pumpView(tester);

    expect(find.textContaining(r'A$299.99'), findsOneWidget);
    expect(find.textContaining(r'A$29.99'), findsOneWidget);
    expect(find.textContaining('Best value'), findsOneWidget);
    expect(find.text('Subscribe'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(find.textContaining('renews automatically'), findsOneWidget);
    expect(find.text('Terms of Service'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Manage subscription'), findsNothing);
  });

  testWidgets('tapping a plan shows it as selected', (tester) async {
    users.currentUser.value = user(paid: false);
    await pumpView(tester);

    bool shownSelected(String id) => tester
        .widget<SubscriptionPlanOption>(
          find.byWidgetPredicate(
            (w) => w is SubscriptionPlanOption && w.plan.id == id,
          ),
        )
        .selected;

    expect(shownSelected(annualPlan.id), isTrue);
    await tester.tap(find.textContaining(r'A$29.99'));
    await tester.pump();
    expect(shownSelected(monthlyPlan.id), isTrue);
    expect(shownSelected(annualPlan.id), isFalse);
  });

  testWidgets('no tester or coming soon text', (tester) async {
    users.currentUser.value = user(paid: false);
    await pumpView(tester);

    final banned = RegExp(r'tester|coming soon|contact admin|alpha', caseSensitive: false);
    expect(allText(tester).where(banned.hasMatch), isEmpty);
  });

  testWidgets('unavailable shows message and retry, no subscribe', (tester) async {
    gateway.configured = false;
    users.currentUser.value = user(paid: false);
    await pumpView(tester);

    expect(find.text('Subscriptions are not available right now'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
    expect(find.text('Restore purchases'), findsOneWidget);
  });

  testWidgets('premium user sees manage subscription', (tester) async {
    gateway.managementUrlResult = 'https://play.google.com/store/account/subscriptions';
    repo.statusResults.add(
      Right(
        BillingStatusModel(
          state: 'active_annual',
          entitled: true,
          productId: 'annual',
          expiresAt: DateTime.utc(2027, 12, 19),
        ),
      ),
    );
    users.currentUser.value = user(paid: true);
    await pumpView(tester);

    expect(find.text('Manage subscription'), findsOneWidget);
    expect(find.text('Subscribe'), findsNothing);
    expect(find.textContaining('Annual plan'), findsOneWidget);
    expect(find.textContaining('Renews on'), findsOneWidget);
  });

  testWidgets('alpha state shows plain Premium', (tester) async {
    repo.statusResults.add(
      Right(
        BillingStatusModel(
          state: 'alpha',
          entitled: true,
          expiresAt: DateTime.utc(2026, 12, 18, 23, 59, 59),
        ),
      ),
    );
    users.currentUser.value = user(paid: true);
    await pumpView(tester);

    expect(allText(tester).where((t) => t.toLowerCase().contains('alpha')), isEmpty);
    expect(find.textContaining('Renews on'), findsNothing);
    expect(find.textContaining('Access until'), findsNothing);
    expect(find.textContaining('plan'), findsNothing);
    expect(find.text('Manage subscription'), findsNothing);
  });

  testWidgets('cancelled subscription shows access until', (tester) async {
    repo.statusResults.add(
      Right(
        BillingStatusModel(
          state: 'cancelled_active',
          entitled: true,
          productId: 'monthly',
          expiresAt: DateTime.utc(2027, 1, 19),
        ),
      ),
    );
    users.currentUser.value = user(paid: true);
    await pumpView(tester);

    expect(find.textContaining('Access until'), findsOneWidget);
  });
}
