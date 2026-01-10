import '../../../database/database_helper.dart';

class DashboardDao {
  /// ===============================
  /// TOTAL PRODUCTS
  /// ===============================
  static Future<int> totalProducts() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) c FROM products');
    return (res.first['c'] as num).toInt();
  }

  /// ===============================
  /// TOTAL RECEIVABLE (CUSTOMERS)
  /// Sales - Cash Received
  /// ===============================
  static Future<double> totalReceivable() async {
    final db = await DatabaseHelper.instance.database;

    final sales = await db.rawQuery('''
      SELECT IFNULL(SUM(total),0) total
      FROM transactions
      WHERE type = 'sale'
    ''');

    final received = await db.rawQuery('''
      SELECT IFNULL(SUM(c.amount),0) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'in'
    ''');

    return (sales.first['total'] as num).toDouble() -
        (received.first['total'] as num).toDouble();
  }

  /// ===============================
  /// TOTAL PAYABLE (SUPPLIERS)
  /// Purchases - Cash Paid
  /// ===============================
  static Future<double> totalPayable() async {
    final db = await DatabaseHelper.instance.database;

    final purchases = await db.rawQuery('''
      SELECT IFNULL(SUM(total),0) total
      FROM transactions
      WHERE type = 'purchase'
    ''');

    final paid = await db.rawQuery('''
      SELECT IFNULL(SUM(c.amount),0) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'out'
    ''');

    return (purchases.first['total'] as num).toDouble() -
        (paid.first['total'] as num).toDouble();
  }

  /// ===============================
  /// TOTAL STOCK VALUE (NEW LOGIC)
  /// SUM(remaining_qty × purchase_rate)
  /// ===============================
  static Future<double> totalStockValue() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
      SELECT IFNULL(SUM(
        sb.remaining_qty * sb.purchase_rate
      ), 0) AS total
      FROM stock_batches sb
    ''');

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// CASH IN HAND
  /// ===============================
  static Future<double> cashInHand() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
      SELECT IFNULL(SUM(
        CASE
          WHEN type = 'in' THEN amount
          WHEN type = 'out' THEN -amount
        END
      ), 0) AS balance
      FROM cash_entries
    ''');

    return (res.first['balance'] as num).toDouble();
  }

  /// ===============================
  /// TODAY SALES
  /// ===============================
  static Future<double> todaysSales() async {
    final db = await DatabaseHelper.instance.database;

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));

    final res = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(ti.quantity * ti.price), 0) AS total
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.type = 'sale'
        AND t.created_at >= ?
        AND t.created_at < ?
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// TODAY PURCHASES
  /// ===============================
  static Future<double> todaysPurchases() async {
    final db = await DatabaseHelper.instance.database;

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));

    final res = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(ti.quantity * ti.price), 0) AS total
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.type = 'purchase'
        AND t.created_at >= ?
        AND t.created_at < ?
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// RECENT SALES
  /// ===============================
  static Future<List<Map<String, dynamic>>> recentSales() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
     SELECT
  t.id,
  p.name AS product,
  ti.base_quantity AS quantity,   -- 🔥 FIX
  ti.base_unit AS unit,
  (ti.quantity * ti.price) AS total,
  t.created_at
FROM transactions t
JOIN transaction_items ti ON ti.transaction_id = t.id
JOIN products p ON p.id = ti.product_id
WHERE t.type = 'sale'
ORDER BY t.created_at DESC
LIMIT 10;

    ''');
  }

  /// ===============================
  /// RECENT PURCHASES
  /// ===============================
  static Future<List<Map<String, dynamic>>> recentPurchases() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        t.id,
        p.name AS product,
        ti.quantity,
        (ti.quantity * ti.price) AS total,
        t.created_at
      FROM transactions t
      JOIN transaction_items ti ON ti.transaction_id = t.id
      JOIN products p ON p.id = ti.product_id
      WHERE t.type = 'purchase'
      ORDER BY t.created_at DESC
      LIMIT 10
    ''');
  }
}
