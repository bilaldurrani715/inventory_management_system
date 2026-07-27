import 'package:inventory_management_system/data/database/database_helper.dart';

class BusinessDao {
  /// ==============================
  /// GET FIRST BUSINESS ID (DETERMINISTIC)
  /// ==============================
  static Future<int> getFirstBusinessId() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'businesses',
      columns: ['id'],
      where: 'is_deleted = 0',
      orderBy: 'id ASC',
      limit: 1,
    );

    if (res.isNotEmpty) {
      return res.first['id'] as int;
    }
    return 1; // Fallback to 1 (Assume primary business is ID 1 if none found)
  }

  /// ==============================
  /// GET ALL BUSINESSES
  /// ==============================
  static Future<List<Map<String, dynamic>>> getAll() async {
    final db = await DatabaseHelper.instance.database;
    return db.query('businesses', orderBy: 'id ASC');
  }

  /// ==============================
  /// GET BUSINESS BY ID
  /// ==============================
  static Future<Map<String, dynamic>?> getById(int id) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('businesses', where: 'id = ? AND is_deleted = 0', whereArgs: [id], limit: 1);
    if (res.isNotEmpty) return res.first;
    return null;
  }

  /// ==============================
  /// DELETE BUSINESS
  /// ==============================
  static Future<void> deleteBusiness(int id) async {
    await DatabaseHelper.instance.deleteSync('businesses', where: 'id = ?', whereArgs: [id]);
  }
}
