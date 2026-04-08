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
}
