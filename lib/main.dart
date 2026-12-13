import 'dart:async';
import 'dart:io' show Platform;

import 'package:ai_forma/core/bindings/initial_binding.dart';
import 'package:ai_forma/core/constants/app_strings.dart';
import 'package:ai_forma/core/services/billing/billing_config.dart';
import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/services/billing/revenuecat_billing_gateway.dart';
import 'package:ai_forma/core/services/push_notification_service.dart';
import 'package:ai_forma/core/storage/auth_storage.dart';
import 'package:ai_forma/core/theme/app_theme.dart';
import 'package:ai_forma/core/widgets/app_error_widget.dart';
import 'package:ai_forma/core/widgets/app_snackbar.dart';
import 'package:ai_forma/firebase_options.dart';
import 'package:ai_forma/routes/app_routes.dart';
import 'package:ai_forma/routes/routes_name.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:ai_forma/core/material.dart';
import 'package:flutter_devlog/flutter_devlog.dart';
import 'package:get/get.dart';

/// Configure RevenueCat before the app starts. A stored user is passed as
/// the app user id so no anonymous RevenueCat user is created. Any failure
/// leaves billing unconfigured: the subscription screen then says
/// subscriptions are unavailable, and nothing else is affected.
Future<void> _configureBilling() async {
  final gateway = RevenueCatBillingGateway();
  String? appUserId;
  try {
    final key = resolveRevenueCatKey(
      fromEnvironment: revenueCatKeyFromEnvironment,
      isAndroid: Platform.isAndroid,
    );
    appUserId = (await AuthStorage.getUser())?.id.toString();
    await gateway.configure(key, appUserId: appUserId);
  } catch (error, stack) {
    if (Firebase.apps.isNotEmpty) {
      FirebaseCrashlytics.instance.recordError(error, stack, reason: 'billing configure');
    }
  }
  Get.put<BillingGateway>(gateway, permanent: true);
  InitialBinding.billingAppUserId = gateway.isConfigured ? appUserId : null;
}

void main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Ensure fresh install clears lingering iOS Keychain credentials
      await AuthStorage.ensureCleanInstall();

      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      _setupErrorHandlers();

      await _configureBilling();

      // Initialize core persistent dependencies
      InitialBinding.init();

      // Initialize Firebase Push Notifications & FCM Token Registration
      PushNotificationService.instance.initialize();

      runApp(const AiFormaApp());
    },
    (error, stack) {
      debugPrint('*** ROOT ZONE CRITICAL ERROR ***: $error');
      debugPrint('$stack');
      try {
        if (Firebase.apps.isNotEmpty) {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        }
      } catch (e) {
        debugPrint('Could not log error to Crashlytics: $e');
      }
      DevLog.error(
        'Zoned Root Exception: $error',
        tag: 'RootZone',
        error: error,
        stackTrace: stack,
      );
    },
  );
}

/// Configure global Flutter and platform error handlers
void _setupErrorHandlers() {
  // Pass all uncaught synchronous Flutter framework errors to Crashlytics
  FlutterError.onError = (FlutterErrorDetails details) {
    try {
      if (Firebase.apps.isNotEmpty) {
        FirebaseCrashlytics.instance.recordFlutterFatalError(details);
      }
    } catch (_) {}
    DevLog.error(
      'Flutter Framework Error: ${details.exceptionAsString()}',
      tag: 'FlutterError',
      error: details.exception,
      stackTrace: details.stack,
    );
  };

  // Pass all uncaught asynchronous platform errors to Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    try {
      if (Firebase.apps.isNotEmpty) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      }
    } catch (_) {}
    DevLog.error(
      'Platform Async Error: $error',
      tag: 'PlatformDispatcher',
      error: error,
      stackTrace: stack,
    );
    return true; // Return true to prevent crashing/terminating the application
  };

  // Prevent red/grey screen of death in UI by rendering readable on-screen banner
  ErrorWidget.builder = (details) => AppErrorWidget(details: details);
}

class AiFormaApp extends StatelessWidget {
  const AiFormaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      scaffoldMessengerKey: AppSnackbar.messengerKey,
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialBinding: InitialBinding(),
      initialRoute: RoutesName.splash,
      getPages: AppRoutes.pages,
      // Root Scaffold that hosts every snackbar. ScaffoldMessenger only
      // renders snackbars on its outermost Scaffold, so they now sit at the
      // very bottom of the screen (over the shell's bottom nav bar and above
      // bottom sheets) instead of above each page's bottomNavigationBar.
      builder: (context, child) => Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
