import 'package:ai_forma/core/network/dio_client.dart';
import 'package:ai_forma/core/services/billing/billing_service.dart';
import 'package:ai_forma/features/auth/controllers/user_controller.dart';
import 'package:ai_forma/features/profile/controllers/subscription_controller.dart';
import 'package:ai_forma/features/profile/repositories/billing_repository.dart';
import 'package:get/get.dart';

class SubscriptionBinding extends Bindings {
  @override
  void dependencies() {
    Get.put(
      SubscriptionController(
        Get.find<BillingService>().gateway,
        BillingRepository(Get.find<DioClient>()),
        Get.find<UserController>(),
      ),
    );
  }
}
