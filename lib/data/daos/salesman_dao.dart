import 'package:inventory_management_system/data/database/database_helper.dart';

class SalesmanDao {
  /// Fetches a summary of all salesmen for a business.
  static Future<List<Map<String, dynamic>>> getSalesmenSummary(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final query = '''
      SELECT 
          t.salesman,
          COUNT(DISTINCT t.party_id) as total_customers,
          SUM(t.total) as total_sale,
          SUM(IFNULL(c.total_received, 0)) as received_amount
      FROM transactions t
      LEFT JOIN (
          SELECT transaction_id, SUM(amount) as total_received 
          FROM cash_entries 
          WHERE type = 'in' AND is_deleted = 0 
          GROUP BY transaction_id
      ) c ON c.transaction_id = t.id
      WHERE t.business_id = ? 
        AND t.type = 'sale' 
        AND t.is_deleted = 0
        AND t.salesman IS NOT NULL 
        AND t.salesman != ''
      GROUP BY t.salesman
      ORDER BY t.salesman ASC
    ''';

    final result = await db.rawQuery(query, [businessId]);
    return result;
  }

  /// Fetches product sales summary for a specific salesman
  static Future<List<Map<String, dynamic>>> getSalesmanProductSummary(int businessId, String salesman) async {
    final db = await DatabaseHelper.instance.database;

    final query = '''
      SELECT 
          p.name as product_name,
          SUM(ti.quantity) as total_quantity,
          SUM(ti.quantity * ti.price) as total_amount
      FROM transaction_items ti
      INNER JOIN transactions t ON t.id = ti.transaction_id
      INNER JOIN products p ON p.id = ti.product_id
      WHERE t.business_id = ? 
        AND t.type = 'sale' 
        AND t.is_deleted = 0
        AND t.salesman = ?
      GROUP BY p.id, p.name
      ORDER BY total_quantity DESC
    ''';

    final result = await db.rawQuery(query, [businessId, salesman]);
    return result;
  }

  /// Fetches customer sales summary for a specific salesman
  static Future<List<Map<String, dynamic>>> getSalesmanCustomerSummary(int businessId, String salesman) async {
    final db = await DatabaseHelper.instance.database;

    final query = '''
      SELECT 
          p.id as customer_id,
          p.name as customer_name,
          p.phone as customer_phone,
          SUM(t.total) as total_sale,
          SUM(IFNULL(c.total_received, 0)) as received_amount
      FROM transactions t
      INNER JOIN parties p ON p.id = t.party_id
      LEFT JOIN (
          SELECT transaction_id, SUM(amount) as total_received 
          FROM cash_entries 
          WHERE type = 'in' AND is_deleted = 0 
          GROUP BY transaction_id
      ) c ON c.transaction_id = t.id
      WHERE t.business_id = ? 
        AND t.type = 'sale' 
        AND t.is_deleted = 0
        AND t.salesman = ?
      GROUP BY p.id, p.name, p.phone
      ORDER BY p.name ASC
    ''';

    final result = await db.rawQuery(query, [businessId, salesman]);
    return result;
  }
}
