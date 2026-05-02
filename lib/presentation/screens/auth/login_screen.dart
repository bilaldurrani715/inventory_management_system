import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:uuid/uuid.dart';

enum AuthMode { login, selecting, createNew, restore }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();

  AuthMode mode = AuthMode.login;
  bool loading = true;
  bool isSyncing = false;
  bool _obscurePassword = true;
  String? error;

  @override
  void dispose() {
    passCtrl.dispose();
    confirmCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _checkAccount();
  }

  Future<void> _checkAccount() async {
    final hasPass = await UserDao.hasPassword();
    final hasBus = await DatabaseHelper.instance.hasBusiness();

    if (mounted) {
      setState(() {
        // 🔥 If no password OR no business → Setup mode
        mode = (hasPass && hasBus) ? AuthMode.login : AuthMode.selecting;
      });
    }

    /*
    if (hasPass && hasBus) {
      canBiometric = await UserDao.canCheckBiometrics();
      if (canBiometric && mounted) {
        _handleBiometric();
      }
    }
    */
    
    if (mounted) {
      setState(() => loading = false);
    }
  }


  Future<void> _submit() async {
    final pass = passCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();

    if (pass.isEmpty) {
      setState(() => error = 'Please enter a password');
      return;
    }

    if (mode == AuthMode.createNew) {
      if (pass != confirm) {
        setState(() => error = 'Passwords do not match');
        return;
      }
      setState(() => isSyncing = true); // Using as saving state
      
      await UserDao.savePassword(pass);

      // 🔥 CREATE INITIAL ADMIN AND BUSINESS DATA HERE (Delayed from DatabaseHelper)
      final db = await DatabaseHelper.instance.database;
      final now = DateTime.now().toIso8601String();
      
      await db.insert('users', {
        'id': 1,
        'phone': '0000000000',
        'name': 'Admin',
        'created_at': now,
        'uuid': const Uuid().v4(),
        'updated_at': now,
        'is_synced': 0,
      });

      await db.insert('businesses', {
        'id': 1,
        'user_id': 1,
        'name': 'My Business',
        'created_at': now,
        'uuid': const Uuid().v4(),
        'updated_at': now,
        'is_synced': 0,
      });

      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } else if (mode == AuthMode.login) {
      final ok = await UserDao.login(pass);
      if (!ok) {
        setState(() => error = 'Invalid Password');
        return;
      }
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
    } else if (mode == AuthMode.restore) {
      setState(() => isSyncing = true);
      try {
        late final String? remotePass;
        int retries = 0;
        bool success = false;
        
        while (retries < 3 && !success) {
          try {
            final response = await Supabase.instance.client
                .from('app_settings')
                .select('password')
                .limit(1)
                .maybeSingle();
            remotePass = response?['password']?.toString();
            success = true;
          } catch (e) {
            retries++;
            if (retries >= 3) rethrow;
            await Future.delayed(Duration(milliseconds: 500 * retries));
          }
        }

        if (remotePass == pass) {
          await UserDao.savePassword(pass);
          
          // 🔥 Wipe default local tables before restore to prevent duplicates (e.g. My Business #1)
          await DatabaseHelper.instance.clearLocalDataExceptSettings();
          
          // 🔥 Use forceFullDownload to ensure ALL patterns/data are pulled on restore
          await CloudSyncService().pullChanges(forceFullDownload: true);

          if (!mounted) return;
          Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
        } else {
          setState(() {
            error = remotePass == null ? 'No Cloud Database found' : 'Incorrect Password for Cloud Database';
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
  }

  String _getTitle() {
    switch (mode) {
      case AuthMode.login: return 'Enter Password';
      case AuthMode.selecting: return 'Welcome';
      case AuthMode.createNew: return 'Create Password';
      case AuthMode.restore: return 'Restore Database';
    }
  }

  String _getSubtitle() {
    switch (mode) {
      case AuthMode.login: return 'Enter your password to login';
      case AuthMode.selecting: return 'Would you like to restore an existing database or create a new one?';
      case AuthMode.createNew: return 'Create a password to secure your system';
      case AuthMode.restore: return 'Enter your existing password to restore your database from the Cloud';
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
                    controller: passCtrl,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword ? Icons.visibility : Icons.visibility_off,
                          color: AppColors.textLight,
                        ),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
  
                  if (mode == AuthMode.createNew) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility : Icons.visibility_off,
                            color: AppColors.textLight,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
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
                          passCtrl.clear();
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
