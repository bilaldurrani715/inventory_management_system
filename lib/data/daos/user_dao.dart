import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/config/supabase_config.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:uuid/uuid.dart';

import 'package:inventory_management_system/core/utils/logger_service.dart';

class UserDao {
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();
  static const _passwordKey = 'app_secure_password';
  static const _oldPinKey = 'app_secure_pin';
  static const _activeBusinessKey = 'active_business_id';

  static final ValueNotifier<bool> isBlockedNotifier = ValueNotifier<bool>(false);
  static RealtimeChannel? _userWatcherChannel;
  static Timer? _blockedCheckTimer;

  // ---------------------------------------------------------
  // BUSINESS MANAGEMENT
  // ---------------------------------------------------------

  static Future<void> setActiveBusinessId(int id) async {
    try {
      await _storage.write(key: _activeBusinessKey, value: id.toString());
    } catch (e) {
      AppLogger.w('SecureStorage write failed for activeBusinessId: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_activeBusinessKey, id);
    } catch (e) {
      AppLogger.w('SharedPreferences write failed for activeBusinessId: $e');
    }
  }

  static Future<int?> _readSavedActiveBusinessId() async {
    try {
      final str = await _storage.read(key: _activeBusinessKey);
      if (str != null) {
        final parsed = int.tryParse(str);
        if (parsed != null) return parsed;
      }
    } catch (e) {
      AppLogger.w('SecureStorage read failed for activeBusinessId: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_activeBusinessKey);
    } catch (e) {
      AppLogger.w('SharedPreferences read failed for activeBusinessId: $e');
    }
    return null;
  }

  static Future<int> getActiveBusinessId() async {
    final db = await DatabaseHelper.instance.database;
    final savedId = await _readSavedActiveBusinessId();
    if (savedId != null) {
      final exists = await db.query(
        'businesses',
        columns: ['id'],
        where: 'id = ? AND is_deleted = 0',
        whereArgs: [savedId],
        limit: 1,
      );
      if (exists.isNotEmpty) {
        return savedId;
      }
    }

    // Check if the current logged-in user has an assigned business
    final user = await getActiveUserRow();
    if (user != null && user['assigned_business_id'] != null) {
      final assignedId = user['assigned_business_id'] as int;
      final exists = await db.query(
        'businesses',
        columns: ['id'],
        where: 'id = ? AND is_deleted = 0',
        whereArgs: [assignedId],
        limit: 1,
      );
      if (exists.isNotEmpty) {
        await setActiveBusinessId(assignedId);
        return assignedId;
      }
    }

    // Fallback if not set or if stored ID no longer exists
    final res = await db.query('businesses', where: 'is_deleted = 0', limit: 1);
    if (res.isNotEmpty) {
      final id = res.first['id'] as int;
      await setActiveBusinessId(id);
      return id;
    }
    return 1;
  }

  static Future<void> clearActiveBusinessId() async {
    try {
      await _storage.delete(key: _activeBusinessKey);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeBusinessKey);
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> getAllBusinesses() async {
    final db = await DatabaseHelper.instance.database;
    return db.query('businesses', where: 'is_deleted = 0', orderBy: 'name ASC');
  }

  // ---------------------------------------------------------
  // ---------------------------------------------------------
  // PASSWORD / PIN LOGIC
  // ---------------------------------------------------------

  /// =========================
  /// CHECK IF PASSWORD EXISTS
  /// =========================
  static Future<bool> hasPassword() async {
    final pass = await getPassword();
    // print(pass);
    return pass != null && pass.isNotEmpty;
  }

  /// =========================
  /// GET CURRENT PASSWORD
  /// =========================
  static Future<String?> getPassword() async {
    final db = await DatabaseHelper.instance.database;

    // 1. Check SQLite app_settings first (primary authoritative source)
    try {
      final res = await db.query(
        'app_settings',
        where: 'id = 1',
        limit: 1,
      );

      if (res.isNotEmpty) {
        final row = res.first;
        final sqlitePass = (row['password'] ?? row['pin']) as String?;
        if (sqlitePass != null && sqlitePass.isNotEmpty) {
          // Keep Secure Storage synchronized with SQLite
          await _storage.write(key: _passwordKey, value: sqlitePass);
          return sqlitePass;
        }
      }
    } catch (e) {
      AppLogger.w('Error querying password from app_settings: $e');
    }

    // 2. Fallback to Secure Storage (check current and legacy keys)
    var pass = await _storage.read(key: _passwordKey);
    if (pass == null || pass.isEmpty) {
      pass = await _storage.read(key: _oldPinKey);
    }
    if (pass == null || pass.isEmpty) {
      pass = await _storage.read(key: 'user_password');
    }
    if (pass == null || pass.isEmpty) {
      pass = await _storage.read(key: 'user_pin');
    }

    if (pass != null && pass.isNotEmpty) {
      final hasBus = await DatabaseHelper.instance.hasBusiness();
      if (hasBus) {
        // 🚀 CRITICAL FIX: The app has business data, meaning this is an existing
        // installation updated via APK. NEVER delete their PIN!
        // Migrate it into SQLite app_settings so it is permanently preserved.
        try {
          final existing = await db.query('app_settings', where: 'id = 1', limit: 1);
          if (existing.isEmpty) {
            await db.insert('app_settings', {
              'id': 1,
              'password': pass,
              'created_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            });
          } else {
            await db.update(
              'app_settings',
              {
                'password': pass,
                'updated_at': DateTime.now().toIso8601String(),
              },
              where: 'id = 1',
            );
          }
          await _storage.write(key: _passwordKey, value: pass);
        } catch (e) {
          AppLogger.e('Failed to migrate existing PIN to app_settings: $e');
        }
        return pass;
      } else {
        // Local DB has NO businesses. This is a clean install where SecureStorage
        // may have retained a ghost PIN from Android Auto Backup / Keystore.
        await clearAllPinData();
        return null;
      }
    }

    return null;
  }

  /// =========================
  /// CLEAR ALL PIN DATA
  /// =========================
  static Future<void> clearAllPinData() async {
    await _storage.delete(key: _passwordKey);
    await _storage.delete(key: _oldPinKey);
    await _storage.delete(key: 'user_password');
    await _storage.delete(key: 'user_pin');
    try {
      final db = await DatabaseHelper.instance.database;
      await db.update(
        'app_settings',
        {'password': null},
        where: 'id = 1',
      );
    } catch (_) {}
  }

  /// =========================
  /// REGISTER / UPDATE PASSWORD
  /// =========================
  static Future<void> savePassword(String password) async {
    // 1. Save to Secure Storage
    await _storage.write(key: _passwordKey, value: password);

    // 2. Also keep in SQLite
    final db = await DatabaseHelper.instance.database;
    final existing = await db.query('app_settings', where: 'id = 1', limit: 1);

    if (existing.isEmpty) {
      await DatabaseHelper.instance.insertSync('app_settings', {
        'id': 1,
        'password': password,
        'created_at': DateTime.now().toIso8601String(),
      });
    } else {
      await DatabaseHelper.instance.updateSync('app_settings', {
        'password': password,
        'updated_at': DateTime.now().toIso8601String(),
      }, where: 'id = 1');
    }
  }

  /// =========================
  /// LOGIN
  /// =========================
  static Future<bool> login(String password) async {
    final savedPass = await getPassword();
    return savedPass != null && savedPass == password;
  }

  /// =========================
  /// BIOMETRIC AUTH
  /// =========================
  static Future<bool> canCheckBiometrics() async {
    // 🛡️ RESTRICT TO MOBILE ONLY
    if (!(Platform.isAndroid || Platform.isIOS)) return false;

    try {
      final bool canAuthenticateWithBiometrics = await _auth.canCheckBiometrics;
      final bool isDeviceSupported = await _auth.isDeviceSupported();
      return canAuthenticateWithBiometrics && isDeviceSupported;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> authenticateWithBiometrics() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Please authenticate to log in',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (e) {
      return false;
    }
  }

  static Future<Map<String, dynamic>?> syncCurrentUserFromCloud() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) return null;

      final user = session.user;
      var remoteMatches = await Supabase.instance.client
          .from('users')
          .select()
          .eq('uuid', user.id);

      if (remoteMatches.isEmpty && user.email != null && user.email!.isNotEmpty) {
        remoteMatches = await Supabase.instance.client
            .from('users')
            .select()
            .ilike('email', user.email!);
      }

      if (remoteMatches.isNotEmpty) {
        final remoteUser = remoteMatches.first;
        final isBlocked = (remoteUser['is_blocked'] as int? ?? 0) == 1;
        final db = await DatabaseHelper.instance.database;

        // Check if user exists locally
        var localUser = await db.query(
          'users',
          where: 'uuid = ?',
          whereArgs: [user.id],
          limit: 1,
        );

        if (localUser.isEmpty && user.email != null && user.email!.isNotEmpty) {
          localUser = await db.query(
            'users',
            where: 'LOWER(email) = ?',
            whereArgs: [user.email!.toLowerCase()],
            limit: 1,
          );
        }

        if (localUser.isNotEmpty) {
          await DatabaseHelper.instance.updateSync(
            'users',
            {
              'uuid': user.id,
              'name': remoteUser['name'] ?? localUser.first['name'] ?? 'Admin',
              'email': remoteUser['email'] ?? user.email,
              'phone': remoteUser['phone'] ?? localUser.first['phone'],
              'role': remoteUser['role'] ?? 'SUPER_ADMIN',
              'assigned_business_uuid': remoteUser['assigned_business_uuid'],
              'is_blocked': isBlocked ? 1 : 0,
              'updated_at': DateTime.now().toIso8601String(),
            },
            where: 'id = ?',
            whereArgs: [localUser.first['id']],
            executor: db,
          );
        } else {
          await DatabaseHelper.instance.insertSync(
            'users',
            {
              'uuid': user.id,
              'name': remoteUser['name'] ?? 'Admin',
              'email': remoteUser['email'] ?? user.email,
              'phone': remoteUser['phone'],
              'role': remoteUser['role'] ?? 'SUPER_ADMIN',
              'assigned_business_uuid': remoteUser['assigned_business_uuid'],
              'is_blocked': isBlocked ? 1 : 0,
              'created_at': remoteUser['created_at'] ?? DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
              'is_synced': 1,
              'is_deleted': 0,
            },
            executor: db,
          );
        }

        isBlockedNotifier.value = isBlocked;

        // If assigned business is specified, set it only for non-super-admins
        // or when no last-selected business is saved yet
        final assignedUuid = remoteUser['assigned_business_uuid'] as String?;
        final role = (remoteUser['role'] ?? 'SUPER_ADMIN').toString().toUpperCase();
        final existingSavedId = await _readSavedActiveBusinessId();
        if (assignedUuid != null &&
            assignedUuid.isNotEmpty &&
            (role != 'SUPER_ADMIN' || existingSavedId == null)) {
          final bizRes = await db.query(
            'businesses',
            columns: ['id'],
            where: 'uuid = ?',
            whereArgs: [assignedUuid],
            limit: 1,
          );
          if (bizRes.isNotEmpty) {
            await setActiveBusinessId(bizRes.first['id'] as int);
          }
        }

        // Return the updated local row
        final updatedLocal = await db.query(
          'users',
          where: 'uuid = ?',
          whereArgs: [user.id],
          limit: 1,
        );
        if (updatedLocal.isNotEmpty) {
          return updatedLocal.first;
        }
      }
    } catch (e) {
      AppLogger.w('Failed to sync current user from cloud: $e');
    }
    return null;
  }

  static Future<Map<String, dynamic>?> getActiveUserRow() async {
    final db = await DatabaseHelper.instance.database;
    final currentUuid = Supabase.instance.client.auth.currentUser?.id;
    if (currentUuid != null) {
      final res = await db.query(
        'users',
        where: 'uuid = ?',
        whereArgs: [currentUuid],
        limit: 1,
      );
      if (res.isNotEmpty) return res.first;
    }

    final currentEmail = Supabase.instance.client.auth.currentUser?.email;
    if (currentEmail != null && currentEmail.isNotEmpty) {
      final res = await db.query(
        'users',
        where: 'LOWER(email) = ?',
        whereArgs: [currentEmail.toLowerCase()],
        limit: 1,
      );
      if (res.isNotEmpty) return res.first;
    }

    // If logged into cloud but profile missing locally in SQLite, fetch from cloud immediately
    if (currentUuid != null || (currentEmail != null && currentEmail.isNotEmpty)) {
      final synced = await syncCurrentUserFromCloud();
      if (synced != null) return synced;
    }

    // Fallback if not logged in or sync hasn't run yet
    final res = await db.query('users', limit: 1);
    if (res.isNotEmpty) return res.first;
    return null;
  }

  // 💡 TOGGLE THIS BOOLEAN TO ENABLE/DISABLE ROLE-BASED ACCESS
  static bool get enableRoleBasedAccess => InvoiceTemplateConfig.enableRoleBasedAccess;
  static set enableRoleBasedAccess(bool val) => InvoiceTemplateConfig.enableRoleBasedAccess = val;

  /// =========================
  /// USER SECRET CODE (FOR EDIT / DELETE / SENSITIVE ACTIONS)
  /// =========================
  static Future<String?> getActiveUserSecretPassword() async {
    final user = await getActiveUserRow();
    if (user != null) {
      final userSecret = (user['secret_password'] as String?)?.trim();
      if (userSecret != null && userSecret.isNotEmpty) {
        return userSecret;
      }
    }

    // Fallback: Check business settings if individual user hasn't set their own secret password
    try {
      final db = await DatabaseHelper.instance.database;
      final businessId = await getActiveBusinessId();
      final res = await db.query(
        'business_settings',
        columns: ['secret_password'],
        where: 'business_id = ? AND is_deleted = 0',
        whereArgs: [businessId],
        limit: 1,
      );
      if (res.isNotEmpty) {
        final businessSecret = (res.first['secret_password'] as String?)?.trim();
        if (businessSecret != null && businessSecret.isNotEmpty) {
          return businessSecret;
        }
      }
    } catch (_) {}

    return null;
  }

  static Future<void> saveActiveUserSecretPassword(String secretPassword) async {
    final user = await getActiveUserRow();
    final db = await DatabaseHelper.instance.database;
    if (user != null && user['id'] != null) {
      await DatabaseHelper.instance.updateSync(
        'users',
        {
          'secret_password': secretPassword.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [user['id']],
        executor: db,
      );
    }
  }

  static Future<void> updateUserSecretPassword(int userId, String secretPassword) async {
    final db = await DatabaseHelper.instance.database;
    await DatabaseHelper.instance.updateSync(
      'users',
      {
        'secret_password': secretPassword.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
      executor: db,
    );
  }

  static Future<String> getUserRole() async {
    if (!enableRoleBasedAccess) {
      return 'SUPER_ADMIN'; // All role restrictions lifted when disabled by admin in Settings
    }

    final user = await getActiveUserRow();
    if (user != null) {
      return user['role'] as String? ?? 'SUPER_ADMIN';
    }
    return 'SUPER_ADMIN';
  }

  static Future<int?> getAssignedBusinessId() async {
    final user = await getActiveUserRow();
    if (user != null) {
      return user['assigned_business_id'] as int?;
    }
    return null;
  }

  static Future<bool> isSuperAdmin() async {
    final role = await getUserRole();
    return role == 'SUPER_ADMIN';
  }

  static Future<bool> isBranchAdmin() async {
    final role = await getUserRole();
    return role == 'BRANCH_ADMIN';
  }

  static Future<bool> isSalesman() async {
    final role = await getUserRole();
    return role == 'SALESMAN';
  }

  static Future<bool> isCurrentUserBlocked() async {
    final user = await getActiveUserRow();
    if (user != null) {
      final blocked = (user['is_blocked'] as int? ?? 0) == 1;
      isBlockedNotifier.value = blocked;
      return blocked;
    }
    return false;
  }

  /// 🔒 Force immediate lock out to Login screen if blocked
  static Future<bool> forceLockIfBlocked() async {
    final blocked = await isCurrentUserBlocked();
    if (blocked) {
      await handleUserBlocked();
      return true;
    }
    return false;
  }

  /// 🔒 Trigger immediate redirection to login screen with blocked state
  static Future<void> handleUserBlocked() async {
    isBlockedNotifier.value = true;
    AppLogger.w('🔒 Staff account blocked by Admin! Forcing immediate lock.');
    final nav = AppRoutes.navigatorKey.currentState;
    if (nav != null) {
      nav.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
      );
    }
  }

  /// 🌐 Check status directly against cloud database and update locally
  static Future<bool> checkRemoteUserBlockedStatus() async {
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) return false;

      final res = await Supabase.instance.client
          .from('users')
          .select('is_blocked, role, assigned_business_id, assigned_business_uuid')
          .eq('uuid', session.user.id)
          .maybeSingle();

      if (res != null) {
        final isBlocked = (res['is_blocked'] as int? ?? 0) == 1;
        final db = await DatabaseHelper.instance.database;
        final count = await db.update(
          'users',
          {
            'is_blocked': isBlocked ? 1 : 0,
            if (res['role'] != null) 'role': res['role'],
            'assigned_business_id': res['assigned_business_id'],
            'assigned_business_uuid': res['assigned_business_uuid'],
          },
          where: 'uuid = ?',
          whereArgs: [session.user.id],
        );

        if (count == 0) {
          await syncCurrentUserFromCloud();
        }

        isBlockedNotifier.value = isBlocked;

        if (isBlocked) {
          await handleUserBlocked();
          return true;
        }
      }
    } catch (e) {
      // Ignore network errors in periodic check
    }
    return await isCurrentUserBlocked();
  }

  /// 🛡️ Start real-time security watcher for instant block/unblock detection
  static void startSecurityWatcher() {
    stopSecurityWatcher();

    // 1. Periodic check every 10 seconds (guaranteed fallback across all platforms)
    _blockedCheckTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      checkRemoteUserBlockedStatus();
    });

