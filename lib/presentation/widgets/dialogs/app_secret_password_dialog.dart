import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';

class AppSecretPasswordDialog {
  AppSecretPasswordDialog._();

  static Future<bool> confirm(BuildContext context) async {
    final businessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final secretPass = settings?['secret_password'] ?? '';

    if (secretPass.isEmpty) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set a secret password in Business Settings first.')),
      );
      return false;
    }

    if (!context.mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SecretPasswordDialogContent(secretPass: secretPass),
    );

    return result == true;
  }
}

class _SecretPasswordDialogContent extends StatefulWidget {
  final String secretPass;
  const _SecretPasswordDialogContent({required this.secretPass});

  @override
  State<_SecretPasswordDialogContent> createState() => _SecretPasswordDialogContentState();
}

class _SecretPasswordDialogContentState extends State<_SecretPasswordDialogContent> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: Text(
        'Enter Secret Password',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      content: AppTextField(
        controller: _ctrl,
        label: 'Password',
        obscureText: true,
        keyboardType: TextInputType.text,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Confirm'),
        ),
      ],
    );
  }

  void _submit() {
    if (_ctrl.text.trim() == widget.secretPass) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Incorrect password!')),
      );
    }
  }
}
