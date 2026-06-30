import 'package:inventory_management_system/data/database/database_helper.dart';

class StockDao {
  /// ------------------------------------
  /// INSERT STOCK MOVEMENT (IN / OUT)
  /// ------------------------------------
  static Future<void> insertStockMovement({
    required int variantId,
    required double quantity,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert('stock', {
      'variantId': variantId,
      'quantity': quantity,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  /// ------------------------------------
  /// GET TOTAL STOCK BY VARIANT
  /// ------------------------------------
  static Future<double> getStockByVariant(int variantId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(quantity),0), 4) AS total
      FROM stock
      WHERE variantId = ?
    ''',
      [variantId],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ------------------------------------
  /// GET VARIANTS BY PRODUCT
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> getVariantsByProduct(
    int productId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.query(
      'product_variants',
      where: 'productId = ?',
      whereArgs: [productId],
      orderBy: 'id DESC',
    );
  }

  /// ------------------------------------
  /// VARIANT STOCK LIST (REPORTS)
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> getVariantStock(
    int productId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
      SELECT 
        v.id AS variantId,
        v.brand,
        v.size,
        v.length,
        v.color,
        v.type,
        v.gauge,
        v.shape,
        v.grade,
        ROUND(IFNULL(SUM(s.quantity),0), 4) AS stock
      FROM product_variants v
      LEFT JOIN stock s ON s.variantId = v.id
      WHERE v.productId = ?
      GROUP BY v.id
      ORDER BY stock DESC
    ''',
      [productId],
    );
  }

  /// ------------------------------------
  /// ADD OR GET VARIANT (PREVENT DUPLICATES)
  /// ------------------------------------
  static Future<int> addVariant({
    required int productId,
    String? brand,
    String? size,
    double? length,
    String? color,
    String? type,
    double? gauge,
    String? shape,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return await db.insert('product_variants', {
      'productId': productId,
      'brand': brand,
      'size': size,
      'length': length,
      'color': color,
      'type': type,
      'gauge': gauge,
      'shape': shape,
    });
  }
}
