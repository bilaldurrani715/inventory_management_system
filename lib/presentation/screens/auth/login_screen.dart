import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final pinCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();

  bool hasAccount = false;
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _checkAccount();
  }

  Future<void> _checkAccount() async {
    hasAccount = await UserDao.hasPin();
    setState(() => loading = false);
  }

  Future<void> _submit() async {
    final pin = pinCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();

    if (pin.length != 4) {
      setState(() => error = 'Enter 4-digit PIN');
      return;
    }

    if (!hasAccount) {
      if (pin != confirm) {
        setState(() => error = 'PIN does not match');
        return;
      }
      await UserDao.savePin(pin);
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } else {
      final ok = await UserDao.login(pin);
      if (!ok) {
        setState(() => error = 'Invalid PIN');
        return;
      }
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: Container(
          width: 420,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.border.withOpacity(0.3),
                blurRadius: 12,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasAccount ? 'Enter PIN' : 'Create PIN',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasAccount
                    ? 'Enter your 4-digit PIN to login'
                    : 'Create a 4-digit PIN to secure your system',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textLight,
                ),
              ),
              const SizedBox(height: 24),

              TextField(
                controller: pinCtrl,
                obscureText: true,
                maxLength: 4,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: '4-Digit PIN',
                  prefixIcon: Icon(Icons.lock),
                ),
              ),

              if (!hasAccount) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Confirm PIN',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                ),
              ],

              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _submit,
                  child: Text(
                    hasAccount ? 'Login' : 'Register',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
