import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';

class DashboardDao {
  /// ===============================
  /// GET BUSINESS STATS (ALL-IN-ONE)
  /// ===============================
  static Future<Map<String, dynamic>> getBusinessStats(int businessId, {DateTime? startDate, DateTime? endDate}) async {
    final db = await DatabaseHelper.instance.database;

    String txDateFilter = '';
    String expDateFilter = '';
    List<dynamic> dateArgs = [];
    if (startDate != null && endDate != null) {
      final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      
      txDateFilter = ' AND COALESCE(transaction_date, created_at) >= ? AND COALESCE(transaction_date, created_at) <= ?';
      expDateFilter = ' AND expense_date >= ? AND expense_date <= ?';
      dateArgs = [start.toIso8601String(), end.toIso8601String()];
    }

    // 1. Products
    final productsRes = await db.rawQuery(
      'SELECT COUNT(*) as c FROM products WHERE is_deleted = 0 AND business_id = ?',
      [businessId],
    );
    final products = (productsRes.first['c'] as num?)?.toInt() ?? 0;

    // 2. Customers
    final customersRes = await db.rawQuery(
      "SELECT COUNT(*) as c FROM parties WHERE type = 'customer' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final customers = (customersRes.first['c'] as num?)?.toInt() ?? 0;

    // 3. Suppliers
    final suppliersRes = await db.rawQuery(
      "SELECT COUNT(*) as c FROM parties WHERE type = 'supplier' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final suppliers = (suppliersRes.first['c'] as num?)?.toInt() ?? 0;

    // 4. Inventory Value
    final stockRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(sb.remaining_qty * sb.purchase_rate), 0), 4) AS total
      FROM stock_batches sb
      JOIN products p ON p.id = sb.product_id
      WHERE sb.is_deleted = 0 AND p.business_id = ?
    ''', [businessId]);
    final inventoryValue = (stockRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 5. Sales (Flow)
    final salesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'sale' AND is_deleted = 0 AND business_id = ? AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'$txDateFilter",
      [businessId, ...dateArgs],
    );
    final sales = (salesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 6. Purchases (Flow)
    final purchasesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'purchase' AND is_deleted = 0 AND business_id = ? AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'$txDateFilter",
      [businessId, ...dateArgs],
    );
    final purchases = (purchasesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 7. Receivable (Total pending balance from customers)
    final receivable = await totalReceivable(businessId);

    // 8. Payable (Total pending balance to suppliers)
    final payable = await totalPayable(businessId);

    // 9. Expenses (Flow)
    final expensesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(amount), 0), 4) as total FROM expenses WHERE is_deleted = 0 AND business_id = ?$expDateFilter",
      [businessId, ...dateArgs],
    );
    final expenses = (expensesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 10. Cash Balance
    final cashBalanceRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(
        CASE WHEN type = 'IN' THEN amount WHEN type = 'OUT' THEN -amount END
      ), 0), 4) as balance
      FROM cash_ledger
      WHERE is_deleted = 0 AND business_id = ?
    ''', [businessId]);
    final cashBalance = (cashBalanceRes.first['balance'] as num?)?.toDouble() ?? 0.0;

