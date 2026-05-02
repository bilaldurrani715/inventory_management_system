import 'package:inventory_management_system/data/database/database_helper.dart';

class DashboardDao {
  /// ===============================
  /// TOTAL PRODUCTS
  /// ===============================
  static Future<int> totalProducts() async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('SELECT COUNT(*) c FROM products WHERE is_deleted = 0');
    return (res.first['c'] as num).toInt();
  }

  /// ===============================
  /// TOTAL RECEIVABLE (CUSTOMERS)
  /// Sales - Cash Received
  /// ===============================
  static Future<double> totalReceivable() async {
    final db = await DatabaseHelper.instance.database;

    final sales = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(total),0), 4) total
      FROM transactions
      WHERE type = 'sale' AND is_deleted = 0
    ''');

    final received = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(c.amount),0), 4) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'in' AND t.is_deleted = 0 AND c.is_deleted = 0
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
      SELECT ROUND(IFNULL(SUM(total),0), 4) total
      FROM transactions
      WHERE type = 'purchase' AND is_deleted = 0
    ''');

    final paid = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(c.amount),0), 4) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'out' AND t.is_deleted = 0 AND c.is_deleted = 0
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
      SELECT ROUND(IFNULL(SUM(
        sb.remaining_qty * sb.purchase_rate
      ), 0), 4) AS total
      FROM stock_batches sb
      WHERE sb.is_deleted = 0
    ''');

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// CASH IN HAND
  /// ===============================
  static Future<double> cashInHand() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(
        CASE
          WHEN type = 'in' THEN amount
          WHEN type = 'out' THEN -amount
        END
      ), 0), 4) AS balance
      FROM cash_entries
      WHERE is_deleted = 0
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
      SELECT ROUND(IFNULL(SUM(ti.quantity * ti.price), 0), 4) AS total
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.type = 'sale'
        AND t.created_at >= ?
        AND t.created_at < ?
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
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
      SELECT ROUND(IFNULL(SUM(ti.quantity * ti.price), 0), 4) AS total
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      WHERE t.type = 'purchase'
        AND t.created_at >= ?
        AND t.created_at < ?
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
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
      t.id                    AS transaction_id,
      t.bill_no               AS bill_no,
      t.total                 AS total,
      t.created_at            AS created_at,
      t.sale_mode             AS sale_mode,
      t.sale_status           AS sale_status,

      pr.name                 AS party_name,

      ti.id                   AS item_id,
      p.name                  AS product_name,
      ti.quantity             AS quantity,
      ti.base_quantity        AS base_quantity,
      ti.sale_unit            AS sale_unit,
      ti.base_unit            AS base_unit,
      ti.price                AS price,

      sb.container_no         AS container_no,
      pd_dates.payment_date   AS payment_date,
      COALESCE(t.transaction_date, pd_dates.payment_date, t.created_at) AS display_date

    FROM (
      SELECT * FROM transactions 
      WHERE type = 'sale' AND is_deleted = 0 
      ORDER BY id DESC LIMIT 50
    ) t

    LEFT JOIN parties pr
      ON pr.id = t.party_id

    JOIN transaction_items ti
      ON ti.transaction_id = t.id AND ti.is_deleted = 0

    JOIN products p
      ON p.id = ti.product_id

    LEFT JOIN stock_batches sb
      ON sb.id = ti.batch_id

    LEFT JOIN (
      SELECT transaction_id, MAX(payment_date) as payment_date
      FROM payment_details
      WHERE is_deleted = 0
      GROUP BY transaction_id
    ) pd_dates ON pd_dates.transaction_id = t.id

    ORDER BY t.id DESC
  ''');
  }

  /// ===============================
  /// RECENT PURCHASES
  /// ===============================
  static Future<List<Map<String, dynamic>>> recentPurchases() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT
      t.id                    AS transaction_id,
      t.bill_no               AS bill_no,
      t.total                 AS total,
      t.created_at            AS created_at,

      pr.name                 AS party_name,

      ti.id                   AS item_id,
      p.name                  AS product_name,
      ti.quantity             AS quantity,
      ti.base_quantity        AS base_quantity,
      ti.sale_unit            AS sale_unit,
      ti.base_unit            AS base_unit,
      ti.price                AS price,

      sb.container_no         AS container_no,
      pd.payment_date         AS payment_date,
      COALESCE(t.transaction_date, pd.payment_date, t.created_at) AS display_date

    FROM (
      SELECT * FROM transactions 
      WHERE type = 'purchase' AND is_deleted = 0 
      ORDER BY id DESC LIMIT 50
    ) t

    LEFT JOIN parties pr
      ON pr.id = t.party_id

    JOIN transaction_items ti
      ON ti.transaction_id = t.id AND ti.is_deleted = 0

    JOIN products p
      ON p.id = ti.product_id

    LEFT JOIN stock_batches sb
      ON sb.id = ti.batch_id

    LEFT JOIN (
      SELECT transaction_id, MAX(payment_date) AS payment_date
      FROM payment_details
      WHERE is_deleted = 0
      GROUP BY transaction_id
    ) pd
    ON pd.transaction_id = t.id

    ORDER BY t.id DESC
  ''');
  }

  // static Future<void> deleteTransaction(int transactionId) async {
  //   final db = await DatabaseHelper.instance.database;
  //
  //   await db.transaction((txn) async {
  //     // 1️⃣ Get transaction
  //     final tx = await txn.query(
  //       'transactions',
  //       where: 'id = ?',
  //       whereArgs: [transactionId],
  //       limit: 1,
  //     );
  //
  //     if (tx.isEmpty) return;
  //
  //     final type = tx.first['type'] as String;
  //     final partyId = tx.first['party_id'] as int?;
  //     final total = (tx.first['total'] as num).toDouble();
  //
  //     // 2️⃣ Get transaction items
  //     final items = await txn.query(
  //       'transaction_items',
  //       where: 'transaction_id = ?',
  //       whereArgs: [transactionId],
  //     );
  //
  //     // 3️⃣ STOCK REVERSAL
  //     for (final item in items) {
  //       final productId = item['product_id'] as int;
  //       final baseQty =
  //           (item['base_quantity'] as num?)?.toDouble() ??
  //               (item['quantity'] as num).toDouble();
  //
  //       /// =========================
  //       /// SALE DELETE → RESTORE STOCK (FIFO)
  //       /// =========================
  //       if (type == 'sale') {
  //         double remainingToRestore = baseQty;
  //
  //         while (remainingToRestore > 0) {
  //           final batch = await txn.rawQuery('''
  //           SELECT id, remaining_qty, received_qty
  //           FROM stock_batches
  //           WHERE product_id = ?
  //             AND remaining_qty < received_qty
  //           ORDER BY received_at ASC
  //           LIMIT 1
  //         ''', [productId]);
  //
  //           if (batch.isEmpty) break;
  //
  //           final batchId = batch.first['id'] as int;
  //           final remainingQty =
  //           (batch.first['remaining_qty'] as num).toDouble();
  //           final receivedQty =
  //           (batch.first['received_qty'] as num).toDouble();
  //
  //           final canRestore = receivedQty - remainingQty;
  //           final restoreQty =
  //           remainingToRestore > canRestore ? canRestore : remainingToRestore;
  //
  //           await txn.rawUpdate('''
  //           UPDATE stock_batches
  //           SET remaining_qty = remaining_qty + ?
  //           WHERE id = ?
  //         ''', [restoreQty, batchId]);
  //
  //           remainingToRestore -= restoreQty;
  //         }
  //       }
  //
  //       /// =========================
  //       /// PURCHASE DELETE → REMOVE BATCH (SAFE)
  //       /// =========================
  //       if (type == 'purchase') {
  //         final soldCheck = await txn.rawQuery('''
  //         SELECT SUM(received_qty - remaining_qty) AS sold
  //         FROM stock_batches
  //         WHERE source_transaction_id = ?
  //           AND product_id = ?
  //       ''', [transactionId, productId]);
  //
  //         final sold =
  //             (soldCheck.first['sold'] as num?)?.toDouble() ?? 0;
  //
  //         if (sold > 0) {
  //           throw Exception(
  //             'Cannot delete purchase. Stock from this batch has already been sold.',
  //           );
  //         }
  //
  //         await txn.delete(
  //           'stock_batches',
  //           where: 'source_transaction_id = ? AND product_id = ?',
  //           whereArgs: [transactionId, productId],
  //         );
  //       }
  //     }
  //
  //     // 4️⃣ REVERSE PARTY BALANCE (🔥 FIX)
  //     if (partyId != null) {
  //       await txn.rawUpdate('''
  //       UPDATE parties
  //       SET balance = balance - ?
  //       WHERE id = ?
  //     ''', [total, partyId]);
  //     }
  //
  //     // 5️⃣ DELETE JOURNAL ENTRIES (🔥 FIX)
  //     await txn.rawDelete('''
  //     DELETE FROM journal_lines
  //     WHERE journal_entry_id IN (
  //       SELECT id FROM journal_entries WHERE source_id = ?
  //     )
  //   ''', [transactionId]);
  //
  //     await txn.delete(
  //       'journal_entries',
  //       where: 'source_id = ?',
  //       whereArgs: [transactionId],
  //     );
  //
  //     // 6️⃣ DELETE CHILD RECORDS
  //     await txn.delete(
  //       'transaction_items',
  //       where: 'transaction_id = ?',
  //       whereArgs: [transactionId],
  //     );
  //
  //     await txn.delete(
  //       'cash_entries',
  //       where: 'transaction_id = ?',
  //       whereArgs: [transactionId],
  //     );
  //
  //     await txn.delete(
  //       'payment_details',
  //       where: 'transaction_id = ?',
  //       whereArgs: [transactionId],
  //     );
  //
  //     // 7️⃣ DELETE TRANSACTION
  //     await txn.delete(
  //       'transactions',
  //       where: 'id = ?',
  //       whereArgs: [transactionId],
  //     );
  //   });
  // }

  static Future<List<Map<String, dynamic>>> recentSalesDetailed() async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT
      t.id                AS transaction_id,
      t.bill_no,
      t.total,
      COALESCE(pd.payment_date, t.created_at) AS display_date,
      pa.name             AS party_name,

      ti.id               AS item_id,
      p.name              AS product_name,
      ti.quantity,
      ti.sale_unit,
      ti.price,

      sb.container_no     AS container_no,
      sb.batch_no         AS batch_no

    FROM transactions t
    JOIN transaction_items ti ON ti.transaction_id = t.id
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    LEFT JOIN payment_details pd ON pd.transaction_id = t.id
    LEFT JOIN parties pa ON pa.id = t.party_id

    WHERE t.type = 'sale'
    ORDER BY display_date DESC, t.id DESC
    LIMIT 30
  ''');
  }

  /// ===============================
  /// DAILY SALES (CHART DATA)
  /// ===============================
  static Future<List<Map<String, dynamic>>> getDailySales({int days = 7}) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final startDate = DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1));

    final res = await db.rawQuery('''
      SELECT 
        DATE(created_at) as date,
        ROUND(SUM(total), 4) as total
      FROM transactions
      WHERE type = 'sale' 
        AND is_deleted = 0
        AND created_at >= ?
      GROUP BY DATE(created_at)
      ORDER BY date ASC
    ''', [startDate.toIso8601String()]);

    return res;
  }
}
