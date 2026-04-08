import 'package:inventory_management_system/data/database/database_helper.dart';

class ProductDao {
  /// ==============================
  /// INSERT PRODUCT (SAFE)
  /// ==============================
  static Future<int> insertProduct({
    required int businessId,
    required String name,
    required String saleUnit,   // default selling unit
    required double salePrice,
  }) async {

    return DatabaseHelper.instance.insertSync('products', {
      'business_id': businessId,
      'name': name,
      'unit': saleUnit,          // 👈 ONLY column that exists
      'sale_price': salePrice,
      'cost_price': 0,
      'stock': 0,
    });
  }

  /// ==============================
  /// UPDATE PRODUCT (SAFE)
  /// ==============================
  static Future<void> updateProduct({
    required int productId,
    required String name,
    required String saleUnit,
    required double salePrice,
  }) async {

    await DatabaseHelper.instance.updateSync(
      'products',
      {
        'name': name,
        'unit': saleUnit,
        'sale_price': salePrice,
      },
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  /// ==============================
  /// GET ALL PRODUCTS
  /// ==============================
  static Future<List<Map<String, dynamic>>> getAll({
    required int businessId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT 
        p.*,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock
      FROM products p
      WHERE (p.business_id = ? OR p.business_id IS NULL) 
        AND p.is_deleted = 0
      ORDER BY p.name
    ''', [businessId]);
  }

  /// ==============================
  /// PRODUCTS + STOCK (BATCH BASED)
  /// ==============================
  static Future<List<Map<String, dynamic>>> getProductsWithStock({
    required int businessId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        p.id,
        p.name,
        p.unit,
        p.sale_price,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock
      FROM products p
      WHERE (p.business_id = ? OR p.business_id IS NULL)
        AND p.is_deleted = 0
      ORDER BY p.name
    ''', [businessId]);
  }

  /// ==============================
  /// GET CURRENT STOCK (BASE UNIT)
  /// ==============================
  static Future<double> getCurrentStockBaseUnit({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) AS stock
      FROM stock_batches
      WHERE product_id = ?
    ''', [productId]);

    return (res.first['stock'] as num).toDouble();
  }
}
