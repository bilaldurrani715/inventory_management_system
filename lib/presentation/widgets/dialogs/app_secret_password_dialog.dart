import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

class AppSecretPasswordDialog {
  AppSecretPasswordDialog._();

  static Future<bool> confirm(BuildContext context) async {
    final secretPass = await UserDao.getActiveUserSecretPassword();

    if (secretPass == null || secretPass.trim().isEmpty) {
      if (!context.mounted) return false;
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc?.setSecretPassFirst ??
                'Please set your personal Secret Code in Settings > Security or Profile first.',
          ),
        ),
      );
      return false;
    }

    if (!context.mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _SecretPasswordDialogContent(secretPass: secretPass.trim()),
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
  bool _obscureText = true;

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
    final loc = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(
        loc?.enterSecretPass ?? 'Enter Secret Password',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
      content: AppTextField(
        controller: _ctrl,
        label: loc?.password ?? 'Password',
        obscureText: _obscureText,
        suffixIcon: IconButton(
          icon: Icon(
            _obscureText ? Icons.visibility_off : Icons.visibility,
          ),
          onPressed: () {
            setState(() {
              _obscureText = !_obscureText;
            });
          },
        ),
        keyboardType: TextInputType.text,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(loc?.cancel ?? 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(loc?.verify ?? 'Confirm'),
        ),
      ],
    );
  }

  void _submit() {
    final loc = AppLocalizations.of(context);
    if (_ctrl.text.trim() == widget.secretPass) {
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc?.incorrectPass ?? 'Incorrect password!')),
      );
    }
  }
}
