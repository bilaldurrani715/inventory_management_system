import 'package:inventory_management_system/data/database/database_helper.dart';

class UserDao {
  /// =========================
  /// CHECK IF PIN EXISTS
  /// =========================
  static Future<bool> hasPin() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'app_settings',
      columns: ['pin'],
      where: 'id = 1',
      limit: 1,
    );

    return res.isNotEmpty && res.first['pin'] != null;
  }

  /// =========================
  /// GET CURRENT PIN
  /// =========================
  static Future<String?> getPin() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'app_settings',
      columns: ['pin'],
      where: 'id = 1',
      limit: 1,
    );

    if (res.isEmpty) return null;
    return res.first['pin'] as String?;
  }

  /// =========================
  /// REGISTER / UPDATE PIN
  /// =========================
  static Future<void> savePin(String pin) async {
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
}
