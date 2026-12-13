import 'package:ai_forma/core/constants/api_endpoint.dart';
import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/theme/app_colors.dart';
import 'package:ai_forma/core/utils/app_date_formatter.dart';
import 'package:ai_forma/core/widgets/primary_button.dart';
import 'package:ai_forma/features/profile/constants/profile_strings.dart';
import 'package:ai_forma/features/profile/controllers/subscription_controller.dart';
import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:ai_forma/features/profile/view/widgets/subscription_plan_card.dart';
import 'package:ai_forma/features/profile/view/widgets/subscription_plan_option.dart';
import 'package:ai_forma/core/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

class SubscriptionView extends GetView<SubscriptionController> {
  const SubscriptionView({super.key});

  static const List<String> _features = [
    ProfileStrings.featureUnlimitedScans,
    ProfileStrings.featurePhysiqueAnalysis,
    ProfileStrings.featureScanComparisons,
  ];

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final busy = controller.busy.value;
      return PopScope(
        canPop: !busy,
        child: Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios,
                color: AppColors.textPrimary,
                size: 20,
              ),
              onPressed: busy ? null : () => Get.back(),
            ),
            title: const Text(
              ProfileStrings.subscriptionTitle,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            centerTitle: true,
            actions: const [SizedBox(width: 48)],
          ),
          body: SafeArea(
            child: controller.loading.value && controller.status.value == null
                ? const Center(child: CircularProgressIndicator())
                : controller.isPremium
                ? _PremiumBody(controller: controller)
                : _FreeBody(controller: controller),
          ),
        ),
      );
    });
  }
}

class _PremiumBody extends StatelessWidget {
  final SubscriptionController controller;
  const _PremiumBody({required this.controller});

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final url = controller.managementUrl.value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  SubscriptionPlanCard(
                    isPremium: true,
                    features: SubscriptionView._features,
                    subtitle: planLine(controller.status.value),
                  ),
                ],
              ),
            ),
          ),
          if (url != null) ...[
            const SizedBox(height: 20),
            PrimaryButton(
              onPressed: () => _open(url),
              label: ProfileStrings.manageSubscription,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Annual plan · Renews on 19 Dec 2027" for a real store subscription;
/// null (the card's default "All features unlocked") otherwise, including
/// the closed-test period.
@visibleForTesting
String? planLine(BillingStatusModel? status) {
  if (status == null || !status.hasPlanDetails) return null;
  final state = status.state;
  final product = (status.productId ?? '').toLowerCase();
  final annual =
      state == 'active_annual' ||
      product.contains('annual') ||
      product.contains('year');
  final name = annual
      ? ProfileStrings.annualPlanLine
      : ProfileStrings.monthlyPlanLine;
  final expires = status.expiresAt;
  if (expires == null) return name;
  final date = AppDateFormatter.toShortDayMonthYear(expires.toLocal());
  if (state.startsWith('active_')) {
    return '$name · ${ProfileStrings.renewsOnPrefix}$date';
  }
  if (state == 'cancelled_active' || state == 'billing_grace_period') {
    return '$name · ${ProfileStrings.accessUntilPrefix}$date';
  }
  return name;
}

class _FreeBody extends StatelessWidget {
  final SubscriptionController controller;
  const _FreeBody({required this.controller});

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final plans = controller.plans;
    final selected = controller.selected.value;
    final busy = controller.busy.value;
    final hasBoth = plans.length > 1;
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  const SubscriptionPlanCard(
                    isPremium: false,
                    features: SubscriptionView._features,
                  ),
                  const SizedBox(height: 20),
                  if (controller.unavailable.value)
                    _Unavailable(onRetry: busy ? null : controller.retry)
                  else
                    for (final plan in plans) ...[
                      SubscriptionPlanOption(
                        plan: plan,
                        selected: identical(plan, selected),
                        showBestValue:
                            hasBoth && plan.period == BillingPlanPeriod.annual,
                        onTap: busy ? null : () => controller.select(plan),
                      ),
                      const SizedBox(height: 12),
                    ],
                  const SizedBox(height: 8),
                  Text(
                    ProfileStrings.autoRenewDisclosure(isIOS: isIOS),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 11,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _LinkButton(
                        label: ProfileStrings.termsOfService,
                        url: ApiEndpoint.termsOfService,
                      ),
                      const Text(
                        '·',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      _LinkButton(
                        label: ProfileStrings.privacyPolicy,
                        url: ApiEndpoint.privacyPolicy,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!controller.unavailable.value)
            PrimaryButton(
              onPressed: busy || selected == null ? null : controller.subscribe,
              isLoading: busy,
              label: ProfileStrings.subscribe,
            ),
          TextButton(
            onPressed: busy ? null : controller.restore,
            child: const Text(
              ProfileStrings.restorePurchases,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w700,
                color: AppColors.brandTealDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  final VoidCallback? onRetry;
  const _Unavailable({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          ProfileStrings.subscriptionsUnavailable,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Nunito',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text(ProfileStrings.retry)),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  final String label;
  final String url;
  const _LinkButton({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => _open(url),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Nunito',
          fontSize: 12,
          decoration: TextDecoration.underline,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
