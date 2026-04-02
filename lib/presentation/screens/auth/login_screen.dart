import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

enum AuthMode { login, selecting, createNew, restore }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final pinCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();

  AuthMode mode = AuthMode.login;
  bool loading = true;
  bool isSyncing = false;
  bool canBiometric = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _checkAccount();
  }

  Future<void> _checkAccount() async {
    final hasAccount = await UserDao.hasPin();
    mode = hasAccount ? AuthMode.login : AuthMode.selecting;
    
    if (mode == AuthMode.login) {
      canBiometric = await UserDao.canCheckBiometrics();
      if (canBiometric) {
        _handleBiometric();
      }
    }
    
    setState(() => loading = false);
  }

  Future<void> _handleBiometric() async {
    final authenticated = await UserDao.authenticateWithBiometrics();
    if (authenticated && mounted) {
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    }
  }

  Future<void> _submit() async {
    final pin = pinCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();

    if (pin.length != 4) {
      setState(() => error = 'Enter 4-digit PIN');
      return;
    }

    if (mode == AuthMode.createNew) {
      if (pin != confirm) {
        setState(() => error = 'PIN does not match');
        return;
      }
      await UserDao.savePin(pin);
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } else if (mode == AuthMode.login) {
      final ok = await UserDao.login(pin);
      if (!ok) {
        setState(() => error = 'Invalid PIN');
        return;
      }
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } else if (mode == AuthMode.restore) {
      setState(() => isSyncing = true);
      try {
        final response = await Supabase.instance.client
            .from('app_settings')
            .select('pin')
            .limit(1)
            .maybeSingle();

        final remotePin = response?['pin']?.toString();

        if (remotePin == pin) {
          await UserDao.savePin(pin);
          
          // 🔥 Wipe default local tables before restore to prevent duplicates (e.g. My Business #1)
          await DatabaseHelper.instance.clearLocalDataExceptSettings();
          
          // 🔥 Use forceFullDownload to ensure ALL patterns/data are pulled on restore
          await CloudSyncService().pullChanges(forceFullDownload: true);

          if (!mounted) return;
          Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
        } else {
          setState(() {
            error = remotePin == null ? 'No Cloud Database found' : 'Incorrect PIN for Cloud Database';
            isSyncing = false;
          });
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          error = 'Error connecting to Cloud: $e';
          isSyncing = false;
        });
        debugPrint('Auth Error: $error');
      }
    }
    
    if (error != null && !isSyncing) {
      debugPrint('Validation Error: $error');
    }
  }

  String _getTitle() {
    switch (mode) {
      case AuthMode.login: return 'Enter PIN';
      case AuthMode.selecting: return 'Welcome';
      case AuthMode.createNew: return 'Create PIN';
      case AuthMode.restore: return 'Restore Database';
    }
  }

  String _getSubtitle() {
    switch (mode) {
      case AuthMode.login: return 'Enter your 4-digit PIN to login';
      case AuthMode.selecting: return 'Would you like to restore an existing database or create a new one?';
      case AuthMode.createNew: return 'Create a 4-digit PIN to secure your system';
      case AuthMode.restore: return 'Enter your existing 4-digit PIN to restore your database from the Cloud';
    }
  }

  String _getButtonText() {
    switch (mode) {
      case AuthMode.login: return 'Login';
      case AuthMode.createNew: return 'Create Database';
      case AuthMode.restore: return 'Restore from Cloud';
      default: return '';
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
        child: SingleChildScrollView(
          child: Container(
            width: 420,
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.9,
            ),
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
                  _getTitle(),
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _getSubtitle(),
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textLight,
                  ),
                ),
                const SizedBox(height: 24),
  
                if (mode == AuthMode.selecting) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => setState(() => mode = AuthMode.restore),
                      child: const Text('Restore Database from Cloud', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => setState(() => mode = AuthMode.createNew),
                      child: const Text('Create New Database', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: '4-Digit PIN',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: (mode == AuthMode.login && canBiometric)
                          ? IconButton(
                              icon: const Icon(Icons.fingerprint, color: AppColors.primary),
                              onPressed: _handleBiometric,
                            )
                          : null,
                    ),
                  ),
  
                  if (mode == AuthMode.createNew) ...[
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
                      onPressed: isSyncing ? null : _submit,
                      child: isSyncing
                          ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(
                              _getButtonText(),
                              style: const TextStyle(fontSize: 16),
                            ),
                    ),
                  ),
                  
                  if (mode == AuthMode.createNew || mode == AuthMode.restore) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          pinCtrl.clear();
                          confirmCtrl.clear();
                          setState(() {
                            error = null;
                            mode = AuthMode.selecting;
                          });
                        },
                        child: const Text('Back'),
                      ),
                    ),
                  ]
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
