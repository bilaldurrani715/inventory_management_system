import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

import 'package:inventory_management_system/core/utils/logger_service.dart';

class UserDao {
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();
  static const _passwordKey = 'app_secure_password';
  static const _oldPinKey = 'app_secure_pin';
  static const _activeBusinessKey = 'active_business_id';

  // ---------------------------------------------------------
  // BUSINESS MANAGEMENT
  // ---------------------------------------------------------

  static Future<void> setActiveBusinessId(int id) async {
    await _storage.write(key: _activeBusinessKey, value: id.toString());
  }

  static Future<int> getActiveBusinessId() async {
    final str = await _storage.read(key: _activeBusinessKey);
    if (str != null) return int.parse(str);

    // Fallback if not set
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('businesses', where: 'is_deleted = 0', limit: 1);
    if (res.isNotEmpty) {
      final id = res.first['id'] as int;
      await setActiveBusinessId(id);
      return id;
    }
    return 1;
  }

  static Future<void> clearActiveBusinessId() async {
    await _storage.delete(key: _activeBusinessKey);
  }

  static Future<List<Map<String, dynamic>>> getAllBusinesses() async {
    final db = await DatabaseHelper.instance.database;
    return db.query('businesses', where: 'is_deleted = 0', orderBy: 'name ASC');
  }

  // ---------------------------------------------------------
  // PASSWORD / PIN LOGIC
  // ---------------------------------------------------------

  /// =========================
  /// CHECK IF PASSWORD EXISTS
  /// =========================
  static Future<bool> hasPassword() async {
    // 1. Check SQLite FIRST
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'app_settings',
      columns: ['password'], // Only check password column
      where: 'id = 1',
      limit: 1,
    );

    if (res.isNotEmpty) {
      final pass = res.first['password'] as String?;
      if (pass != null) return true;
    }

    // 2. Fallback to Secure Storage
    final pass = await _storage.read(key: _passwordKey);
    if (pass != null) return true;

    // 3. Fallback to old PIN key for migration
    final oldPin = await _storage.read(key: _oldPinKey);
    if (oldPin != null) {
      await savePassword(oldPin);
      return true;
    }

    return false;
  }

  /// =========================
  /// GET CURRENT PASSWORD
  /// =========================
  static Future<String?> getPassword() async {
    // Try Secure Storage first
    var pass = await _storage.read(key: _passwordKey);

    if (pass != null) {
      // FIX: Check if this is a "ghost" password restored by Android Auto Backup
      // on a fresh install where the SQLite database was wiped but Secure Storage wasn't.
      final db = await DatabaseHelper.instance.database;
      final res = await db.query(
        'app_settings',
        columns: ['password'],
        where: 'id = 1',
        limit: 1,
      );

      if (res.isNotEmpty && res.first['password'] == null) {
        // Local DB is fresh, meaning the app was reinstalled.
        // Clear the ghost password from Secure Storage and act as if it's not set.
        await _storage.delete(key: _passwordKey);
        pass = null;
      } else {
        return pass;
      }
    }

    // Try old PIN key
    final oldPin = await _storage.read(key: _oldPinKey);
    if (oldPin != null) {
      await savePassword(oldPin);
      AppLogger.i('Old PIN found and saved: $oldPin');
      return oldPin;
    }

    // Fallback to SQLite
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'app_settings',
      columns: ['password'],
      where: 'id = 1',
      limit: 1,
    );
    if (res.isEmpty) return null;

    final sqlitePass = res.first['password'] as String?;
    if (sqlitePass != null) {
      await _storage.write(key: _passwordKey, value: sqlitePass);
      return sqlitePass;
    }

    return null;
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
    print(savedPass);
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

  // ---------------------------------------------------------
  // ROLE & SECURITY LOGIC
  // ---------------------------------------------------------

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
    // Fallback if not logged in or sync hasn't run yet
    final res = await db.query('users', limit: 1);
    if (res.isNotEmpty) return res.first;
    return null;
  }

  // 💡 TOGGLE THIS BOOLEAN TO ENABLE/DISABLE ROLE-BASED ACCESS
  static const bool enableRoleBasedAccess = false;

  static Future<String> getUserRole() async {
    if (!enableRoleBasedAccess) {
      return 'SUPER_ADMIN'; // Grant full access to everyone when disabled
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

  static Future<void> logout() async {
    await _storage.delete(key: _passwordKey);
    await _storage.delete(key: _oldPinKey);
    await _storage.delete(key: _activeBusinessKey);

    final db = await DatabaseHelper.instance.database;
    await DatabaseHelper.instance.clearLocalDataExceptSettings();
    await db.delete('app_settings');

    await Supabase.instance.client.auth.signOut();
  }
}
