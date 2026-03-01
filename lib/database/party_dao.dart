import 'database_helper.dart';

class PartyDao {
  /// ------------------------------------
  /// ALL PARTIES
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> getAll() async {
    final db = await DatabaseHelper.instance.database;

    return await db.query(
      'parties',
      orderBy: 'name',
    );
  }

  Future<List<Map<String, dynamic>>> fetchAll() async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'parties',
      orderBy: 'name ASC',
    );
  }

  static Future<int> insertParty({
    required int businessId,
    required String name,
    required String type, // customer | supplier
    String? phone,
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.insert('parties', {
      'business_id': businessId,
      'name': name,
      'phone': phone,
      'type': type,
      'balance': 0,
    });
  }

  static Future<int> totalSuppliers() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM parties WHERE type = 'supplier'",
    );

    return (res.first['count'] as int?) ?? 0;
  }

  static Future<void> updateParty({
    required int partyId,
    required String? name,
    required String? contact,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.update(
      'parties',
      {
        'name': name,
        'phone': contact!.isEmpty ? null : contact,
      },
      where: 'id = ?',
      whereArgs: [partyId],
    );
  }

  static Future<int> totalCustomers() async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM parties WHERE type = 'customer'",
    );

    return (res.first['count'] as int?) ?? 0;
  }



  static Future<Map<String, List<Map<String, dynamic>>>> ledgerDetailed(
      int partyId) async {
    final db = await DatabaseHelper.instance.database;

    // -------------------------
    // PRODUCT LEDGER (NO CASH JOIN)
    // -------------------------
    final products = await db.rawQuery('''
  SELECT
    ti.id AS transaction_item_id,
    ti.product_id,
    t.id AS transaction_id,
    t.type,
    t.bill_no,
    t.created_at,
    ti.quantity,
    ti.price,
    p.name AS product_name
  FROM transactions t
  JOIN transaction_items ti ON ti.transaction_id = t.id
  JOIN products p ON p.id = ti.product_id
  WHERE t.party_id = ?
  ORDER BY t.created_at ASC
''', [partyId]);

    // -------------------------
    // CASH LEDGER (NO ITEM JOIN)
    // -------------------------
    final cash = await db.rawQuery('''
    SELECT
      t.id,
      t.bill_no,
      c.type AS cash_type,
      c.amount AS cash_amount,
      c.created_at,
      pd.payment_type,
      pd.bank_name,
      pd.account,
      pd.transaction_ref,
      pd.payment_date
    FROM cash_entries c
    JOIN transactions t ON t.id = c.transaction_id
    LEFT JOIN payment_details pd ON pd.transaction_id = t.id
    WHERE t.party_id = ?
    ORDER BY c.created_at ASC
  ''', [partyId]);

    return {
      'products': products,
      'cash': cash,
    };
  }

  static Future<void> deleteAllCashForParty(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    // 1️⃣ Find all settlement transactions (total = 0)
    final txs = await db.rawQuery('''
    SELECT t.id
    FROM transactions t
    JOIN cash_entries c ON c.transaction_id = t.id
    WHERE t.party_id = ?
  ''', [partyId]);

    for (final row in txs) {
      final txId = row['id'];

      await db.delete(
        'cash_entries',
        where: 'transaction_id = ?',
        whereArgs: [txId],
      );

      await db.delete(
        'payment_details',
        where: 'transaction_id = ?',
        whereArgs: [txId],
      );

      // 🔥 Only delete settlement transactions
      await db.delete(
        'transactions',
        where: 'id = ? AND total = 0',
        whereArgs: [txId],
      );
    }
  }


  static Future<void> deleteCashEntryByTransaction(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.delete(
      'cash_entries',
      where: 'transaction_id = ?',
      whereArgs: [transactionId],
    );

    await db.delete(
      'payment_details',
      where: 'transaction_id = ?',
      whereArgs: [transactionId],
    );

    // 🔥 Only settlement transaction
    await db.delete(
      'transactions',
      where: 'id = ? AND total = 0',
      whereArgs: [transactionId],
    );
  }



  static Future<Map<String, dynamic>?> getById(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'parties',
      where: 'id = ?',
      whereArgs: [partyId],
      limit: 1,
    );

    return res.isEmpty ? null : res.first;
  }

  static Future<List<Map<String, dynamic>>> partyProductStockSummary(
      int supplierId,
      ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT
      p.id AS product_id,
      p.name AS product_name,

      -- TOTAL PURCHASED from this supplier
      IFNULL(SUM(sb.received_qty), 0) AS total_purchased,

      -- TOTAL SOLD from this supplier (batch based)
      IFNULL(SUM(sb.received_qty - sb.remaining_qty), 0) AS total_sold,

      -- TOTAL REMAINING
      IFNULL(SUM(sb.remaining_qty), 0) AS remaining_stock

    FROM stock_batches sb
    JOIN products p ON p.id = sb.product_id
    WHERE sb.supplier_id = ?
    GROUP BY p.id
    ORDER BY p.name
  ''', [supplierId]);
  }



  static Future<bool> partyExists({
    required int businessId,
    required String name,
    required String type, // customer | supplier
  }) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'parties',
      where: 'business_id = ? AND LOWER(name) = ? AND type = ?',
      whereArgs: [
        businessId,
        name.trim().toLowerCase(),
        type,
      ],
      limit: 1,
    );

    return res.isNotEmpty;
  }



  static Future<List<Map<String, dynamic>>> supplierBatchStock(
      int supplierId,
      int productId,
      ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT
      sb.id,
      sb.product_id,
      sb.source_transaction_id,
      sb.received_qty AS purchased,
      (sb.received_qty - sb.remaining_qty) AS sold,
      sb.remaining_qty AS remaining,
      sb.purchase_rate,
      t.bill_no AS container_no

    FROM stock_batches sb
    JOIN transactions t 
      ON t.id = sb.source_transaction_id

    WHERE sb.supplier_id = ?
      AND sb.product_id = ?

    ORDER BY sb.received_at ASC
  ''', [supplierId, productId]);
  }


  static Future<void> updateProductTransaction({
    required int transactionId,
    required int productId,
    required double oldQty,
    required double newQty,
    required double newPrice,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final diff = newQty - oldQty;

      // Update transaction
      await txn.update(
        'transaction_items',
        {
          'quantity': newQty,
          'price': newPrice,
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );

      // Adjust stock
      await txn.rawUpdate(
        '''
      UPDATE products
      SET stock = stock - ?
      WHERE id = ?
      ''',
        [diff, productId],
      );
    });
  }


  static Future<bool> canDeleteProductTransaction(
      int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery(
      '''
    SELECT COUNT(*) as cnt
    FROM sale_links
    WHERE source_transaction_id = ?
    ''',
      [transactionId],
    );

    return (result.first['cnt'] as int) == 0;
  }



  static Future<void> deleteProductTransaction({
    required int transactionId,
    required int productId,
    required double qty,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // Restore stock
      await txn.rawUpdate(
        '''
      UPDATE products
      SET stock = stock + ?
      WHERE id = ?
      ''',
        [qty, productId],
      );

      // Delete item
      await txn.delete(
        'transaction_items',
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }



  /// ------------------------------------
  /// PARTY LEDGER
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> ledger(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    return await db.rawQuery('''
    SELECT
      t.id,
      t.type,
      t.total,
      t.created_at,

      ti.quantity,
      ti.price,
      p.name AS product_name,

      c.type AS cash_type,
      c.amount AS cash_amount

    FROM transactions t
    LEFT JOIN transaction_items ti ON ti.transaction_id = t.id
    LEFT JOIN products p ON p.id = ti.product_id
    LEFT JOIN cash_entries c ON c.transaction_id = t.id

    WHERE t.party_id = ?
    ORDER BY t.created_at ASC
  ''', [partyId]);
  }

  /// ------------------------------------
  /// UPDATE PARTY BALANCE (GENERIC)
  /// ------------------------------------
  static Future<void> updateBalance({
    required int partyId,
    required double amount,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.rawUpdate('''
      UPDATE parties
      SET balance = balance + ?
      WHERE id = ?
    ''', [amount, partyId]);
  }

  /// ------------------------------------
  /// SETTLEMENT: GET / PAY AMOUNT
  /// ------------------------------------
  static Future<void> settleAmount({
    required int partyId,
    required double amount,
    required bool isCustomer,
    required String paymentType,
    DateTime? paymentDate,
    String? bankName,
    String? account,
    String? ref,

    String? billNo, // 🔥 ADD THIS (OPTIONAL)
  }) async {
    final db = await DatabaseHelper.instance.database;

    final now = DateTime.now().toIso8601String();

    // 1️⃣ Create settlement transaction
    final txId = await db.insert('transactions', {
      'party_id': partyId,
      'type': 'cash', // ✅ THIS IS IMPORTANT
      'total': 0,
      'bill_no': billNo, // 🔥 LINK TO ORIGINAL BILL
      'created_at': now,
    });

    // 2️⃣ Cash entry
    await db.insert('cash_entries', {
      'transaction_id': txId,
      'type': isCustomer ? 'in' : 'out',
      'amount': amount,
      'created_at': now,
    });

    // 3️⃣ Payment details
    await db.insert('payment_details', {
      'transaction_id': txId,
      'payment_type': paymentType,
      'bank_name': paymentType == 'bank' ? bankName : null,
      'account': paymentType == 'bank' ? account : null,
      'transaction_ref': paymentType == 'bank' ? ref : null,
      'payment_date':
      (paymentDate ?? DateTime.now()).toIso8601String(),
      'created_at': now,
    });
  }




  /// ------------------------------------
  /// FILTER BY TYPE
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> getByType({
    required int businessId,
    required String type, // customer | supplier
  }) async {
    final db = await DatabaseHelper.instance.database;
    return db.query(
      'parties',
      where: 'business_id = ? AND type = ?',
      whereArgs: [businessId, type],
      orderBy: 'name',
    );
  }

  static Future<List<Map<String, dynamic>>> getPartySummary({
    required String type, // customer | supplier
  }) async {
    final db = await DatabaseHelper.instance.database;

    return await db.rawQuery('''
    SELECT
      p.id,
      p.name,

      -- Total Sale or Purchase
      IFNULL((
        SELECT SUM(t.total)
        FROM transactions t
        WHERE t.party_id = p.id
          AND t.type = CASE
            WHEN ? = 'customer' THEN 'sale'
            ELSE 'purchase'
          END
      ), 0) AS total_amount,

      -- Total Cash In / Out
      IFNULL((
        SELECT SUM(c.amount)
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.party_id = p.id
          AND c.type = CASE
            WHEN ? = 'customer' THEN 'in'
            ELSE 'out'
          END
      ), 0) AS settled_amount

    FROM parties p
    WHERE p.type = ?
    ORDER BY p.name
  ''', [type, type, type]);
  }


  static Future<Map<String, double>> partySummaryByItems(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    // TOTAL BUSINESS (SALE / PURCHASE) — ITEM BASED
    final totalRes = await db.rawQuery('''
    SELECT IFNULL(SUM(ti.quantity * ti.price), 0) AS total
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    WHERE t.party_id = ?
      AND t.type IN ('sale','purchase')
  ''', [partyId]);

    final double total =
    (totalRes.first['total'] as num).toDouble();

    // TOTAL CASH (PAID / RECEIVED)
    final cashRes = await db.rawQuery('''
    SELECT IFNULL(SUM(c.amount), 0) AS cash
    FROM cash_entries c
    JOIN transactions t ON t.id = c.transaction_id
    WHERE t.party_id = ?
  ''', [partyId]);

    final double cash =
    (cashRes.first['cash'] as num).toDouble();

    return {
      'total': total,
      'cash': cash,
      'balance': total - cash,
    };
  }



  static Future<List<Map<String, dynamic>>> getPendingBills(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT
      t.bill_no,
      IFNULL(SUM(t.total), 0) -
      IFNULL((
        SELECT SUM(c.amount)
        FROM cash_entries c
        JOIN transactions ct ON ct.id = c.transaction_id
        WHERE ct.bill_no = t.bill_no
      ), 0) AS pending
    FROM transactions t
    WHERE t.party_id = ?
      AND t.bill_no IS NOT NULL
      AND t.type IN ('sale','purchase')
    GROUP BY t.bill_no
    HAVING pending > 0
    ORDER BY t.created_at
  ''', [partyId]);
  }



}
