import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class UserDao {
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();
  static const _passwordKey = 'user_password';
  static const _oldPinKey = 'user_pin';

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
    print(pass);
    if (pass != null) return pass;

    // Try old PIN key
    final oldPin = await _storage.read(key: _oldPinKey);
    if (oldPin != null) {
      await savePassword(oldPin);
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
    final existing = await db.query(
      'app_settings',
      where: 'id = 1',
      limit: 1,
    );

    if (existing.isEmpty) {
      await DatabaseHelper.instance.insertSync('app_settings', {
        'id': 1,
        'password': password,
        'created_at': DateTime.now().toIso8601String(),
      });
    } else {
      await DatabaseHelper.instance.updateSync(
        'app_settings',
        {
          'password': password,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = 1',
      );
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
}