    // 11. COGS (Flow)
    String cogsFilter = '';
    if (startDate != null && endDate != null) {
      cogsFilter = ' AND COALESCE(t.transaction_date, t.created_at) >= ? AND COALESCE(t.transaction_date, t.created_at) <= ?';
    }
    final cogsRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(
        COALESCE(NULLIF(ti.base_quantity, 0), ti.quantity) * COALESCE(
          NULLIF(ti.cost_rate, 0),
          NULLIF(sb.purchase_rate, 0),
          NULLIF(p.cost_price, 0),
          (SELECT purchase_rate FROM stock_batches WHERE product_id = ti.product_id AND purchase_rate > 0 ORDER BY id DESC LIMIT 1),
          (SELECT price FROM transaction_items ti2 JOIN transactions t2 ON t2.id = ti2.transaction_id WHERE ti2.product_id = ti.product_id AND t2.type = 'purchase' AND ti2.price > 0 ORDER BY ti2.id DESC LIMIT 1),
          0
        )
      ), 0), 4) as cogs
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
      WHERE t.type = 'sale' AND t.is_deleted = 0 AND ti.is_deleted = 0 AND t.business_id = ? AND LOWER(COALESCE(t.bill_no, '')) NOT LIKE '%opening%'$cogsFilter
    ''', [businessId, ...dateArgs]);
    final cogs = (cogsRes.first['cogs'] as num?)?.toDouble() ?? 0.0;

    // 12. Direct Sales (Flow)
    String dsDateFilter = '';
    if (startDate != null && endDate != null) {
      dsDateFilter = ' AND created_at >= ? AND created_at <= ?';
    }
    final directSalesRes = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(profit), 0), 4) as total_profit,
        ROUND(IFNULL(SUM(total_sale), 0), 4) as total_sale,
        ROUND(IFNULL(SUM(total_buy), 0), 4) as total_buy
      FROM direct_sales
      WHERE is_deleted = 0 AND business_id = ?$dsDateFilter
    ''', [businessId, ...dateArgs]);
    final directSaleProfit = (directSalesRes.first['total_profit'] as num?)?.toDouble() ?? 0.0;
    final directSaleSales = (directSalesRes.first['total_sale'] as num?)?.toDouble() ?? 0.0;
    final directSaleCost = (directSalesRes.first['total_buy'] as num?)?.toDouble() ?? 0.0;

    return {
      'products': products,
      'customers': customers,
      'suppliers': suppliers,
      'inventory_value': inventoryValue,
      'sales': sales,
      'purchases': purchases,
      'receivable': receivable,
      'payable': payable,
      'expenses': expenses,
      'cash_balance': cashBalance,
      'cogs': cogs,
      'direct_sale_profit': directSaleProfit,
      'direct_sale_sales': directSaleSales,
      'direct_sale_cost': directSaleCost,
    };
  }

  /// ===============================
  /// TOTAL PRODUCTS
  /// ===============================
  static Future<int> totalProducts(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) c FROM products WHERE is_deleted = 0 AND business_id = ?',
      [businessId],
    );
    return (res.first['c'] as num).toInt();
  }

  /// ===============================
  /// TOTAL RECEIVABLE (CUSTOMERS)
  /// Sum of all positive pending customer balances
  /// ===============================
  static Future<double> totalReceivable(int businessId) async {
    final customers = await PartyDao.getPartySummary(businessId: businessId, type: 'customer');
    double total = 0.0;
    for (final c in customers) {
      final double totalAmt = (c['total_amount'] as num?)?.toDouble() ?? 0.0;
      final double settledAmt = (c['settled_amount'] as num?)?.toDouble() ?? 0.0;
      double pending = totalAmt - settledAmt;
      if (totalAmt == 0 && settledAmt == 0) {
        pending = (c['balance'] as num?)?.toDouble() ?? 0.0;
      }
      if (pending > 0.001) {
        total += pending;
      }
    }
    return total;
  }

  /// ===============================
  /// TOTAL PAYABLE (SUPPLIERS)
  /// Sum of all positive pending supplier balances
  /// ===============================
  static Future<double> totalPayable(int businessId) async {
    final suppliers = await PartyDao.getPartySummary(businessId: businessId, type: 'supplier');
    double total = 0.0;
    for (final s in suppliers) {
      final double totalAmt = (s['total_amount'] as num?)?.toDouble() ?? 0.0;
      final double settledAmt = (s['settled_amount'] as num?)?.toDouble() ?? 0.0;
      double pending = totalAmt - settledAmt;
      if (totalAmt == 0 && settledAmt == 0) {
        final b = (s['balance'] as num?)?.toDouble() ?? 0.0;
        pending = b < -0.001 ? b.abs() : 0.0;
      }
      if (pending > 0.001) {
        total += pending;
      }
    }
    return total;
  }

  /// ===============================
  /// TOTAL STOCK VALUE (NEW LOGIC)
  /// SUM(remaining_qty × purchase_rate)
  /// ===============================
  static Future<double> totalStockValue(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(
        sb.remaining_qty * sb.purchase_rate
      ), 0), 4) AS total
      FROM stock_batches sb
      JOIN products p ON p.id = sb.product_id
      WHERE sb.is_deleted = 0 AND p.business_id = ?
    ''',
      [businessId],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// CASH IN HAND
  /// ===============================
  static Future<double> cashInHand(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(
        CASE
          WHEN c.type = 'in' THEN c.amount
          WHEN c.type = 'out' THEN -c.amount
        END
      ), 0), 4) AS balance
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.is_deleted = 0 AND t.business_id = ?
    ''',
      [businessId],
    );

    return (res.first['balance'] as num).toDouble();
  }

  /// ===============================
  /// TODAY SALES
  /// ===============================
  static Future<double> todaysSales(int businessId) async {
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
        AND t.business_id = ?
        AND t.created_at >= ?
        AND t.created_at < ?
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
    ''',
      [businessId, start.toIso8601String(), end.toIso8601String()],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// TODAY PURCHASES
  /// ===============================
  static Future<double> todaysPurchases(int businessId) async {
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
        AND t.business_id = ?
        AND t.created_at >= ?
        AND t.created_at < ?
        AND t.is_deleted = 0
        AND ti.is_deleted = 0
    ''',
      [businessId, start.toIso8601String(), end.toIso8601String()],
    );

    return (res.first['total'] as num).toDouble();
  }

  /// ===============================
  /// RECENT SALES
  /// ===============================
  static Future<List<Map<String, dynamic>>> recentSales(
    int businessId, {
    String? searchQuery,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final cleanQuery = searchQuery?.trim() ?? '';
    final isSearching = cleanQuery.isNotEmpty;

    final String txSubQuery;
    final List<dynamic> queryArgs;

    if (isSearching) {
      txSubQuery = '''
        SELECT
          t.*,
          pr.name    AS party_name,
          pr.phone   AS party_phone,
          pr.address AS party_address,
          pr.balance AS party_balance,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,
          (SELECT MAX(payment_date) FROM payment_details WHERE transaction_id = t.id AND is_deleted = 0) AS payment_date,
          CASE
            WHEN t.bill_no = ? THEN 0
            WHEN t.bill_no LIKE ? THEN 1
            ELSE 2
          END AS search_rank
        FROM transactions t
        LEFT JOIN parties pr ON pr.id = t.party_id
        WHERE t.type = 'sale' AND t.is_deleted = 0 AND t.business_id = ?
          AND (
            t.bill_no LIKE ?
            OR pr.name LIKE ?
            OR pr.phone LIKE ?
            OR t.salesman LIKE ?
          )
        ORDER BY search_rank ASC, t.id DESC
        LIMIT 50
      ''';
      queryArgs = [
        cleanQuery,
        '$cleanQuery%',
        businessId,
        '%$cleanQuery%',
        '%$cleanQuery%',
        '%$cleanQuery%',
        '%$cleanQuery%',
      ];
    } else {
      txSubQuery = '''
        SELECT
          t.*,
          pr.name    AS party_name,
          pr.phone   AS party_phone,
          pr.address AS party_address,
          pr.balance AS party_balance,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,
          (SELECT MAX(payment_date) FROM payment_details WHERE transaction_id = t.id AND is_deleted = 0) AS payment_date,
          0 AS search_rank
        FROM transactions t
        LEFT JOIN parties pr ON pr.id = t.party_id
        WHERE t.type = 'sale' AND t.is_deleted = 0 AND t.business_id = ?
        ORDER BY t.id DESC
        LIMIT 50
      ''';
      queryArgs = [businessId];
    }

    return db.rawQuery(
      '''
    SELECT
      t.id                    AS transaction_id,
      t.bill_no               AS bill_no,
      t.total                 AS total,
      t.salesman              AS salesman,
      t.created_at            AS created_at,
      t.sale_mode             AS sale_mode,
      t.sale_status           AS sale_status,
      t.discount              AS discount,
      t.discount_percent      AS discount_percent,
      t.is_return             AS is_return,
      t.customer_details      AS customer_details,
      t.paid_amount           AS paid_amount,
      t.charges               AS charges,

      t.party_id              AS party_id,
      t.party_name            AS party_name,
      t.party_phone           AS party_phone,
      t.party_address         AS party_address,
      t.party_balance         AS party_balance,

      ti.id                   AS item_id,
      p.name                  AS product_name,
      ti.quantity             AS quantity,
      ti.base_quantity        AS base_quantity,
      ti.sale_unit            AS sale_unit,
      ti.base_unit            AS base_unit,
      ti.price                AS price,

      sb.container_no         AS container_no,
      t.payment_date          AS payment_date,
      COALESCE(t.transaction_date, t.payment_date, t.created_at) AS display_date

    FROM (
      $txSubQuery
    ) t

    LEFT JOIN transaction_items ti
      ON ti.transaction_id = t.id AND ti.is_deleted = 0

    LEFT JOIN products p
      ON p.id = ti.product_id

    LEFT JOIN stock_batches sb
      ON sb.id = ti.batch_id

    ORDER BY t.search_rank ASC, t.id DESC
  ''',
      queryArgs,
    );
  }

  /// ===============================
  /// RECENT PURCHASES
  /// ===============================
  static Future<List<Map<String, dynamic>>> recentPurchases(
    int businessId, {
    String? searchQuery,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final cleanQuery = searchQuery?.trim() ?? '';
    final isSearching = cleanQuery.isNotEmpty;

    final String txSubQuery;
    final List<dynamic> queryArgs;

    if (isSearching) {
      txSubQuery = '''
        SELECT
          t.*,
          pr.name    AS party_name,
          pr.phone   AS party_phone,
          pr.address AS party_address,
          pr.balance AS party_balance,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,
          (SELECT MAX(payment_date) FROM payment_details WHERE transaction_id = t.id AND is_deleted = 0) AS payment_date,
          CASE
            WHEN t.bill_no = ? THEN 0
            WHEN t.bill_no LIKE ? THEN 1
            ELSE 2
          END AS search_rank
        FROM transactions t
        LEFT JOIN parties pr ON pr.id = t.party_id
        WHERE t.type = 'purchase' AND t.is_deleted = 0 AND t.business_id = ?
          AND (
            t.bill_no LIKE ?
            OR pr.name LIKE ?
            OR pr.phone LIKE ?
            OR t.salesman LIKE ?
          )
        ORDER BY search_rank ASC, t.id DESC
        LIMIT 50
      ''';
      queryArgs = [
        cleanQuery,
        '$cleanQuery%',
        businessId,
        '%$cleanQuery%',
        '%$cleanQuery%',
        '%$cleanQuery%',
        '%$cleanQuery%',
      ];
    } else {
      txSubQuery = '''
        SELECT
          t.*,
          pr.name    AS party_name,
          pr.phone   AS party_phone,
          pr.address AS party_address,
          pr.balance AS party_balance,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
          (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,
          (SELECT MAX(payment_date) FROM payment_details WHERE transaction_id = t.id AND is_deleted = 0) AS payment_date,
          0 AS search_rank
        FROM transactions t
        LEFT JOIN parties pr ON pr.id = t.party_id
        WHERE t.type = 'purchase' AND t.is_deleted = 0 AND t.business_id = ?
        ORDER BY t.id DESC
        LIMIT 50
      ''';
      queryArgs = [businessId];
    }

    return db.rawQuery(
      '''
    SELECT
      t.id                    AS transaction_id,
      t.bill_no               AS bill_no,
      t.total                 AS total,
      t.salesman              AS salesman,
      t.created_at            AS created_at,
      t.sale_mode             AS sale_mode,
      t.sale_status           AS sale_status,
      t.discount              AS discount,
      t.discount_percent      AS discount_percent,
      t.is_return             AS is_return,
      t.customer_details      AS customer_details,
      t.paid_amount           AS paid_amount,
      t.charges               AS charges,

      t.party_id              AS party_id,
      t.party_name            AS party_name,
      t.party_phone           AS party_phone,
      t.party_address         AS party_address,
      t.party_balance         AS party_balance,

      ti.id                   AS item_id,
      p.name                  AS product_name,
      ti.quantity             AS quantity,
      ti.base_quantity        AS base_quantity,
      ti.sale_unit            AS sale_unit,
      ti.base_unit            AS base_unit,
      ti.price                AS price,

      sb.container_no         AS container_no,
      t.payment_date          AS payment_date,
      COALESCE(t.transaction_date, t.payment_date, t.created_at) AS display_date

    FROM (
      $txSubQuery
    ) t

    LEFT JOIN transaction_items ti
      ON ti.transaction_id = t.id AND ti.is_deleted = 0

    LEFT JOIN products p
      ON p.id = ti.product_id

    LEFT JOIN stock_batches sb
      ON sb.id = ti.batch_id

    ORDER BY t.search_rank ASC, t.id DESC
  ''',
      queryArgs,
    );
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

  static Future<List<Map<String, dynamic>>> recentSalesDetailed(
    int businessId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
    SELECT
      t.id                AS transaction_id,
      t.bill_no,
      t.total,
      t.salesman          AS salesman,
      t.discount          AS discount,
      t.discount_percent  AS discount_percent,
      t.customer_details  AS customer_details,
      (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
      (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,
      COALESCE(pd.payment_date, t.created_at) AS display_date,
      t.party_id          AS party_id,
      pa.name             AS party_name,
      pa.phone            AS party_phone,
      pa.address          AS party_address,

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

    WHERE t.type = 'sale' AND t.business_id = ?
    ORDER BY display_date DESC, t.id DESC
    LIMIT 30
  ''',
      [businessId],
    );
  }

  /// ===============================
  /// DAILY SALES (CHART DATA)
  /// ===============================
  static Future<List<Map<String, dynamic>>> getDailySales(
    int businessId, {
    int days = 7,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now();
    final startDate = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days - 1));

    final res = await db.rawQuery(
      '''
      SELECT 
        DATE(created_at) as date,
        ROUND(SUM(total), 4) as total
      FROM transactions
      WHERE type = 'sale' 
        AND is_deleted = 0
        AND business_id = ?
        AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'
        AND created_at >= ?
      GROUP BY DATE(created_at)
      ORDER BY date ASC
    ''',
      [businessId, startDate.toIso8601String()],
    );

    return res;
  }
}
