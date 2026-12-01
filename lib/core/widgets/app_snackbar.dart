import 'package:ai_forma/core/material.dart';

enum AppSnackbarType { success, error, warning, info }

/// Shows the native Material snackbar as a full-width bar at the bottom of
/// the screen. Errors use a red background; every other type uses the
/// default theme colours.
abstract final class AppSnackbar {
  /// Global ScaffoldMessengerKey registered with [GetMaterialApp]
  /// to enable displaying snackbars without requiring BuildContext.
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static void showSuccess(
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(message: message, type: AppSnackbarType.success, duration: duration);

  static void showError(
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 4),
  }) => show(message: message, type: AppSnackbarType.error, duration: duration);

  static void showWarning(
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(message: message, type: AppSnackbarType.warning, duration: duration);

  static void showInfo(
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 3),
  }) => show(message: message, type: AppSnackbarType.info, duration: duration);

  /// [title] is accepted for call-site compatibility but not displayed.
  static void show({
    required String message,
    String? title,
    AppSnackbarType type = AppSnackbarType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final state = messengerKey.currentState;
    if (state == null) {
      debugPrint('[AppSnackbar] ScaffoldMessengerState is null: $message');
      return;
    }

    state
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.fixed,
          duration: duration,
          backgroundColor:
              type == AppSnackbarType.error ? Colors.red.shade700 : null,
        ),
      );
  }
}
