import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/animated_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';

class AppConfirmDialog {
  AppConfirmDialog._();

  /// 🔥 Generic confirm
  static Future<bool> show({
    required BuildContext context,
    required String title,
    required String message,
    String confirmText = 'Confirm',
    String cancelText = 'Cancel',
    IconData? icon,
    Color? confirmColor,
  }) async {
    final result = await showAnimatedDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: scheme.primary),
                const SizedBox(width: 8),
              ],
              Expanded(child: Text(title)),
            ],
          ),
          content: Text(message),
          actions: [
            AppButton(
              text: cancelText,
              variant: AppButtonVariant.text,
              onPressed: () => Navigator.pop(context, false),
            ),
            AppButton(
              text: confirmText,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  /// 🔥 Preconfigured dangerous action
  static Future<bool> danger(
    BuildContext context, {
    required String title,
    required String message,
    String confirmText = 'Delete',
  }) {
    return show(
      context: context,
      // context,
      title: title,
      message: message,
      confirmText: confirmText,
      confirmColor: Theme.of(context).colorScheme.error,
    );
  }
}
