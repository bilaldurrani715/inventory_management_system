import 'dart:convert';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

class SaleCustomFieldsDao {
  /// Fetch all defined custom attribute fields for a business's sales
  static Future<List<Map<String, dynamic>>> getFields([int? businessId]) async {
    final db = await DatabaseHelper.instance.database;
    final activeId = await UserDao.getActiveBusinessId();
    final targetId = (businessId != null && businessId > 0) ? businessId : activeId;
    return db.query(
      'sale_custom_fields',
      where: '(business_id = ? OR business_id = ? OR business_id = 1 OR business_id IS NULL) AND is_deleted = 0',
      whereArgs: [targetId, activeId],
      orderBy: 'sort_order ASC, id ASC',
    );
  }

  /// Add a new custom attribute field (e.g. IMEI, Phone Model, Engine No, Warranty)
  static Future<int> addField(Map<String, dynamic> fieldData) async {
    final map = Map<String, dynamic>.from(fieldData);
    if (map['business_id'] == null || map['business_id'] == 0) {
      map['business_id'] = await UserDao.getActiveBusinessId();
    }
    map['created_at'] = DateTime.now().toIso8601String();
    return DatabaseHelper.instance.insertSync('sale_custom_fields', map);
  }

  /// Update an existing custom attribute field
  static Future<int> updateField(int id, Map<String, dynamic> fieldData) async {
    final map = Map<String, dynamic>.from(fieldData);
    map['updated_at'] = DateTime.now().toIso8601String();
    return DatabaseHelper.instance.updateSync(
      'sale_custom_fields',
      map,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Delete a custom attribute field
  static Future<int> deleteField(int id) async {
    return DatabaseHelper.instance.deleteSync(
      'sale_custom_fields',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Fetch saved attribute values for a specific sold invoice item
  static Future<List<Map<String, dynamic>>> getItemValues(int transactionItemId) async {
    final db = await DatabaseHelper.instance.database;
    return db.query(
      'transaction_item_custom_values',
      where: 'transaction_item_id = ? AND is_deleted = 0',
      whereArgs: [transactionItemId],
      orderBy: 'id ASC',
    );
  }

  /// Save invoice-specific custom values for a sold item
  static Future<void> saveItemValues({
    required int transactionId,
    required int transactionItemId,
    required Map<String, dynamic> customValues,
    dynamic executor,
  }) async {
    for (final entry in customValues.entries) {
      if (entry.value == null || entry.value.toString().trim().isEmpty) continue;
      await DatabaseHelper.instance.insertSync(
        'transaction_item_custom_values',
        {
          'transaction_id': transactionId,
          'transaction_item_id': transactionItemId,
          'field_name': entry.key,
          'value': entry.value.toString().trim(),
          'created_at': DateTime.now().toIso8601String(),
        },
        executor: executor,
      );
    }
  }

  /// Fetch all sold records with sale invoice attributes for a single product
  static Future<List<Map<String, dynamic>>> getProductSaleAttributes(int productId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('''
      SELECT
        ti.id AS transaction_item_id,
        ti.transaction_id,
        ti.product_id,
        ti.quantity,
        ti.base_quantity,
        ti.sale_unit,
        ti.price,
        ti.custom_attributes,
        ti.serial_no,
        t.bill_no,
        COALESCE(t.transaction_date, t.created_at) AS sale_date,
        p.name AS party_name,
        t.customer_details
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      LEFT JOIN parties p ON p.id = t.party_id
      WHERE ti.product_id = ?
        AND t.type = 'sale'
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
      ORDER BY COALESCE(t.transaction_date, t.created_at) DESC, ti.id DESC
    ''', [productId]);
  }

  /// Fetch a summary map of all products' sale attributes (product_id -> combined attributes text)
  /// Useful for searching products by IMEI / custom attribute in the products screen
  static Future<Map<int, String>> getAllProductsSaleAttributesSummary(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.rawQuery('''
      SELECT
        ti.product_id,
        ti.custom_attributes,
        ti.serial_no
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE (t.business_id = ? OR t.business_id IS NULL)
        AND t.type = 'sale'
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
        AND (
          (ti.custom_attributes IS NOT NULL AND ti.custom_attributes != '' AND ti.custom_attributes != '{}')
          OR (ti.serial_no IS NOT NULL AND ti.serial_no != '')
        )
    ''', [businessId]);

    final Map<int, Set<String>> map = {};
    for (final r in rows) {
      final pid = r['product_id'] as int;
      final set = map.putIfAbsent(pid, () => <String>{});

      final serial = r['serial_no']?.toString();
      if (serial != null && serial.trim().isNotEmpty) {
        set.add(serial.trim());
      }

      final custom = r['custom_attributes']?.toString();
      if (custom != null && custom.trim().isNotEmpty && custom != '{}') {
        try {
          final decoded = jsonDecode(custom);
          if (decoded is Map) {
            for (final entry in decoded.entries) {
              if (entry.value != null && entry.value.toString().trim().isNotEmpty) {
                set.add('${entry.key}: ${entry.value}');
                set.add(entry.value.toString().trim());
              }
            }
          }
        } catch (_) {}
      }
    }

    return map.map((k, v) => MapEntry(k, v.join(' | ')));
  }
}

