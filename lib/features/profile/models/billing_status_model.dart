/// `GET /api/billing/status/` (and `POST /api/billing/sync/`).
class BillingStatusModel {
  /// e.g. `active_monthly`, `active_annual`, `cancelled_active`,
  /// `billing_grace_period`, `alpha`, `none`.
  final String state;
  final bool entitled;
  final DateTime? expiresAt;
  final String? status;
  final String? productId;
  final String? store;

  const BillingStatusModel({
    required this.state,
    required this.entitled,
    this.expiresAt,
    this.status,
    this.productId,
    this.store,
  });

  factory BillingStatusModel.fromJson(Map<String, dynamic> json) {
    return BillingStatusModel(
      state: json['state'] as String? ?? '',
      entitled: json['entitled'] as bool? ?? false,
      expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
      status: json['status'] as String?,
      productId: json['product_id'] as String?,
      store: json['store'] as String?,
    );
  }

  /// A real store subscription the screen can describe (plan and date).
  bool get hasPlanDetails => productId != null && state != 'alpha';
}
