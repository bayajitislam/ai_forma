import 'package:ai_forma/core/network/dio_client.dart';
import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/services/billing/billing_service.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:get/get.dart';

/// Global initial bindings registered for core services across the application.
class InitialBinding extends Bindings {
  /// The RevenueCat app user id the SDK was configured with at startup.
  static String? billingAppUserId;

  @override
  void dependencies() {
    init();
  }

  /// Initialize core dependencies permanently.
  static void init() {
    if (!Get.isRegistered<DioClient>()) {
      Get.put(DioClient(), permanent: true);
    }
    if (!Get.isRegistered<UserController>()) {
      Get.put(UserController(Get.find<DioClient>()), permanent: true);
    }
    if (Get.isRegistered<BillingGateway>() && !Get.isRegistered<BillingService>()) {
      Get.put(
        BillingService(
          Get.find<BillingGateway>(),
          Get.find<UserController>(),
          configuredAppUserId: billingAppUserId,
        ),
        permanent: true,
      ).start();
    }
  }
}
