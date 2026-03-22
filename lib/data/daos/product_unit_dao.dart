import 'package:inventory_management_system/data/database/database_helper.dart';

class ProductUnitDao {
  /// Get conversion factor (base per sale)
  static Future<double> getFactor(int productId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'product_units',
      columns: ['conversion_factor'],
      where: 'product_id = ?',
      whereArgs: [productId],
      limit: 1,
    );

    if (res.isEmpty) return 1; // safe fallback
    return (res.first['conversion_factor'] as num).toDouble();
  }
}
