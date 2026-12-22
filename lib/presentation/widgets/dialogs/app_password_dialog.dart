import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/animated_dialog.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';

class AppPasswordDialog {
  AppPasswordDialog._();

  static Future<bool> confirm(BuildContext context) async {
    final hasPassword = await UserDao.hasPassword();
    if (!hasPassword) return true;

    if (!context.mounted) return false;

    final result = await showAnimatedDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const _PasswordDialogContent(),
    );

    return result == true;
  }
}

class _PasswordDialogContent extends StatefulWidget {
  const _PasswordDialogContent();

  @override
  State<_PasswordDialogContent> createState() => _PasswordDialogContentState();
}

class _PasswordDialogContentState extends State<_PasswordDialogContent> {
  late final TextEditingController _ctrl;
  bool _loading = false;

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
        'Enter Password',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      content: AppTextField(
        controller: _ctrl,
        label: 'Password',
        obscureText: true,
        keyboardType: TextInputType.text,
        enabled: !_loading,
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirm'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final ok = await UserDao.login(_ctrl.text.trim());
      if (mounted) {
        Navigator.pop(context, ok);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}
