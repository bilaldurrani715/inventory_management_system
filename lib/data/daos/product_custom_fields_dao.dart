import 'package:inventory_management_system/data/database/database_helper.dart';

class ProductCustomFieldsDao {
  static Future<List<Map<String, dynamic>>> getFields(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return db.query(
      'product_custom_fields',
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
      orderBy: 'sort_order ASC',
    );
  }

  static Future<int> addField(Map<String, dynamic> fieldData) async {
    return DatabaseHelper.instance.insertSync('product_custom_fields', fieldData);
  }

  static Future<int> updateField(int id, Map<String, dynamic> fieldData) async {
    return DatabaseHelper.instance.updateSync(
      'product_custom_fields',
      fieldData,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<int> deleteField(int id) async {
    return DatabaseHelper.instance.deleteSync('product_custom_fields', where: 'id = ?', whereArgs: [id]);
  }

  // --- Values ---

  static Future<List<Map<String, dynamic>>> getProductValues(int productId) async {
    final db = await DatabaseHelper.instance.database;
    return db.rawQuery('''
      SELECT v.*, f.name, f.type 
      FROM product_custom_values v
      JOIN product_custom_fields f ON v.field_id = f.id
      WHERE v.product_id = ? AND v.is_deleted = 0 AND f.is_deleted = 0
    ''', [productId]);
  }

  static Future<void> saveProductValues(int productId, List<Map<String, dynamic>> values) async {
    // Delete existing values for this product
    await DatabaseHelper.instance.deleteSync('product_custom_values', where: 'product_id = ?', whereArgs: [productId]);
    
    // Insert new values
    for (final val in values) {
      final map = Map<String, dynamic>.from(val);
      map['product_id'] = productId;
      await DatabaseHelper.instance.insertSync('product_custom_values', map);
    }
  }
}
