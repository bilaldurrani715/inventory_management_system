import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/core/config/supabase_config.dart';
import 'package:inventory_management_system/services/app_control_service.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';

enum AuthMode {
  emailLogin,
  emailSignup,
  createPin,
  localLogin,
  selecting,
  createNew,
  restore,
  updatePassword,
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
  double _syncProgress = 0.0;
  String _syncStatus = '';
  int _syncCount = 0;
  bool _obscurePassword = true;
  String? error;
  late final StreamSubscription<AuthState> _authSubscription;
  final _pinFocusNode = FocusNode();
  final _confirmPinFocusNode = FocusNode();

  bool _hasCloudSuperAdmin = false;

  @override
  void dispose() {
    _authSubscription.cancel();
    _pinFocusNode.dispose();
    _confirmPinFocusNode.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    confirmCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _checkIfSuperAdminExists();
    _checkAccount();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        if (mounted) {
          setState(() {
            mode = AuthMode.updatePassword;
            error = null;
            passCtrl.clear();
            confirmCtrl.clear();
          });
        }
      }
    });
  }

  Future<void> _checkIfSuperAdminExists() async {
    try {
      final res = await Supabase.instance.client.rpc('check_has_super_admin');
      if (mounted) {
        setState(() {
          _hasCloudSuperAdmin = res == true;
        });
      }
    } catch (e) {
      AppLogger.w('Check super admin rpc error: $e');
    }
  }

  Future<void> _checkAccount() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;

      if (session == null) {
        await _checkIfSuperAdminExists();
        if (mounted) {
          setState(() {
            mode = AuthMode.emailLogin;
            loading = false;
            error = null;
            passCtrl.clear();
            confirmCtrl.clear();
          });
        }
        return;
      }

      // 🔄 Ensure authenticated user is synced locally with their latest profile and role
      await UserDao.syncCurrentUserFromCloud();

      final hasBus = await DatabaseHelper.instance.hasBusiness();
      if (!hasBus) {
        try {
          var remoteMatches = await Supabase.instance.client
              .from('users')
              .select()
              .eq('uuid', session.user.id);
          
          if (remoteMatches.isEmpty && session.user.email != null) {
            remoteMatches = await Supabase.instance.client
                .from('users')
                .select()
                .ilike('email', session.user.email!);
          }
          
          if (remoteMatches.isNotEmpty) {
            mode = AuthMode.restore;
          } else {
            // 🛡️ SECURITY: Check if a Super Admin is already configured in the cloud
            final hasSuperAdmin = await Supabase.instance.client.rpc('check_has_super_admin');

            if (hasSuperAdmin == true) {
              await Supabase.instance.client.auth.signOut();
              throw 'Access Denied: A Super Admin is already configured for this system. Only pre-registered staff accounts can access the application. Please contact your administrator.';
            } else {
              // No Super Admin exists yet. First registrant becomes Super Admin.
              mode = AuthMode.createNew;
            }
          }

          if (mounted) {
            setState(() {
              loading = false;
            });
          }
          await _submit();
        } catch (e) {
          AppLogger.e('Failed to check remote business: $e');
          if (mounted) {
            setState(() {
              error = '$e';
              loading = false;
            });
          }
        }
        return;
      }

      final hasPin = await UserDao.hasPassword();
      if (!hasPin) {
        if (mounted) {
          setState(() {
            mode = AuthMode.createPin;
            loading = false;
            error = null;
            passCtrl.clear();
            confirmCtrl.clear();
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _pinFocusNode.requestFocus();
          });
        }
        // Check if user is blocked remotely in the background
        UserDao.checkRemoteUserBlockedStatus();
      } else {
        if (mounted) {
          setState(() {
            mode = AuthMode.localLogin;
            loading = false;
            error = null;
            passCtrl.clear();
            confirmCtrl.clear();
          });
        }
      }
    } catch (e) {
      AppLogger.e('Error during _checkAccount: $e', e);
      if (mounted) {
        setState(() {
          mode = AuthMode.emailLogin;
          loading = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text.trim();
    final confirm = confirmCtrl.text.trim();

    setState(() => error = null);

    try {
      final appControl = await AppControlService.instance.checkStatus();
      if (appControl.isBlocked) {
        throw appControl.message;
      }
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

        // 🛡️ STRICT RULE 2: No signup allowed if a Super Admin already exists in the users table
        final hasSuperAdmin = await Supabase.instance.client.rpc('check_has_super_admin');
        if (hasSuperAdmin == true) {
          await Supabase.instance.client.auth.signOut();
          throw 'Registration is closed. A Super Admin is already configured. Only administrators can create new staff accounts.';
        }

        final res = await Supabase.instance.client.auth.signUp(
          email: email,
          password: pass,
        );
        if (res.session == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Confirmation email sent. Please check your inbox.',
                ),
                backgroundColor: Colors.green,
              ),
            );
            setState(() {
              mode = AuthMode.emailLogin;
              passCtrl.clear();
              confirmCtrl.clear();
            });
          }
          return;
        }
        await _checkAccount();
      } else if (mode == AuthMode.updatePassword) {
        if (pass.isEmpty) throw 'Please enter a new password';
        if (pass != confirm) throw 'Passwords do not match';
        setState(() => isSyncing = true);
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(password: pass),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(AppLocalizations.of(context)?.passwordUpdatedSuccessfully ?? 'Password updated successfully!'),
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
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.dashboard, (route) => false);
      } else if (mode == AuthMode.localLogin) {
        if (pass.isEmpty) throw 'Please enter your local PIN';
        setState(() => isSyncing = true);

        if (await UserDao.isCurrentUserBlocked()) {
          throw 'Your account has been blocked by the administrator. Please contact your Super Admin to restore access.';
        }

        final ok = await UserDao.login(pass);
        if (!ok) throw 'Invalid PIN';

        // 🔒 Refresh remote blocked status in the background without blocking UI navigation
        UserDao.checkRemoteUserBlockedStatus().catchError((_) => false);

        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.dashboard, (route) => false);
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
          'is_synced': 1,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        // 🛡️ Immediately register Super Admin in cloud users table
        try {
          await Supabase.instance.client.from('users').upsert({
            'uuid': user.id,
            'email': user.email,
            'name': 'Admin',
            'role': 'SUPER_ADMIN',
            'assigned_business_id': null,
            'is_blocked': 0,
            'created_at': now,
            'updated_at': now,
            'is_synced': 1,
            'is_deleted': 0,
          });
        } catch (e) {
          AppLogger.w('Cloud super admin register note: $e');
        }

        final bizUuid = const Uuid().v4();
        await db.insert('businesses', {
          'id': 1,
          'user_id': user.id, // Supabase Auth UUID
          'name': 'My Business',
          'created_at': now,
          'uuid': bizUuid,
          'updated_at': now,
          'is_synced': 1,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        // 🛡️ Immediately register Business in cloud businesses table
        try {
          await Supabase.instance.client.from('businesses').upsert({
            'uuid': bizUuid,
            'name': 'My Business',
            'user_id': user.id,
            'created_at': now,
            'updated_at': now,
            'is_synced': 1,
            'is_deleted': 0,
          });
        } catch (e) {
          AppLogger.w('Cloud business register note: $e');
        }

        // Clear any old/ghost PIN data and always require setting a PIN on this device
        await UserDao.clearAllPinData();
        if (mounted) {
          setState(() {
            mode = AuthMode.createPin;
            isSyncing = false;
            loading = false;
            passCtrl.clear();
            confirmCtrl.clear();
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _pinFocusNode.requestFocus();
          });
        }
        return;
      } else if (mode == AuthMode.restore) {
        setState(() {
          isSyncing = true;
          _syncProgress = 0.02;
          _syncStatus = 'Connecting to cloud...';
          _syncCount = 0;
        });
        await UserDao.clearActiveBusinessId();

        final user = Supabase.instance.client.auth.currentUser!;
        String? phone;

        try {
          setState(() {
            _syncProgress = 0.05;
            _syncStatus = 'Verifying cloud account...';
          });
          // Check if profile is already linked on the cloud (by UUID or email)
          var remoteMatches = await Supabase.instance.client
              .from('users')
              .select()
              .eq('uuid', user.id);

          if (remoteMatches.isEmpty && user.email != null) {
            remoteMatches = await Supabase.instance.client
                .from('users')
                .select()
                .ilike('email', user.email!);
          }

          if (remoteMatches.isNotEmpty) {
            final remoteUser = remoteMatches.first;
            if ((remoteUser['is_blocked'] as int? ?? 0) == 1) {
              await Supabase.instance.client.auth.signOut();
              throw 'Your account has been blocked by the administrator. Please contact your admin.';
            }
            phone = remoteUser['phone'] as String?;
          } else {
            throw 'No backup found in the cloud for this account. Please contact your administrator.';
          }
        } catch (e) {
          AppLogger.e('Failed to pre-link user UUID on cloud: $e');
          rethrow;
        }

        setState(() {
          _syncProgress = 0.08;
          _syncStatus = 'Preparing local database...';
        });
        // Wipe local tables
        await DatabaseHelper.instance.clearLocalDataExceptSettings();
        
        setState(() {
          _syncProgress = 0.10;
          _syncStatus = 'Downloading data from cloud...';
        });

        // Pull latest cloud data
        await CloudSyncService().pullChanges(
          forceFullDownload: true,
          onProgress: (table, idx, total, count) {
            if (mounted) {
              final double base = 0.10;
              final double span = 0.82; // 10% to 92%
              final double p = total > 0 ? (idx / total) : 0.0;
              final double currentProgress = (base + (p * span)).clamp(0.0, 0.95);

              String cleanStatus;
              if (table == 'parties_balance') {
                cleanStatus = 'Recalculating account balances...';
              } else if (table == 'reconcile_stock') {
                cleanStatus = 'Reconciling inventory stock...';
              } else if (table == 'complete') {
                cleanStatus = 'Download complete!';
              } else {
                final formatted = table
                    .split('_')
                    .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
                    .join(' ');
                cleanStatus = 'Downloading $formatted...';
              }

              setState(() {
                _syncProgress = currentProgress;
                _syncStatus = cleanStatus;
                _syncCount = count;
              });
            }
          },
        );

        setState(() {
          _syncProgress = 0.95;
          _syncStatus = 'Linking user account and business...';
        });

        // Auto-link profile matching by UUID, email, or phone
        final db = await DatabaseHelper.instance.database;
        var res = await db.query('users', where: 'uuid = ?', whereArgs: [user.id], limit: 1);
        
        if (res.isEmpty && user.email != null && user.email!.isNotEmpty) {
          res = await db.query('users', where: 'LOWER(email) = ?', whereArgs: [user.email!.toLowerCase()], limit: 1);
        }
        
        if (res.isEmpty && phone != null && phone.isNotEmpty) {
          res = await db.query('users', where: 'phone = ?', whereArgs: [phone], limit: 1);
        }

        if (res.isNotEmpty) {
          final matchedUser = res.first;
          if ((matchedUser['is_blocked'] as int? ?? 0) == 1) {
            await Supabase.instance.client.auth.signOut();
            throw 'Your account has been blocked by the administrator. Please contact your admin.';
          }

          await DatabaseHelper.instance.updateSync(
            'users',
            {'uuid': user.id},
            where: 'id = ?',
            whereArgs: [matchedUser['id']],
            executor: db,
          );

          // Update cloud users table with this auth UUID as well
          if (user.email != null && user.email!.isNotEmpty) {
            try {
              await Supabase.instance.client
                  .from('users')
                  .update({'uuid': user.id})
                  .ilike('email', user.email!);
            } catch (e) {
              AppLogger.w('Cloud user uuid link note: $e');
            }
          }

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
            } else {
              final allBiz = await db.query('businesses', columns: ['id'], where: 'is_deleted = 0', limit: 1);
              if (allBiz.isNotEmpty) {
                await UserDao.setActiveBusinessId(allBiz.first['id'] as int);
              }
            }
          }
        } else {
          final allBiz = await db.query('businesses', columns: ['id'], where: 'is_deleted = 0', limit: 1);
          if (allBiz.isNotEmpty) {
            await UserDao.setActiveBusinessId(allBiz.first['id'] as int);
          }
        }

        setState(() {
          _syncProgress = 1.0;
          _syncStatus = 'Restore Complete!';
        });

        // 🚀 CRITICAL FIX: On a database restore, ALWAYS require setting up a local PIN
        // for this device so the user is never bypassed into the dashboard without knowing their PIN.
        await UserDao.clearAllPinData();
        if (mounted) {
          setState(() {
            mode = AuthMode.createPin;
            isSyncing = false;
            loading = false;
            passCtrl.clear();
            confirmCtrl.clear();
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _pinFocusNode.requestFocus();
          });
        }
        return;
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
          _syncProgress = 0.0;
          _syncStatus = '';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().replaceAll('Exception: ', '');
          _syncProgress = 0.0;
          _syncStatus = '';
        });
      }
    } finally {
      if (mounted) setState(() => isSyncing = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = emailCtrl.text.trim();
    if (email.isEmpty) {
      if (mounted) {
        setState(() => error = 'Please enter your email to reset password');
      }
      return;
    }
    setState(() {
      error = null;
      isSyncing = true;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'io.supabase.inventory://reset-callback/',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)?.passwordResetLinkSent ?? 'Password reset link sent to your email.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().replaceAll('Exception: ', '');
        });
      }
    } finally {
      if (mounted) {
        setState(() => isSyncing = false);
      }
    }
  }

  String _getTitle() {
    final loc = AppLocalizations.of(context);
    switch (mode) {
      case AuthMode.emailLogin:
        return loc?.cloudLogin ?? 'Cloud Login';
      case AuthMode.emailSignup:
        return loc?.createAccount ?? 'Create Account';
      case AuthMode.createPin:
        return loc?.setupLocalPin ?? 'Setup Local PIN';
      case AuthMode.localLogin:
        return loc?.enterLocalPin ?? 'Enter Local PIN';
      case AuthMode.selecting:
        return loc?.welcome ?? 'Welcome';
      case AuthMode.createNew:
        return loc?.createBusiness ?? 'Create Business';
      case AuthMode.restore:
        return loc?.restoreDatabase ?? 'Restore Database';
      case AuthMode.updatePassword:
        return loc?.updatePassword ?? 'Update Password';
    }
  }

  String _getSubtitle() {
    final loc = AppLocalizations.of(context);
    switch (mode) {
      case AuthMode.emailLogin:
        return loc?.loginWithCloudSubtitle ?? 'Login with your cloud account to sync data';
      case AuthMode.emailSignup:
        return loc?.createCloudAccountSubtitle ?? 'Create a new cloud account to backup your data';
      case AuthMode.createPin:
        return loc?.setupLocalPinSubtitle ?? 'Create a local PIN for offline access to this device';
      case AuthMode.localLogin:
        return loc?.enterLocalPinSubtitle ?? 'Enter your offline PIN to access the app';
      case AuthMode.selecting:
        return loc?.restoreOrCreateSubtitle ?? 'Would you like to restore an existing database or create a new one?';
      case AuthMode.createNew:
        return loc?.initBusinessSubtitle ?? 'Initialize a new business in the cloud';
      case AuthMode.restore:
        return loc?.restoreDatabaseSubtitle ?? 'Download your business data from the cloud';
      case AuthMode.updatePassword:
        return loc?.enterNewPasswordSubtitle ?? 'Enter your new password below';
    }
  }

  String _getButtonText() {
    final loc = AppLocalizations.of(context);
    switch (mode) {
      case AuthMode.emailLogin:
        return loc?.login ?? 'Login';
      case AuthMode.emailSignup:
        return loc?.signUp ?? 'Sign Up';
      case AuthMode.createPin:
        return loc?.setPin ?? 'Set PIN';
      case AuthMode.localLogin:
        return loc?.unlockApp ?? 'Unlock App';
      case AuthMode.createNew:
        return loc?.confirmAndCreate ?? 'Confirm & Create';
      case AuthMode.restore:
        return loc?.startRestore ?? 'Start Restore';
      case AuthMode.updatePassword:
        return loc?.updatePassword ?? 'Update Password';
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
                  'Welcome ${SupabaseConfig.ownerName}',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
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
                const SizedBox(height: 20),

                ValueListenableBuilder<bool>(
                  valueListenable: UserDao.isBlockedNotifier,
                  builder: (context, isBlocked, _) {
                    if (!isBlocked) return const SizedBox.shrink();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade300, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_person, color: Colors.red.shade700, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Account Blocked',
                                  style: TextStyle(
                                    color: Colors.red.shade900,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Your access has been suspended by the Admin. System is locked until unblocked.',
                                  style: TextStyle(
                                    color: Colors.red.shade800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Check Status',
                            icon: const Icon(Icons.refresh, color: Colors.red),
                            onPressed: () async {
                              setState(() => isSyncing = true);
                              await UserDao.checkRemoteUserBlockedStatus();
                              setState(() => isSyncing = false);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),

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
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context)?.email ?? 'Email',
                        prefixIcon: const Icon(Icons.email),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (mode != AuthMode.createNew && mode != AuthMode.restore)
                    TextField(
                      controller: passCtrl,
                      focusNode: _pinFocusNode,
                      autofocus: true,
                      textInputAction: (mode == AuthMode.createPin ||
                              mode == AuthMode.emailSignup ||
                              mode == AuthMode.updatePassword)
                          ? TextInputAction.next
                          : TextInputAction.done,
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
                      onSubmitted: (_) {
                        if (mode == AuthMode.createPin ||
                            mode == AuthMode.emailSignup ||
                            mode == AuthMode.updatePassword) {
                          _confirmPinFocusNode.requestFocus();
                        } else {
                          _submit();
                        }
                      },
                    ),

                  if (mode == AuthMode.emailLogin)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _resetPassword,
                        child: Text(AppLocalizations.of(context)?.forgotPassword ?? 'Forgot Password?'),
                      ),
                    ),

                  if (mode == AuthMode.localLogin)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () async {
                          // Allow user to reset their local PIN using cloud authentication
                          await UserDao.clearAllPinData();
                          if (mounted) {
                            setState(() {
                              mode = AuthMode.emailLogin;
                              error = null;
                              passCtrl.clear();
                              confirmCtrl.clear();
                            });
                          }
                        },
                        child: Text(AppLocalizations.of(context)?.forgotPinSignInCloud ?? 'Forgot PIN? Sign in with Cloud Account'),
                      ),
                    ),

                  if (mode == AuthMode.emailSignup ||
                      mode == AuthMode.createPin ||
                      mode == AuthMode.updatePassword) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: confirmCtrl,
                      focusNode: _confirmPinFocusNode,
                      textInputAction: TextInputAction.done,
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

                  if (mode == AuthMode.restore && !isSyncing && error == null) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_download_outlined,
                            color: AppColors.primary,
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Ready to restore. Click below to download your complete database and transactions from the cloud.',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textDark,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (isSyncing && (mode == AuthMode.restore || _syncProgress > 0)) ...[
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _syncStatus.isNotEmpty
                                            ? _syncStatus
                                            : 'Downloading data from cloud...',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textDark,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${(_syncProgress * 100).toInt()}%',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              tween: Tween<double>(
                                begin: 0.0,
                                end: _syncProgress > 0 ? _syncProgress.clamp(0.0, 1.0) : 0.0,
                              ),
                              builder: (context, value, _) {
                                return LinearProgressIndicator(
                                  value: value > 0 ? value : null,
                                  minHeight: 10,
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    AppColors.primary,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _syncCount > 0
                                    ? '$_syncCount records synced'
                                    : 'Please keep app open',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textLight,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (_syncCount > 0)
                                const Text(
                                  'Please keep app open',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textLight,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                            ],
                          ),
                        ],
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

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: isSyncing ? null : _submit,
                      style: isSyncing
                          ? ElevatedButton.styleFrom(
                              disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.75),
                              disabledForegroundColor: Colors.white,
                            )
                          : null,
                      child: isSyncing
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  mode == AuthMode.restore
                                      ? 'Restoring Database... ${(_syncProgress * 100).toInt()}%'
                                      : 'Please wait...',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (mode == AuthMode.restore) ...[
                                  const Icon(Icons.cloud_download_outlined, size: 20),
                                  const SizedBox(width: 8),
                                ],
                                Text(
                                  _getButtonText(),
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ],
                            ),
                    ),
                  ),

                  if (mode == AuthMode.localLogin) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: isSyncing
                            ? null
                            : () async {
                                await UserDao.clearAllPinData();
                                if (mounted) {
                                  setState(() {
                                    mode = AuthMode.emailLogin;
                                    error = null;
                                    passCtrl.clear();
                                    confirmCtrl.clear();
                                  });
                                }
                              },
                        child: Text(AppLocalizations.of(context)?.signInAnotherAccount ?? 'Sign in with another account'),
                      ),
                    ),
                  ],
                  if (mode == AuthMode.emailLogin && !_hasCloudSuperAdmin) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            error = null;
                            mode = AuthMode.emailSignup;
                          });
                        },
                        child: Text(AppLocalizations.of(context)?.firstTimeSetupSuperAdmin ?? 'First Time Setup? Create Super Admin Account'),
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
                        child: Text(AppLocalizations.of(context)?.alreadyHaveAccountLogin ?? 'Already have an account? Login'),
                      ),
                    ),
                  ],
                  if (mode == AuthMode.createNew ||
                      mode == AuthMode.restore) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: isSyncing
                            ? null
                            : () {
                                setState(() {
                                  error = null;
                                  mode = AuthMode.selecting;
                                });
                              },
                        child: Text(AppLocalizations.of(context)?.back ?? 'Back'),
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