    // 2. Realtime listener via Supabase postgres_changes for immediate sub-second response
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user != null) {
        _userWatcherChannel = Supabase.instance.client
            .channel('public_users_${user.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'users',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'uuid',
                value: user.id,
              ),
              callback: (payload) async {
                final newRecord = payload.newRecord;
                if (newRecord.isNotEmpty) {
                  final isBlocked = (newRecord['is_blocked'] as int? ?? 0) == 1;
                  final db = await DatabaseHelper.instance.database;
                  await db.update(
                    'users',
                    {
                      'is_blocked': isBlocked ? 1 : 0,
                      if (newRecord['role'] != null) 'role': newRecord['role'],
                      'assigned_business_id': newRecord['assigned_business_id'],
                      'assigned_business_uuid': newRecord['assigned_business_uuid'],
                    },
                    where: 'uuid = ?',
                    whereArgs: [user.id],
                  );

                  isBlockedNotifier.value = isBlocked;

                  if (isBlocked) {
                    await handleUserBlocked();
                  }
                }
              },
            )
            .subscribe();
      }
    } catch (e) {
      AppLogger.w('Realtime user security watcher setup error: $e');
    }
  }

  /// Stop the security watcher
  static void stopSecurityWatcher() {
    _blockedCheckTimer?.cancel();
    _blockedCheckTimer = null;
    if (_userWatcherChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_userWatcherChannel!);
      } catch (_) {}
      _userWatcherChannel = null;
    }
  }

  static Future<void> toggleBlockUser(int userId, bool isBlocked) async {
    final db = await DatabaseHelper.instance.database;
    await DatabaseHelper.instance.updateSync(
      'users',
      {'is_blocked': isBlocked ? 1 : 0},
      where: 'id = ?',
      whereArgs: [userId],
      executor: db,
    );
  }

  static Future<String> createStaffAuthUser({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String role,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // 1. Try secure RPC function in Supabase (provisions auto-confirmed user directly in auth.users)
    try {
      final res = await Supabase.instance.client.rpc(
        'admin_create_staff_user',
        params: {
          'p_email': cleanEmail,
          'p_password': password,
          'p_name': name.trim(),
          'p_phone': phone.trim(),
          'p_role': role,
        },
      );
      if (res != null && res.toString().isNotEmpty) {
        AppLogger.i('Staff user created via RPC: $res');
        return res.toString();
      }
    } catch (e) {
      AppLogger.w('RPC admin_create_staff_user failed: $e. Trying fallback isolated auth.signUp...');
    }

    // 2. Fallback: Isolated SupabaseClient auth.signUp directly against Supabase Auth service
    try {
      final tempClient = SupabaseClient(
        SupabaseConfig.url,
        SupabaseConfig.anonKey,
        authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
      );
      final res = await tempClient.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {
          'name': name.trim(),
          'phone': phone.trim(),
          'role': role,
        },
      );
      if (res.user != null) {
        AppLogger.i('Staff user created via fallback auth.signUp: ${res.user!.id}');
        return res.user!.id;
      }
    } catch (signupErr) {
      AppLogger.e('Fallback isolated signUp also failed: $signupErr');
      rethrow;
    }

    throw Exception('Failed to provision user in Supabase Auth');
  }

  static Future<bool> updateStaffPassword(String userUuid, String newPassword) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'admin_update_user_password',
        params: {
          'target_user_uuid': userUuid,
          'new_password': newPassword,
        },
      );
      return res == true;
    } catch (e) {
      AppLogger.e('Failed to update staff password via RPC: $e');
      rethrow;
    }
  }

  static Future<bool> deleteStaffUser(String userUuid) async {
    try {
      final res = await Supabase.instance.client.rpc(
        'admin_delete_staff_user',
        params: {'target_user_uuid': userUuid},
      );
      return res == true;
    } catch (e) {
      AppLogger.w('Failed to delete staff user via RPC: $e');
      return false;
    }
  }

  static Future<void> logout() async {
    await clearAllPinData();
    await clearActiveBusinessId();

    final db = await DatabaseHelper.instance.database;
    await DatabaseHelper.instance.clearLocalDataExceptSettings();
    await db.delete('app_settings');

    await Supabase.instance.client.auth.signOut();
  }
}
