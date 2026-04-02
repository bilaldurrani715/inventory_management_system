import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class UserDao {
  static const _storage = FlutterSecureStorage();
  static final _auth = LocalAuthentication();
  static const _pinKey = 'user_pin';

  /// =========================
  /// CHECK IF PIN EXISTS
  /// =========================
  static Future<bool> hasPin() async {
    // 1. Check Secure Storage (New Method)
    final pin = await _storage.read(key: _pinKey);
    if (pin != null) return true;

    // 2. Fallback to SQLite (Old Method - for Migration)
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'app_settings',
      columns: ['pin'],
      where: 'id = 1',
      limit: 1,
    );
    final sqlitePin = res.isNotEmpty ? res.first['pin'] as String? : null;
    
    if (sqlitePin != null) {
      // Migrate to Secure Storage immediately
      await savePin(sqlitePin);
      return true;
    }

    return false;
  }

  /// =========================
  /// GET CURRENT PIN
  /// =========================
  static Future<String?> getPin() async {
    // Try Secure Storage first
    final pin = await _storage.read(key: _pinKey);
    if (pin != null) return pin;

    // Fallback to SQLite
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'app_settings',
      columns: ['pin'],
      where: 'id = 1',
      limit: 1,
    );
    if (res.isEmpty) return null;
    final sqlitePin = res.first['pin'] as String?;

    if (sqlitePin != null) {
      // Migrate
      await savePin(sqlitePin);
    }
    return sqlitePin;
  }

  /// =========================
  /// REGISTER / UPDATE PIN
  /// =========================
  static Future<void> savePin(String pin) async {
    // 1. Save to Secure Storage
    await _storage.write(key: _pinKey, value: pin);

    // 2. Also keep in SQLite for now (sync/backup purposes if needed)
    final db = await DatabaseHelper.instance.database;
    final existing = await db.query(
      'app_settings',
      where: 'id = 1',
      limit: 1,
    );

    if (existing.isEmpty) {
      await DatabaseHelper.instance.insertSync('app_settings', {
        'id': 1,
        'pin': pin,
        'created_at': DateTime.now().toIso8601String(),
      });
    } else {
      await DatabaseHelper.instance.updateSync(
        'app_settings',
        {
          'pin': pin,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = 1',
      );
    }
  }

  /// =========================
  /// LOGIN
  /// =========================
  static Future<bool> login(String pin) async {
    final savedPin = await getPin();
    return savedPin != null && savedPin == pin;
  }

  /// =========================
  /// BIOMETRIC AUTH
  /// =========================
  static Future<bool> canCheckBiometrics() async {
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
