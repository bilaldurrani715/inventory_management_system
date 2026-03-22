import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';

class AppPinDialog {
  AppPinDialog._();

  static Future<bool> confirm(BuildContext context) async {
    final hasPin = await UserDao.hasPin();
    if (!hasPin) return true;

    final ctrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final textTheme = Theme.of(dialogContext).textTheme;

        return AlertDialog(
          title: Text(
            'Enter PIN',
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: AppTextField(
            controller: ctrl,
            label: '4-Digit PIN',
            obscureText: true,
            keyboardType: TextInputType.number,
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final ok =
                await UserDao.login(ctrl.text.trim());

                Navigator.pop(dialogContext, ok);
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    ctrl.dispose();

    return result == true;
  }
}
