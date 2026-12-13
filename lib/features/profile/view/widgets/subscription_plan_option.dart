import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/theme/app_colors.dart';
import 'package:ai_forma/features/profile/constants/profile_strings.dart';
import 'package:ai_forma/core/material.dart';

/// One selectable plan (Monthly or Annual) with its store price.
class SubscriptionPlanOption extends StatelessWidget {
  final BillingPlan plan;
  final bool selected;
  final bool showBestValue;
  final VoidCallback? onTap;

  const SubscriptionPlanOption({
    super.key,
    required this.plan,
    required this.selected,
    required this.showBestValue,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAnnual = plan.period == BillingPlanPeriod.annual;
    final name = isAnnual
        ? ProfileStrings.annualPlanName
        : ProfileStrings.monthlyPlanName;
    final price =
        plan.priceString +
        (isAnnual ? ProfileStrings.perYearSuffix : ProfileStrings.perMonthSuffix);
    final perMonth = isAnnual && plan.pricePerMonthString != null
        ? '${plan.pricePerMonthString}${ProfileStrings.perMonthSuffix}'
        : null;

    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.12)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.brandTealDark : AppColors.cardBorder,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected
                    ? AppColors.brandTealDark
                    : AppColors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (showBestValue) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandTealLight,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              ProfileStrings.bestValue,
                              style: TextStyle(
                                fontFamily: 'Nunito',
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.onPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (perMonth != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        perMonth,
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                price,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
