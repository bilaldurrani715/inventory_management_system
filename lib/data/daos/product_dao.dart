import 'package:inventory_management_system/data/database/database_helper.dart';

class ProductDao {
  /// ==============================
  /// INSERT PRODUCT (SAFE)
  /// ==============================
  static Future<int> insertProduct({
    required int businessId,
    required String name,
    required String saleUnit, // default selling unit
    required double salePrice,
    required double costPrice,
    String? subUnit,
    double? conversionRate,
    bool isSubUnitEnabled = false,
    double openingStock = 0.0,
    bool isManufactured = false,
  }) async {
    final productId = await DatabaseHelper.instance.insertSync('products', {
      'business_id': businessId,
      'name': name,
      'unit': saleUnit, // 👈 ONLY column that exists
      'sale_price': salePrice,
      'cost_price': costPrice,
      'sub_unit': subUnit,
      'conversion_rate': conversionRate ?? 1.0,
      'is_sub_unit_enabled': isSubUnitEnabled ? 1 : 0,
      'is_manufactured': isManufactured ? 1 : 0,
      'stock': openingStock,
    });

    if (openingStock > 0) {
      final now = DateTime.now().toIso8601String();
      await DatabaseHelper.instance.insertSync('stock_batches', {
        'business_id': businessId,
        'product_id': productId,
        'supplier_id': null,
        'container_no': 'OPENING',
        'received_qty': openingStock,
        'remaining_qty': openingStock,
        'purchase_rate': costPrice,
        'received_at': now,
        'created_at': now,
        'source_transaction_id': 0,
        'investor_id': null,
      });
    }

    return productId;
  }

  static Future<bool> deleteProduct(int productId) async {
    final db = await DatabaseHelper.instance.database;
    
    // Check if product has any sales/purchases
    final txRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM transaction_items WHERE product_id = ? AND is_deleted = 0',
      [productId],
    );
    final txCount = (txRes.first['count'] as num).toInt();
    if (txCount > 0) return false;

    // Check if product has any stock batches
    final stockRes = await db.rawQuery(
      'SELECT COUNT(*) as count FROM stock_batches WHERE product_id = ? AND is_deleted = 0',
      [productId],
    );
    final stockCount = (stockRes.first['count'] as num).toInt();
    if (stockCount > 0) return false;

    await db.update(
      'products',
      {'is_deleted': 1},
      where: 'id = ?',
      whereArgs: [productId],
    );
    return true;
  }

  /// ==============================
  /// UPDATE PRODUCT (SAFE)
  /// ==============================
  static Future<void> updateProduct({
    required int productId,
    required String name,
    required String saleUnit,
    required double salePrice,
    required double costPrice,
    String? subUnit,
    double? conversionRate,
    bool isSubUnitEnabled = false,
    bool isManufactured = false,
  }) async {
    await DatabaseHelper.instance.updateSync(
      'products',
      {
        'name': name, 
        'unit': saleUnit, 
        'sale_price': salePrice, 
        'cost_price': costPrice,
        'sub_unit': subUnit,
        'conversion_rate': conversionRate ?? 1.0,
        'is_sub_unit_enabled': isSubUnitEnabled ? 1 : 0,
        'is_manufactured': isManufactured ? 1 : 0,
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

    return db.rawQuery(
      '''
      SELECT 
        p.*,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock
      FROM products p
      WHERE p.business_id = ? 
        AND p.is_deleted = 0
      ORDER BY p.name
    ''',
      [businessId],
    );
  }

  /// ==============================
  /// PRODUCTS + STOCK (BATCH BASED)
  /// ==============================
  static Future<List<Map<String, dynamic>>> getProductsWithStock({
    required int businessId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
      SELECT
        p.*,
        (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) 
         FROM stock_batches sb 
         WHERE sb.product_id = p.id AND sb.is_deleted = 0) AS stock
      FROM products p
      WHERE p.business_id = ?
        AND p.is_deleted = 0
      ORDER BY p.name
    ''',
      [businessId],
    );
  }

  /// ==============================
  /// GET CURRENT STOCK (BASE UNIT)
  /// ==============================
  static Future<double> getCurrentStockBaseUnit({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) AS stock
      FROM stock_batches
      WHERE product_id = ?
    ''',
      [productId],
    );

    return (res.first['stock'] as num).toDouble();
  }
}
