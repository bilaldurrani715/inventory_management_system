import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:uuid/uuid.dart';

enum AuthMode {
  emailLogin,
  emailSignup,
  createPin,
  localLogin,
  selecting,
  createNew,
  restore,
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();

  AuthMode mode = AuthMode.localLogin;
  bool loading = true;
  bool isSyncing = false;
  bool _obscurePassword = true;
  String? error;

  @override
  void dispose() {
    emailCtrl.dispose();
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
    final hasPin = await UserDao.hasPassword();
    final hasBus = await DatabaseHelper.instance.hasBusiness();
    final session = Supabase.instance.client.auth.currentSession;

    if (mounted) {
      setState(() {
        if (session == null) {
          // No active Supabase session
          mode = AuthMode.emailLogin;
        } else if (!hasPin) {
          // Logged into Supabase, but no local PIN yet
          mode = AuthMode.createPin;
        } else if (!hasBus) {
          // Logged in, has PIN, but hasn't created/restored a business yet
          mode = AuthMode.selecting;
        } else {
          // Normal local offline login
          mode = AuthMode.localLogin;
        }
        loading = false;
        error = null;
        passCtrl.clear();
        confirmCtrl.clear();
      });
    }
  }

  Future<void> _submit() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();

    setState(() => error = null);

    try {
      if (mode == AuthMode.emailLogin) {
        if (email.isEmpty || pass.isEmpty) {
          throw 'Please enter email and password';
        }
        setState(() => isSyncing = true);
        await Supabase.instance.client.auth.signInWithPassword(
          email: email,
          password: pass,
        );
        await _checkAccount();
      } else if (mode == AuthMode.emailSignup) {
        if (email.isEmpty || pass.isEmpty) {
          throw 'Please enter email and password';
        }
        if (pass != confirm) {
          throw 'Passwords do not match';
        }
        setState(() => isSyncing = true);
        await Supabase.instance.client.auth.signUp(
          email: email,
          password: pass,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Verification link sent to $email. Please confirm your email before logging in.',
              ),
              duration: const Duration(seconds: 5),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {
            mode = AuthMode.emailLogin;
            passCtrl.clear();
            confirmCtrl.clear();
          });
        }
      } else if (mode == AuthMode.createPin) {
        if (pass.isEmpty) throw 'Please enter a PIN';
        if (pass != confirm) throw 'PINs do not match';
        setState(() => isSyncing = true);
        await UserDao.savePassword(pass);
        await _checkAccount();
      } else if (mode == AuthMode.localLogin) {
        if (pass.isEmpty) throw 'Please enter your local PIN';
        final ok = await UserDao.login(pass);
        if (!ok) throw 'Invalid PIN';
        if (!mounted) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      } else if (mode == AuthMode.createNew) {
        setState(() => isSyncing = true);

        await UserDao.clearActiveBusinessId();

        final db = await DatabaseHelper.instance.database;
        final now = DateTime.now().toIso8601String();
        final user = Supabase.instance.client.auth.currentUser!;

        await db.insert('users', {
          'id': 1,
          'phone': '0000000000',
          'email': user.email,
          'name': 'Admin',
          'role': 'SUPER_ADMIN',
          'assigned_business_id': null,
          'created_at': now,
          'uuid': user.id, // Map Supabase user ID here
          'updated_at': now,
          'is_synced': 0,
        });

        await db.insert('businesses', {
          'id': 1,
          'user_id': user.id, // Supabase Auth UUID
          'name': 'My Business',
          'created_at': now,
          'uuid': const Uuid().v4(),
          'updated_at': now,
          'is_synced': 0,
        });

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      } else if (mode == AuthMode.restore) {
        setState(() => isSyncing = true);
        await UserDao.clearActiveBusinessId();

        final user = Supabase.instance.client.auth.currentUser!;
        String? phone;

        try {
          // Check if profile is already linked on the cloud (e.g. Super Admin or pre-linked staff)
          final remoteMatches = await Supabase.instance.client
              .from('users')
              .select()
              .eq('uuid', user.id);

          if (remoteMatches.isNotEmpty) {
            // Already linked! Bypass prompt and use the linked phone number
            phone = remoteMatches.first['phone'] as String?;
          } else {
            // Not linked yet (e.g., new employee on first restore). Prompt for phone number to link.
            setState(() => isSyncing = false); // Hide loader while showing dialog
            phone = await _showPhonePromptDialog();
            setState(() => isSyncing = true); // Show loader again

            if (phone == null || phone.isEmpty) return;

            // Verify and link on cloud
            final phoneMatches = await Supabase.instance.client
                .from('users')
                .select()
                .eq('phone', phone);

            if (phoneMatches.isEmpty) {
              throw 'No profile found with phone number: $phone';
            }

            // 🔥 IMPORTANT: Before updating the primary key (uuid), check if another row
            // already has this auth UUID (e.g., from a previous failed restore attempt).
            // If so, delete that stale orphan row first to prevent a duplicate key error.
            final existingWithAuthUuid = await Supabase.instance.client
                .from('users')
                .select('uuid, phone')
                .eq('uuid', user.id);

            if (existingWithAuthUuid.isNotEmpty) {
              final existingPhone = existingWithAuthUuid.first['phone'] as String?;
              // Only delete if it's a DIFFERENT record (not the one we want to link)
              if (existingPhone != phone) {
                await Supabase.instance.client
                    .from('users')
                    .delete()
                    .eq('uuid', user.id);
              }
              // If it's the same phone, the UUID is already correct — skip update.
            }

            // Only update if the uuid is not already set to the auth user's ID
            if (existingWithAuthUuid.isEmpty ||
                existingWithAuthUuid.first['phone'] != phone) {
              await Supabase.instance.client
                  .from('users')
                  .update({'uuid': user.id})
                  .eq('phone', phone);
            }
          }
        } catch (e) {
          AppLogger.e('Failed to pre-link user UUID on cloud: $e');
          rethrow;
        }

        // Wipe local tables
        await DatabaseHelper.instance.clearLocalDataExceptSettings();
        // Since RLS is enabled, this will ONLY pull the authenticated user's data!
        await CloudSyncService().pullChanges(forceFullDownload: true);

        // Auto-link profile matching by phone
        final db = await DatabaseHelper.instance.database;
        if (phone != null && phone.isNotEmpty) {
          final res = await db.query('users', where: 'phone = ?', whereArgs: [phone], limit: 1);
          if (res.isNotEmpty) {
            final matchedUser = res.first;
            await DatabaseHelper.instance.updateSync(
              'users',
              {'uuid': user.id},
              where: 'id = ?',
              whereArgs: [matchedUser['id']],
              executor: db,
            );

            // 🔥 KEY FIX: assigned_business_id is a raw integer from the Super Admin's device
            // and is meaningless after a fresh restore. Instead, resolve via the stable UUID.
            final assignedUuid = matchedUser['assigned_business_uuid'] as String?;
            if (assignedUuid != null && assignedUuid.isNotEmpty) {
              final bizRes = await db.query(
                'businesses',
                columns: ['id'],
                where: 'uuid = ?',
                whereArgs: [assignedUuid],
                limit: 1,
              );
              if (bizRes.isNotEmpty) {
                await UserDao.setActiveBusinessId(bizRes.first['id'] as int);
              }
            } else {
              // Fallback: try to use assigned_business_id directly (same-device restore)
              final assignedId = matchedUser['assigned_business_id'] as int?;
              if (assignedId != null) {
                await UserDao.setActiveBusinessId(assignedId);
              }
            }
          }
        } else {
          // Fallback: search profile by uuid
          final res = await db.query('users', where: 'uuid = ?', whereArgs: [user.id], limit: 1);
          if (res.isNotEmpty) {
            final matchedUser = res.first;
            final assignedUuid = matchedUser['assigned_business_uuid'] as String?;
            if (assignedUuid != null && assignedUuid.isNotEmpty) {
              final bizRes = await db.query(
                'businesses',
                columns: ['id'],
                where: 'uuid = ?',
                whereArgs: [assignedUuid],
                limit: 1,
              );
              if (bizRes.isNotEmpty) {
                await UserDao.setActiveBusinessId(bizRes.first['id'] as int);
              }
            } else {
              final assignedId = matchedUser['assigned_business_id'] as int?;
              if (assignedId != null) {
                await UserDao.setActiveBusinessId(assignedId);
              }
            }
          }
        }

        if (!mounted) return;
        Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e
              .toString()
              .replaceAll('AuthException(', '')
              .replaceAll('Exception: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  Future<String?> _showPhonePromptDialog() async {
    final phoneCtrl = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Verify Phone Number'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Please enter the phone number assigned to your account by the administrator to restore your data.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: phoneCtrl,
              decoration: const InputDecoration(
                labelText: 'Phone Number',
                hintText: 'e.g. 03001234567',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, phoneCtrl.text.trim());
            },
            child: const Text('Verify & Restore'),
          ),
        ],
      ),
    );
  }

  String _getTitle() {
    switch (mode) {
      case AuthMode.emailLogin:
        return 'Cloud Login';
      case AuthMode.emailSignup:
        return 'Create Account';
      case AuthMode.createPin:
        return 'Setup Local PIN';
      case AuthMode.localLogin:
        return 'Enter Local PIN';
      case AuthMode.selecting:
        return 'Welcome';
      case AuthMode.createNew:
        return 'Create Business';
      case AuthMode.restore:
        return 'Restore Database';
    }
  }

  String _getSubtitle() {
    switch (mode) {
      case AuthMode.emailLogin:
        return 'Login with your cloud account to sync data';
      case AuthMode.emailSignup:
        return 'Create a new cloud account to backup your data';
      case AuthMode.createPin:
        return 'Create a local PIN for offline access to this device';
      case AuthMode.localLogin:
        return 'Enter your offline PIN to access the app';
      case AuthMode.selecting:
        return 'Would you like to restore an existing database or create a new one?';
      case AuthMode.createNew:
        return 'Initialize a new business in the cloud';
      case AuthMode.restore:
        return 'Download your business data from the cloud';
    }
  }

  String _getButtonText() {
    switch (mode) {
      case AuthMode.emailLogin:
        return 'Login';
      case AuthMode.emailSignup:
        return 'Sign Up';
      case AuthMode.createPin:
        return 'Set PIN';
      case AuthMode.localLogin:
        return 'Unlock App';
      case AuthMode.createNew:
        return 'Confirm & Create';
      case AuthMode.restore:
        return 'Start Restore';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
                  color: AppColors.border.withValues(alpha: 0.3),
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
                      child: const Text(
                        'Restore Database from Cloud',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () =>
                          setState(() => mode = AuthMode.createNew),
                      child: const Text(
                        'Create New Database',
                        style: TextStyle(fontSize: 16),
                      ),
                    ),
                  ),
                ] else ...[
                  if (mode == AuthMode.emailLogin ||
                      mode == AuthMode.emailSignup) ...[
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (mode != AuthMode.createNew && mode != AuthMode.restore)
                    TextField(
                      controller: passCtrl,
                      obscureText: _obscurePassword,
                      keyboardType:
                          (mode == AuthMode.localLogin ||
                              mode == AuthMode.createPin)
                          ? TextInputType.number
                          : TextInputType.text,
                      decoration: InputDecoration(
                        labelText:
                            (mode == AuthMode.localLogin ||
                                mode == AuthMode.createPin)
                            ? 'PIN'
                            : 'Password',
                        prefixIcon: const Icon(Icons.lock),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: AppColors.textLight,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),

                  if (mode == AuthMode.emailSignup ||
                      mode == AuthMode.createPin) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: _obscurePassword,
                      keyboardType: mode == AuthMode.createPin
                          ? TextInputType.number
                          : TextInputType.text,
                      decoration: InputDecoration(
                        labelText: mode == AuthMode.createPin
                            ? 'Confirm PIN'
                            : 'Confirm Password',
                        prefixIcon: const Icon(Icons.lock_outline),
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
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _getButtonText(),
                              style: const TextStyle(fontSize: 16),
                            ),
                    ),
                  ),

                  if (mode == AuthMode.emailLogin) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            error = null;
                            mode = AuthMode.emailSignup;
                          });
                        },
                        child: const Text('Need an account? Sign Up'),
                      ),
                    ),
                  ],
                  if (mode == AuthMode.emailSignup) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            error = null;
                            mode = AuthMode.emailLogin;
                          });
                        },
                        child: const Text('Already have an account? Login'),
                      ),
                    ),
                  ],
                  if (mode == AuthMode.createNew ||
                      mode == AuthMode.restore) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            error = null;
                            mode = AuthMode.selecting;
                          });
                        },
                        child: const Text('Back'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
