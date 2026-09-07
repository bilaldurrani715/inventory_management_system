import 'package:inventory_management_system/data/database/database_helper.dart';

class SalesmanDao {
  /// Fetches all distinct salesman names (from users table with role 'SALESMAN', business_settings, and transactions)
  static Future<List<String>> getAllSalesmenNames(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final Set<String> names = {};

    // 1. From users table (Staff accounts)
    final staffUsers = await db.query(
      'users',
      columns: ['name'],
      where: "role = 'SALESMAN' AND is_deleted = 0 AND (assigned_business_id = ? OR assigned_business_id IS NULL)",
      whereArgs: [businessId],
    );
    for (var u in staffUsers) {
      final n = u['name']?.toString().trim() ?? '';
      if (n.isNotEmpty) names.add(n);
    }

    // 2. From business_settings (Manual comma-separated list)
    final settings = await db.query(
      'business_settings',
      columns: ['salesmen_list'],
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
      limit: 1,
    );
    if (settings.isNotEmpty) {
      final sListStr = settings.first['salesmen_list']?.toString() ?? '';
      if (sListStr.isNotEmpty) {
        for (var n in sListStr.split(',')) {
          final trimmed = n.trim();
          if (trimmed.isNotEmpty) names.add(trimmed);
        }
      }
    }

    // 3. From existing transactions
    final txSalesmen = await db.rawQuery('''
      SELECT DISTINCT salesman 
      FROM transactions 
      WHERE business_id = ? AND is_deleted = 0 AND salesman IS NOT NULL AND salesman != ''
    ''', [businessId]);
    for (var row in txSalesmen) {
      final n = row['salesman']?.toString().trim() ?? '';
      if (n.isNotEmpty) names.add(n);
    }

    final list = names.toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Fetches a summary of all salesmen for a business (including newly created staff with 0 sales).
  static Future<List<Map<String, dynamic>>> getSalesmenSummary(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final allNames = await getAllSalesmenNames(businessId);

    // Fetch metrics from transactions for all active salesmen
    final query = '''
      SELECT 
          t.salesman,
          COUNT(DISTINCT t.party_id) as total_customers,
          COALESCE(SUM(t.total), 0.0) as total_sale,
          COALESCE(SUM(c.total_received), 0.0) as received_amount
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
    ''';

    final result = await db.rawQuery(query, [businessId]);
    final Map<String, Map<String, dynamic>> metricsMap = {};
    for (var row in result) {
      final sName = row['salesman']?.toString().trim() ?? '';
      if (sName.isNotEmpty) {
        metricsMap[sName.toLowerCase()] = row;
      }
    }

    final List<Map<String, dynamic>> combined = [];
    for (var name in allNames) {
      final key = name.toLowerCase();
      if (metricsMap.containsKey(key)) {
        final existing = metricsMap[key]!;
        combined.add({
          'salesman': name,
          'total_customers': existing['total_customers'] ?? 0,
          'total_sale': (existing['total_sale'] as num?)?.toDouble() ?? 0.0,
          'received_amount': (existing['received_amount'] as num?)?.toDouble() ?? 0.0,
        });
      } else {
        combined.add({
          'salesman': name,
          'total_customers': 0,
          'total_sale': 0.0,
          'received_amount': 0.0,
        });
      }
    }

    combined.sort((a, b) => (a['salesman'] as String).toLowerCase().compareTo((b['salesman'] as String).toLowerCase()));
    return combined;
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
        AND LOWER(TRIM(t.salesman)) = LOWER(TRIM(?))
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
        AND LOWER(TRIM(t.salesman)) = LOWER(TRIM(?))
      GROUP BY p.id, p.name, p.phone
      ORDER BY p.name ASC
    ''';

    final result = await db.rawQuery(query, [businessId, salesman]);
    return result;
  }
}
