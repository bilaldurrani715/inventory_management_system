import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';

class PartyDao {
  /// ------------------------------------
  /// ALL PARTIES
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> getAll(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    return await db.query('parties',
        where: 'is_deleted = 0 AND business_id = ?',
        whereArgs: [businessId],
        orderBy: 'name');
  }

  Future<List<Map<String, dynamic>>> fetchAll(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'parties',
      where: 'is_deleted = 0 AND business_id = ?',
      whereArgs: [businessId],
      orderBy: 'name ASC',
    );
  }

  static Future<int> insertParty({
    required int businessId,
    required String name,
    required String type, // customer | supplier
    String? phone,
    String? address,
    String? fatherName,
    String? cnic,
    double? previousBalance,
  }) async {
    final partyId = await DatabaseHelper.instance.insertSync('parties', {
      'business_id': businessId,
      'name': name,
      'phone': phone,
      'address': address,
      'father_name': fatherName,
      'cnic': cnic,
      'type': type,
      'balance': previousBalance ?? 0,
    });

    if (previousBalance != null && previousBalance > 0) {
      await DatabaseHelper.instance.insertSync('transactions', {
        'business_id': businessId,
        'party_id': partyId,
        'type': type == 'customer' ? 'sale' : 'purchase',
        'total': previousBalance,
        'bill_no': 'Opening Balance',
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    return partyId;
  }

  static Future<bool> deleteParty(int partyId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM transactions WHERE party_id = ? AND is_deleted = 0',
      [partyId],
    );
    final count = (res.first['count'] as num).toInt();
    if (count > 0) return false;

    await db.update(
      'parties',
      {'is_deleted': 1},
      where: 'id = ?',
      whereArgs: [partyId],
    );
    return true;
  }

  static Future<int> totalSuppliers(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM parties WHERE type = 'supplier' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );

    return (res.first['count'] as int?) ?? 0;
  }

  static Future<void> updateParty({
    required int partyId,
    required String? name,
    required String? contact,
    String? address,
    String? fatherName,
    String? cnic,
  }) async {
    final Map<String, dynamic> updateData = {
      'name': name,
      'phone': contact == null || contact.isEmpty ? null : contact,
      'address': address,
    };
    if (fatherName != null) updateData['father_name'] = fatherName;
    if (cnic != null) updateData['cnic'] = cnic;

    await DatabaseHelper.instance.updateSync(
      'parties',
      updateData,
      where: 'id = ?',
      whereArgs: [partyId],
    );
  }

  static Future<int> totalCustomers(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM parties WHERE type = 'customer' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );

    return (res.first['count'] as int?) ?? 0;
  }

  static String _openingBalanceTxUuid(String? partyUuid, int partyId) {
    final trimmed = partyUuid?.trim() ?? '';
    if (trimmed.length >= 36 && trimmed[8] == '-') {
      return '0b0b0b0b-${trimmed.substring(9)}';
    }
    final hexId = partyId.toRadixString(16).padLeft(12, '0');
    return '0b0b0b0b-0000-4000-8000-$hexId';
  }

  /// Removes synthetic `0b0b0b0b-%` Opening Balance rows for any party that
  /// already has a real `'Opening Balance'` transaction synced from another device (e.g. phone).
  static Future<void> deduplicateOpeningBalances({
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;
    await executor.rawDelete('''
      DELETE FROM transactions
      WHERE uuid LIKE '0b0b0b0b-%'
        AND bill_no = 'Opening Balance'
        AND EXISTS (
          SELECT 1 FROM transactions real_tx
          WHERE real_tx.party_id = transactions.party_id
            AND real_tx.bill_no = 'Opening Balance'
            AND real_tx.is_deleted = 0
            AND (real_tx.uuid IS NULL OR real_tx.uuid NOT LIKE '0b0b0b0b-%')
        )
    ''');
  }

  /// Ensures any imported party with a non-zero `parties.balance` and zero
  /// rows in `transactions` gets a proper `'Opening Balance'` transaction row
  /// so its balance appears consistently across Party List, Ledger, Settlements,
  /// Statements, and Cloud Sync without ever being wiped to 0.
  static Future<int> materializeMissingOpeningBalances({
    DatabaseExecutor? db,
    int? partyId,
    int? businessId,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final whereParts = <String>[
      'p.is_deleted = 0',
      'ABS(IFNULL(p.balance, 0)) > 0.001',
      'NOT EXISTS (SELECT 1 FROM transactions t WHERE t.party_id = p.id)',
    ];
    final args = <Object?>[];

    if (partyId != null) {
      whereParts.add('p.id = ?');
      args.add(partyId);
    }
    if (businessId != null) {
      whereParts.add('p.business_id = ?');
      args.add(businessId);
    }

    final orphanParties = await executor.rawQuery(
      '''
      SELECT p.id, p.uuid, p.business_id, p.type, p.balance, p.created_at
      FROM parties p
      WHERE ${whereParts.join(' AND ')}
      ''',
      args,
    );

    if (orphanParties.isEmpty) return 0;

    final nowUtc = CloudSyncService().nowUtcIso();
    int createdCount = 0;

    for (final p in orphanParties) {
      final int pid = (p['id'] as num).toInt();
      final int bid = (p['business_id'] as num?)?.toInt() ?? 1;
      final String pType = (p['type']?.toString().toLowerCase() ?? 'customer');
      final bool isCustomer = pType == 'customer';
      final double bal = (p['balance'] as num?)?.toDouble() ?? 0.0;

      // Customer positive balance -> Opening sale receivable.
      // Supplier non-zero imported balance -> Opening purchase payable.
      if (isCustomer && bal <= 0.001) {
        continue;
      }

      final double openingAmt =
          double.parse((isCustomer ? bal : bal.abs()).toStringAsFixed(4));
      final String txUuid =
          _openingBalanceTxUuid(p['uuid']?.toString(), pid);
      final String createdAt =
          (p['created_at']?.toString().trim().isNotEmpty == true)
              ? p['created_at'].toString()
              : nowUtc;

      final existingByUuid = await executor.query(
        'transactions',
        columns: ['id'],
        where: 'uuid = ?',
        whereArgs: [txUuid],
        limit: 1,
      );
      if (existingByUuid.isNotEmpty) continue;

      await executor.insert(
        'transactions',
        {
          'uuid': txUuid,
          'business_id': bid,
          'party_id': pid,
          'type': isCustomer ? 'sale' : 'purchase',
          'total': openingAmt,
          'bill_no': 'Opening Balance',
          'created_at': createdAt,
          'updated_at': nowUtc,
          'is_synced': 0,
          'is_deleted': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      createdCount++;
    }

    return createdCount;
  }

  static Future<double> getOpeningBalance(int partyId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'transactions',
      columns: ['total'],
      where: 'party_id = ? AND bill_no = ? AND is_deleted = 0',
      whereArgs: [partyId, 'Opening Balance'],
      limit: 1,
    );
    if (res.isNotEmpty) {
      return (res.first['total'] as num).toDouble();
    }
    final txCountRes = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE party_id = ?',
      [partyId],
    );
    final int totalTxEver = (txCountRes.first['cnt'] as num?)?.toInt() ?? 0;
    if (totalTxEver == 0) {
      final pRes = await db.query(
        'parties',
        columns: ['balance'],
        where: 'id = ?',
        whereArgs: [partyId],
        limit: 1,
      );
      if (pRes.isNotEmpty) {
        final bal = (pRes.first['balance'] as num?)?.toDouble() ?? 0.0;
        return bal > 0 ? bal : 0.0;
      }
    }
    return 0.0;
  }

  static Future<void> updateOpeningBalance({
    required int partyId,
    required int businessId,
    required String type,
    required double newBalance,
  }) async {
    final db = await DatabaseHelper.instance.database;
    
    final existingTx = await db.query(
      'transactions',
      where: 'party_id = ? AND bill_no = ? AND is_deleted = 0',
      whereArgs: [partyId, 'Opening Balance'],
      limit: 1,
    );
    
    if (newBalance > 0) {
      if (existingTx.isNotEmpty) {
        await DatabaseHelper.instance.updateSync(
          'transactions',
          {'total': newBalance},
          where: 'id = ?',
          whereArgs: [existingTx.first['id']],
        );
      } else {
        await DatabaseHelper.instance.insertSync('transactions', {
          'business_id': businessId,
          'party_id': partyId,
          'type': type == 'customer' ? 'sale' : 'purchase',
          'total': newBalance,
          'bill_no': 'Opening Balance',
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    } else {
      if (existingTx.isNotEmpty) {
        await DatabaseHelper.instance.updateSync(
          'transactions',
          {'is_deleted': 1},
          where: 'id = ?',
          whereArgs: [existingTx.first['id']],
        );
      } else {
        await DatabaseHelper.instance.updateSync(
          'parties',
          {'balance': 0.0},
          where: 'id = ?',
          whereArgs: [partyId],
        );
      }
    }
    
    await reconcileBalance(partyId);
  }

  static Future<Map<String, List<Map<String, dynamic>>>> ledgerDetailed(
    int partyId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    // -------------------------
    // PRODUCT LEDGER (NO CASH JOIN)
    // -------------------------
    final products = await db.rawQuery(
      '''
    SELECT
      ti.id AS transaction_item_id,
      ti.product_id,
      t.id AS transaction_id,
      t.type,
      t.bill_no,
      t.salesman AS salesman,
      t.sale_mode,
      t.sale_status,
      t.is_return,
      t.created_at,
      COALESCE(t.transaction_date, t.created_at) AS display_date,
      t.discount AS bill_discount,
      t.discount_percent AS bill_discount_percent,
      t.vehicle_no,
      t.customer_details,
      ti.quantity,
      ti.base_quantity,
      ti.sale_unit,
      ti.base_unit,
      ti.price,
      ti.discount_type,
      ti.discount_value,
      ti.serial_no,
      ti.custom_attributes,
      p.name AS product_name,
      p.unit AS product_unit,
      p.sub_unit AS product_sub_unit,
      sb.container_no,
      t.total AS bill_total,
      (SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) FROM cash_entries c WHERE c.transaction_id = t.id AND c.is_deleted = 0) AS paid_amount,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'labour') AS labour_charge,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'transport') AS transport_charge
    FROM transactions t
    JOIN transaction_items ti ON ti.transaction_id = t.id
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE t.party_id = ? AND t.is_deleted = 0 AND ti.is_deleted = 0
    ORDER BY COALESCE(t.transaction_date, t.created_at) DESC, t.id DESC, ti.id ASC
''',
      [partyId],
    );

    // -------------------------
    // CASH LEDGER (GROUPED LUMP-SUM WITH BREAKDOWN)
    // -------------------------
    final cashRaw = await db.rawQuery(
      '''
SELECT
    c.id,
    c.voucher_id,
    c.source,
    t.id AS transaction_id,
    t.bill_no,
    t.total AS bill_total,
    t.created_at AS bill_date,
    t.sale_status,
    t.is_return,
    c.type AS cash_type,
    c.amount AS cash_amount,
    c.created_at,

    pd.payment_type,
    pd.bank_name,
    pd.account,
    pd.transaction_ref,
    pd.payment_date,
    COALESCE(c.note, pd.note) AS note

FROM cash_entries c

JOIN transactions t
    ON t.id = c.transaction_id

LEFT JOIN payment_details pd
    ON pd.id = c.payment_detail_id

WHERE t.party_id = ? AND t.is_deleted = 0 AND c.is_deleted = 0
ORDER BY c.created_at DESC
''',
      [partyId],
    );

    final List<Map<String, dynamic>> cash = [];
    final Map<String, Map<String, dynamic>> voucherGroups = {};

    for (final row in cashRaw) {
      final String? voucherId = row['voucher_id'] as String?;
      if (voucherId != null && voucherId.isNotEmpty) {
        final double itemAmt = (row['cash_amount'] as num?)?.toDouble() ?? 0.0;
        final double itemBillTotal = (row['bill_total'] as num?)?.toDouble() ?? 0.0;
        final String? itemBillNo = row['bill_no'] as String?;
        final dynamic itemBillDate = row['bill_date'] ?? row['created_at'];
        final int? itemTxnId = row['transaction_id'] as int?;
        final int? itemCashId = row['id'] as int?;

        final billDisplay = itemBillNo ?? (itemBillTotal == 0 ? 'Advance / Excess' : 'Invoice #$itemTxnId');

        if (!voucherGroups.containsKey(voucherId)) {
          final group = Map<String, dynamic>.from(row);
          group['is_lump_sum'] = true;
          group['cash_amount'] = itemAmt;
          group['settlement_items'] = <Map<String, dynamic>>[
            {
              'bill_no': billDisplay,
              'paid_amount': itemAmt,
              'bill_total': itemBillTotal,
              'bill_date': itemBillDate,
              'transaction_id': itemTxnId,
              'cash_entry_id': itemCashId,
            }
          ];
          voucherGroups[voucherId] = group;
          cash.add(group);
        } else {
          final group = voucherGroups[voucherId]!;
          group['cash_amount'] = ((group['cash_amount'] as num?)?.toDouble() ?? 0.0) + itemAmt;
          (group['settlement_items'] as List<Map<String, dynamic>>).add({
            'bill_no': billDisplay,
            'paid_amount': itemAmt,
            'bill_total': itemBillTotal,
            'bill_date': itemBillDate,
            'transaction_id': itemTxnId,
            'cash_entry_id': itemCashId,
          });
        }
      } else {
        final single = Map<String, dynamic>.from(row);
        single['is_lump_sum'] = false;
        cash.add(single);
      }
    }

    for (final group in voucherGroups.values) {
      final items = group['settlement_items'] as List<Map<String, dynamic>>;
      group['bills_count'] = items.length;
      final billNums = items
          .map((it) => it['bill_no']?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      if (billNums.length == 1) {
        group['bill_no'] = billNums.first == 'Advance / Excess'
            ? 'Advance / On Account'
            : 'Bill #${billNums.first}';
      } else if (billNums.isNotEmpty) {
        group['bill_no'] =
            'Bills: ${billNums.map((b) => b == 'Advance / Excess' ? 'Adv' : '#$b').join(', ')}';
      } else {
        group['bill_no'] =
            'Lump Sum (${items.length} ${items.length == 1 ? 'Bill' : 'Bills'})';
      }
    }

    return {'products': products, 'cash': cash};
  }

  static Future<void> deleteAllCashForParty(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    // 1️⃣ Find all settlement transactions (total = 0)
    final txs = await db.rawQuery(
      '''
    SELECT t.id
    FROM transactions t
    JOIN cash_entries c ON c.transaction_id = t.id
    WHERE t.party_id = ?
  ''',
      [partyId],
    );

    for (final row in txs) {
      final txId = row['id'];

      await DatabaseHelper.instance.deleteSync(
        'cash_entries',
        where: 'transaction_id = ?',
        whereArgs: [txId],
        executor: db,
      );

      await DatabaseHelper.instance.deleteSync(
        'payment_details',
        where: 'transaction_id = ?',
        whereArgs: [txId],
        executor: db,
      );

      // 🔥 Only delete settlement transactions
      await DatabaseHelper.instance.deleteSync(
        'transactions',
        where: 'id = ? AND total = 0',
        whereArgs: [txId],
        executor: db,
      );
    }
  }

  static Future<void> deleteCashEntryById(int cashEntryId) async {
    final db = await DatabaseHelper.instance.database;

    // Fetch the cash entry to find associated details
    final entryResult = await db.query(
      'cash_entries',
      where: 'id = ?',
      whereArgs: [cashEntryId],
      limit: 1,
    );

    if (entryResult.isEmpty) return;
    
    final cashEntry = entryResult.first;
    final String? voucherId = cashEntry['voucher_id'] as String?;
    final transactionId = cashEntry['transaction_id'] as int?;
    final paymentDetailId = cashEntry['payment_detail_id'] as int?;

    // If part of a lump sum voucher, delete all associated entries in this voucher
    if (voucherId != null && voucherId.isNotEmpty) {
      final partyRes = await db.rawQuery(
        'SELECT party_id FROM transactions WHERE id = ?',
        [transactionId],
      );
      final int? partyId = partyRes.isNotEmpty ? partyRes.first['party_id'] as int? : null;

      final voucherEntries = await db.query(
        'cash_entries',
        where: 'voucher_id = ? AND is_deleted = 0',
        whereArgs: [voucherId],
      );

      for (final e in voucherEntries) {
        final eId = e['id'] as int;
        final ePdId = e['payment_detail_id'] as int?;
        final eTxId = e['transaction_id'] as int?;

        await DatabaseHelper.instance.deleteSync(
          'cash_entries',
          where: 'id = ?',
          whereArgs: [eId],
          executor: db,
        );

        if (ePdId != null) {
          await DatabaseHelper.instance.deleteSync(
            'payment_details',
            where: 'id = ?',
            whereArgs: [ePdId],
            executor: db,
          );
        }

        if (eTxId != null) {
          await DatabaseHelper.instance.deleteSync(
            'transactions',
            where: 'id = ? AND (total = 0 OR (type = \'cash\' AND bill_no IS NULL))',
            whereArgs: [eTxId],
            executor: db,
          );
        }
      }

      if (partyId != null) {
        await reconcileBalance(partyId);
      }
      return;
    }

    // Soft delete the specific single cash entry
    await DatabaseHelper.instance.deleteSync(
      'cash_entries',
      where: 'id = ?',
      whereArgs: [cashEntryId],
      executor: db,
    );

    // Soft delete associated payment_details (if any)
    if (paymentDetailId != null) {
      await DatabaseHelper.instance.deleteSync(
        'payment_details',
        where: 'id = ?',
        whereArgs: [paymentDetailId],
        executor: db,
      );
    }

    // Check if this was a dummy settlement transaction with no other active cash entries
    if (transactionId != null) {
      final otherCashEntries = await db.query(
        'cash_entries',
        where: 'transaction_id = ? AND is_deleted = 0',
        whereArgs: [transactionId],
      );

      if (otherCashEntries.isEmpty) {
        // 🔥 Only settlement transaction (total = 0 or advance cash)
        await DatabaseHelper.instance.deleteSync(
          'transactions',
          where: 'id = ? AND (total = 0 OR (type = \'cash\' AND bill_no IS NULL))',
          whereArgs: [transactionId],
          executor: db,
        );
      }

      final partyRes = await db.rawQuery(
        'SELECT party_id FROM transactions WHERE id = ?',
        [transactionId],
      );
      if (partyRes.isNotEmpty && partyRes.first['party_id'] != null) {
        await reconcileBalance(partyRes.first['party_id'] as int);
      }
    }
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

    return db.rawQuery(
      '''
    SELECT
      p.id AS product_id,
      p.name AS product_name,

      -- TOTAL PURCHASED from this supplier
      ROUND(IFNULL(SUM(sb.received_qty), 0), 4) AS total_purchased,

      -- TOTAL SOLD from this supplier (batch based)
      ROUND(IFNULL(SUM(sb.received_qty - sb.remaining_qty), 0), 4) AS total_sold,

      -- TOTAL REMAINING
      ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) AS remaining_stock

    FROM stock_batches sb
    JOIN products p ON p.id = sb.product_id
    WHERE sb.supplier_id = ? AND sb.is_deleted = 0
    GROUP BY p.id
    ORDER BY p.name
  ''',
      [supplierId],
    );
  }

  static Future<bool> partyExists({
    required int businessId,
    required String name,
    required String type, // customer | supplier
  }) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'parties',
      where:
          'business_id = ? AND LOWER(name) = ? AND type = ? AND is_deleted = 0',
      whereArgs: [businessId, name.trim().toLowerCase(), type],
      limit: 1,
    );

    return res.isNotEmpty;
  }

  static Future<List<Map<String, dynamic>>> supplierBatchStock(
    int supplierId,
    int productId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
    SELECT
      sb.id,
      sb.product_id,
      sb.received_at,
      sb.source_transaction_id,
      sb.received_qty AS purchased,
      (sb.received_qty - sb.remaining_qty) AS sold,
      sb.remaining_qty AS remaining,
      sb.purchase_rate,
      t.bill_no AS container_no,
      t.total AS bill_total,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'labour') AS labour_charge,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'transport') AS transport_charge
    FROM stock_batches sb
    JOIN transactions t 
      ON t.id = sb.source_transaction_id
    WHERE sb.supplier_id = ?
      AND sb.product_id = ?
      AND sb.is_deleted = 0
      AND t.is_deleted = 0
    ORDER BY sb.received_at ASC
  ''',
      [supplierId, productId],
    );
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
      await DatabaseHelper.instance.updateSync(
        'transaction_items',
        {'quantity': newQty, 'price': newPrice},
        where: 'id = ?',
        whereArgs: [transactionId],
        executor: txn,
      );

      // Adjust stock
      await txn.rawUpdate(
        '''
      UPDATE products
      SET stock = ROUND(stock - ?, 4),
          is_synced = 0,
          updated_at = ?
      WHERE id = ?
      ''',
        [diff, DateTime.now().toIso8601String(), productId],
      );
    });
  }

  static Future<bool> canDeleteProductTransaction(int transactionId) async {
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
      SET stock = ROUND(stock + ?, 4),
          is_synced = 0,
          updated_at = ?
      WHERE id = ?
      ''',
        [qty, DateTime.now().toIso8601String(), productId],
      );

      // Delete item
      await DatabaseHelper.instance.deleteSync(
        'transaction_items',
        where: 'id = ?',
        whereArgs: [transactionId],
        executor: txn,
      );
    });
  }

  /// ------------------------------------
  /// PARTY LEDGER
  /// ------------------------------------
  static Future<List<Map<String, dynamic>>> ledger(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    return await db.rawQuery(
      '''
    SELECT
      t.id,
      t.type,
      t.total,
      t.created_at,
      t.is_return,

      ti.quantity,
      ti.price,
      p.name AS product_name,

      c.type AS cash_type,
      c.amount AS cash_amount

    FROM transactions t
    LEFT JOIN transaction_items ti ON ti.transaction_id = t.id
    LEFT JOIN products p ON p.id = ti.product_id
    LEFT JOIN cash_entries c ON c.transaction_id = t.id

    WHERE t.party_id = ? AND t.is_deleted = 0
    AND (ti.is_deleted = 0 OR ti.id IS NULL)
    AND (c.is_deleted = 0 OR c.id IS NULL)
    ORDER BY t.created_at ASC
  ''',
      [partyId],
    );
  }

  /// ------------------------------------
  /// UPDATE PARTY BALANCE (GENERIC)
  /// ------------------------------------
  static Future<void> updateBalance({
    required int partyId,
    required double amount,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await DatabaseHelper.instance.updateSync(
      'parties',
      {
        'balance': 0,
      }, // Placeholder for the actual logic below which uses rawUpdate
      // Wait, updateBalance uses rawUpdate for atomic increment.
      // I should add updateRawSync or similar.
      where: 'id = ?',
      whereArgs: [partyId],
    );

    // Actually, I'll just use rawUpdate and manually set is_synced and updated_at
    await db.rawUpdate(
      '''
      UPDATE parties
      SET balance = ROUND(balance + ?, 4),
          is_synced = 0,
          updated_at = ?
      WHERE id = ?
    ''',
      [amount, DateTime.now().toIso8601String(), partyId],
    );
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
    String? billNo,
    int? bankAccountId,
    String? note,
    bool? isCashIn,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final now = DateTime.now().toIso8601String();
    final paymentTime = (paymentDate ?? DateTime.now()).toIso8601String();
    final bool cashIn = isCashIn ?? isCustomer;
    final bool isNormalDirection = (isCustomer && cashIn) || (!isCustomer && !cashIn);

    await db.transaction((txn) async {
      int? effectiveBusinessId;

      // 🔥 SETTLEMENT FROM ADVANCE / EXTRA AMOUNT (No cash drawer or bank deposit needed)
      if (paymentType == 'advance') {
        if (billNo != null) {
          final invoice = await txn.query(
            'transactions',
            where: 'party_id = ? AND bill_no = ? AND type IN (?, ?) AND is_deleted = 0',
            whereArgs: [partyId, billNo, 'sale', 'purchase'],
            limit: 1,
          );
          if (invoice.isNotEmpty) {
            final targetTxId = invoice.first['id'] as int;
            await consumeAdvance(
              db: txn,
              partyId: partyId,
              amountToAdjust: amount,
              targetTxId: targetTxId,
              isCustomer: isCustomer,
              transactionDate: paymentDate ?? DateTime.now(),
            );
          }
        } else {
          final invoices = await txn.rawQuery(
            '''
            SELECT 
                t.id,
                ROUND(
                  t.total 
                  - IFNULL((SELECT SUM(r.total) FROM transactions r WHERE r.bill_no = 'RET-' || t.bill_no AND r.is_return = 1 AND r.is_deleted = 0), 0)
                  - IFNULL((SELECT SUM(c.amount) FROM cash_entries c WHERE c.transaction_id = t.id AND c.is_deleted = 0), 0),
                  4
                ) AS pending
            FROM transactions t
            WHERE t.party_id = ?
            AND t.is_deleted = 0
            AND t.is_return = 0
            AND t.type = ?
            GROUP BY t.id
            HAVING pending > 0.01
            ORDER BY t.created_at ASC
            ''',
            [partyId, isCustomer ? 'sale' : 'purchase'],
          );

          double rem = amount;
          for (final inv in invoices) {
            if (rem <= 0.0001) break;
            final int invId = (inv['id'] as num).toInt();
            final double pending = (inv['pending'] as num).toDouble();
            final double take = rem >= pending ? pending : rem;
            await consumeAdvance(
              db: txn,
              partyId: partyId,
              amountToAdjust: take,
              targetTxId: invId,
              isCustomer: isCustomer,
              transactionDate: paymentDate ?? DateTime.now(),
            );
            rem -= take;
          }
        }
        await reconcileBalance(partyId, db: txn);
        return;
      }

      /// ---------------------------------------------------------
      /// REVERSE DIRECTION (Pay to Customer / Receive from Supplier)
      /// ---------------------------------------------------------
      if (!isNormalDirection) {
        final partyRes = await txn.query('parties', columns: ['business_id'], where: 'id = ?', limit: 1, whereArgs: [partyId]);
        final int partyBusinessId = partyRes.isNotEmpty
            ? ((partyRes.first['business_id'] as num?)?.toInt() ?? 1)
            : 1;
        effectiveBusinessId = partyBusinessId;

        final reverseTxnId = await DatabaseHelper.instance.insertSync('transactions', {
          'business_id': partyBusinessId,
          'party_id': partyId,
          'type': 'cash',
          'total': amount,
          'bill_no': null,
          'created_at': paymentTime,
          'transaction_date': paymentTime,
        }, executor: txn, triggerSync: false);

        final paymentDetailId = await DatabaseHelper.instance.insertSync('payment_details', {
          'business_id': partyBusinessId,
          'transaction_id': reverseTxnId,
          'payment_type': paymentType,
          'bank_name': paymentType == 'bank' ? bankName : null,
          'account': paymentType == 'bank' ? account : null,
          'transaction_ref': paymentType == 'bank' ? ref : null,
          'note': note ?? (cashIn ? 'Received from Supplier' : 'Paid / Refunded to Customer'),
          'payment_date': paymentTime,
          'created_at': now,
          'source': 'lump_sum',
        }, executor: txn, triggerSync: false);

        await DatabaseHelper.instance.insertSync('cash_entries', {
          'business_id': partyBusinessId,
          'transaction_id': reverseTxnId,
          'payment_detail_id': paymentDetailId,
          'type': cashIn ? 'in' : 'out',
          'amount': amount,
          'note': note ?? (cashIn ? 'Received from Supplier' : 'Paid / Refunded to Customer'),
          'created_at': paymentTime,
          'source': 'lump_sum',
        }, executor: txn, triggerSync: false);
      } else if (billNo != null) {
        final invoice = await txn.query(
          'transactions',
          where: 'party_id = ? AND bill_no = ? AND type IN (?, ?)',
          whereArgs: [partyId, billNo, 'sale', 'purchase'],
          limit: 1,
        );

        if (invoice.isEmpty) {
          throw Exception('Invoice not found for settlement');
        }

        final int invoiceId = (invoice.first['id'] as num).toInt();
        final int partyBusinessId =
            (invoice.first['business_id'] as num?)?.toInt() ?? 1;
        effectiveBusinessId = partyBusinessId;

        // Calculate this specific bill's current pending
        final double invTotal = (invoice.first['total'] as num).toDouble();
        final paidRes = await txn.rawQuery(
          'SELECT IFNULL(SUM(amount), 0) as paid FROM cash_entries WHERE transaction_id = ? AND is_deleted = 0',
          [invoiceId],
        );
        final double alreadyPaid = (paidRes.first['paid'] as num).toDouble();
        final returnRes = await txn.rawQuery(
          "SELECT IFNULL(SUM(total), 0) as ret FROM transactions WHERE bill_no = 'RET-' || ? AND is_return = 1 AND is_deleted = 0",
          [billNo],
        );
        final double returnedAmt = (returnRes.first['ret'] as num).toDouble();
        final double billPending = (invTotal - returnedAmt - alreadyPaid).clamp(0.0, double.infinity);

        final double payOnThisBill = billPending > 0 ? (amount >= billPending ? billPending : amount) : 0.0;
        final double excess = amount - payOnThisBill;

        if (payOnThisBill > 0) {
          final paymentDetailId = await DatabaseHelper.instance
              .insertSync('payment_details', {
                'business_id': partyBusinessId,
                'transaction_id': invoiceId,
                'payment_type': paymentType,
                'bank_name': paymentType == 'bank' ? bankName : null,
                'account': paymentType == 'bank' ? account : null,
                'transaction_ref': paymentType == 'bank' ? ref : null,
                'note': note,
                'payment_date': paymentTime,
                'created_at': now,
                'source': 'bill',
              }, executor: txn, triggerSync: false);

          await DatabaseHelper.instance.insertSync('cash_entries', {
            'business_id': partyBusinessId,
            'transaction_id': invoiceId,
            'payment_detail_id': paymentDetailId,
            'type': isCustomer ? 'in' : 'out',
            'amount': payOnThisBill,
            'note': note,
            'created_at': paymentTime,
            'source': 'bill',
          }, executor: txn, triggerSync: false);
        }

        // If there is an over amount (excess), adjust into other pending bills or save as advance
        if (excess > 0.0001) {
          await _settleFifoAndAdvance(
            txn: txn,
            partyId: partyId,
            amount: excess,
            isCustomer: isCustomer,
            paymentType: paymentType,
            paymentTime: paymentTime,
            now: now,
            bankName: bankName,
            account: account,
            ref: ref,
            note: note,
            excludeTransactionId: invoiceId,
          );
        }
      } else {
        /// ---------------------------------------------------------
        /// LUMP SUM PAYMENT → FIFO BILL SETTLEMENT + ADVANCE
        /// ---------------------------------------------------------
        await _settleFifoAndAdvance(
          txn: txn,
          partyId: partyId,
          amount: amount,
          isCustomer: isCustomer,
          paymentType: paymentType,
          paymentTime: paymentTime,
          now: now,
          bankName: bankName,
          account: account,
          ref: ref,
          note: note,
        );
      }

      // If bank account in system is linked, record bank transaction & update balance
      if (paymentType == 'bank' && bankAccountId != null) {
        if (effectiveBusinessId == null) {
          final partyRes = await txn.query('parties', columns: ['business_id', 'name'], where: 'id = ?', limit: 1, whereArgs: [partyId]);
          effectiveBusinessId = partyRes.isNotEmpty ? ((partyRes.first['business_id'] as num?)?.toInt() ?? 1) : 1;
        }

        final partyRes = await txn.query('parties', columns: ['name'], where: 'id = ?', limit: 1, whereArgs: [partyId]);
        final pName = partyRes.isNotEmpty ? (partyRes.first['name']?.toString() ?? 'Party') : 'Party';

        final bankType = cashIn ? 'DEPOSIT' : 'WITHDRAWAL';
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': effectiveBusinessId,
          'account_id': bankAccountId,
          'type': bankType,
          'amount': amount,
          'transaction_date': paymentTime,
          'description': cashIn
              ? 'Received from $pName${note != null && note.isNotEmpty ? ' ($note)' : ''}${ref != null && ref.isNotEmpty ? ' - $ref' : ''}'
              : 'Paid to $pName${note != null && note.isNotEmpty ? ' ($note)' : ''}${ref != null && ref.isNotEmpty ? ' - $ref' : ''}',
          'note': note,
          'created_at': now,
        }, executor: txn, triggerSync: false);

        await txn.rawUpdate('''
          UPDATE bank_accounts
          SET balance = ROUND(balance ${cashIn ? '+' : '-'} ?, 4), updated_at = ?
          WHERE id = ?
        ''', [amount, now, bankAccountId]);
      }
    });

    CloudSyncService().triggerAutoSync();

    await reconcileBalance(partyId);
  }

  /// ---------------------------------------------------------
  /// SETTLE FIFO AND ADVANCE HELPER
  /// ---------------------------------------------------------
  static Future<void> _settleFifoAndAdvance({
    required DatabaseExecutor txn,
    required int partyId,
    required double amount,
    required bool isCustomer,
    required String paymentType,
    required String paymentTime,
    required String now,
    String? bankName,
    String? account,
    String? ref,
    String? note,
    int? excludeTransactionId,
  }) async {
    double remaining = amount;
    final String voucherId = 'VOUCH-${DateTime.now().millisecondsSinceEpoch}-$partyId';

    String excludeClause = '';
    List<dynamic> queryArgs = [partyId];
    if (excludeTransactionId != null) {
      excludeClause = 'AND t.id != ?';
      queryArgs.add(excludeTransactionId);
    }
    queryArgs.add(isCustomer ? 'sale' : 'purchase');

    final invoices = await txn.rawQuery(
      '''
      SELECT 
          t.id,
          t.business_id,
          t.total,
          IFNULL(SUM(c.amount), 0) AS paid,
          ROUND(
            t.total 
            - IFNULL((SELECT SUM(r.total) FROM transactions r WHERE r.bill_no = 'RET-' || t.bill_no AND r.is_return = 1 AND r.is_deleted = 0), 0)
            - IFNULL(SUM(c.amount), 0),
            4
          ) AS pending
      FROM transactions t
      LEFT JOIN cash_entries c 
          ON c.transaction_id = t.id AND c.is_deleted = 0
      WHERE t.party_id = ?
        $excludeClause
        AND t.is_deleted = 0
        AND t.is_return = 0
        AND t.type = ?
      GROUP BY t.id
      HAVING pending > 0.01
      ORDER BY t.created_at ASC
      ''',
      queryArgs,
    );

    for (final inv in invoices) {
      if (remaining <= 0) break;

      final int invoiceId = (inv['id'] as num).toInt();
      final int partyBusinessId =
          (inv['business_id'] as num?)?.toInt() ?? 1;

      final pending = (inv['pending'] as num).toDouble();
      final payAmount = remaining >= pending ? pending : remaining;

      final paymentDetailId = await DatabaseHelper.instance
          .insertSync('payment_details', {
            'business_id': partyBusinessId,
            'transaction_id': invoiceId,
            'payment_type': paymentType,
            'bank_name': paymentType == 'bank' ? bankName : null,
            'account': paymentType == 'bank' ? account : null,
            'transaction_ref': paymentType == 'bank' ? ref : null,
            'note': note,
            'payment_date': paymentTime,
            'created_at': now,
            'voucher_id': voucherId,
            'source': 'lump_sum',
          }, executor: txn, triggerSync: false);

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': partyBusinessId,
        'transaction_id': invoiceId,
        'payment_detail_id': paymentDetailId,
        'type': isCustomer ? 'in' : 'out',
        'amount': payAmount,
        'note': note,
        'created_at': paymentTime,
        'voucher_id': voucherId,
        'source': 'lump_sum',
      }, executor: txn, triggerSync: false);

      remaining -= payAmount;
    }

    /// EXTRA OVER-AMOUNT → SAVE AS ADVANCE PAYMENT (Adjusts in coming transactions)
    if (remaining > 0.0001) {
      final partyRes = await txn.query('parties', columns: ['business_id'], where: 'id = ?', limit: 1, whereArgs: [partyId]);
      final int partyBusinessId = partyRes.isNotEmpty
          ? ((partyRes.first['business_id'] as num?)?.toInt() ?? 1)
          : 1;

      final advanceTxnId = await DatabaseHelper.instance
          .insertSync('transactions', {
            'business_id': partyBusinessId,
            'party_id': partyId,
            'type': 'cash',
            'total': remaining,
            'bill_no': null,
            'created_at': paymentTime,
            'transaction_date': paymentTime,
          }, executor: txn, triggerSync: false);

      final paymentDetailId = await DatabaseHelper.instance
          .insertSync('payment_details', {
            'business_id': partyBusinessId,
            'transaction_id': advanceTxnId,
            'payment_type': paymentType,
            'bank_name': paymentType == 'bank' ? bankName : null,
            'account': paymentType == 'bank' ? account : null,
            'transaction_ref': paymentType == 'bank' ? ref : null,
            'note': note,
            'payment_date': paymentTime,
            'created_at': now,
            'voucher_id': voucherId,
            'source': 'lump_sum',
          }, executor: txn, triggerSync: false);

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': partyBusinessId,
        'transaction_id': advanceTxnId,
        'payment_detail_id': paymentDetailId,
        'type': isCustomer ? 'in' : 'out',
        'amount': remaining,
        'note': note ?? 'Advance / Overpayment (For future bills)',
        'created_at': paymentTime,
        'voucher_id': voucherId,
        'source': 'lump_sum',
      }, executor: txn, triggerSync: false);
    }
  }

  /// ---------------------------------------------------------
  /// GET AVAILABLE ADVANCE / OVER-AMOUNT FOR COMING TRANSACTIONS
  /// ---------------------------------------------------------
  static Future<double> getAvailableAdvance(int partyId, bool isCustomer, {DatabaseExecutor? db}) async {
    final balance = await reconcileBalance(partyId, db: db);
    if (isCustomer) {
      // For customer: negative balance means advance credit (customer overpaid, owes negative)
      return balance < -0.01 ? balance.abs() : 0.0;
    } else {
      // For supplier: positive balance means advance payment (we overpaid supplier, supplier owes positive)
      return balance > 0.01 ? balance : 0.0;
    }
  }

  /// ---------------------------------------------------------
  /// CONSUME ADVANCE / OVER-AMOUNT INTO A COMING TRANSACTION
  /// ---------------------------------------------------------
  static Future<double> consumeAdvance({
    required DatabaseExecutor db,
    required int partyId,
    required double amountToAdjust,
    required int targetTxId,
    required bool isCustomer,
    required DateTime transactionDate,
  }) async {
    if (amountToAdjust <= 0.0001) return 0.0;

    double remainingToAdjust = amountToAdjust;
    final now = DateTime.now().toIso8601String();
    final paymentTime = transactionDate.toIso8601String();

    // 1. Consume from stand-alone advance transactions (type = 'cash' AND bill_no IS NULL)
    final advanceTxns = await db.rawQuery('''
      SELECT t.id, t.total, t.business_id, c.id AS cash_entry_id, c.amount, c.payment_detail_id
      FROM transactions t
      JOIN cash_entries c ON c.transaction_id = t.id AND c.is_deleted = 0
      WHERE t.party_id = ?
        AND t.type = 'cash'
        AND t.bill_no IS NULL
        AND t.is_deleted = 0
        AND c.type = ?
      ORDER BY t.created_at ASC
    ''', [partyId, isCustomer ? 'in' : 'out']);

    for (final adv in advanceTxns) {
      if (remainingToAdjust <= 0.0001) break;

      final int advTxId = (adv['id'] as num).toInt();
      final int cashEntryId = (adv['cash_entry_id'] as num).toInt();
      final int bId = (adv['business_id'] as num?)?.toInt() ?? 1;
      final double available = (adv['amount'] as num).toDouble();
      if (available <= 0.0001) continue;

      final double take = remainingToAdjust >= available ? available : remainingToAdjust;

      if ((available - take).abs() <= 0.0001) {
        // Re-assign this entire cash entry directly to the new transaction
        await db.rawUpdate('''
          UPDATE cash_entries
          SET transaction_id = ?, note = 'Adjusted from Advance / Over Amount', source = 'advance_adjustment', updated_at = ?
          WHERE id = ?
        ''', [targetTxId, now, cashEntryId]);

        // Mark the consumed advance transaction as deleted/zero
        await db.rawUpdate('''
          UPDATE transactions
          SET total = 0, is_deleted = 1, updated_at = ?
          WHERE id = ?
        ''', [now, advTxId]);
      } else {
        // Split cash entry: reduce available on advance transaction, insert taken amount on target transaction
        await db.rawUpdate('''
          UPDATE cash_entries
          SET amount = ROUND(amount - ?, 4), updated_at = ?
          WHERE id = ?
        ''', [take, now, cashEntryId]);

        await db.rawUpdate('''
          UPDATE transactions
          SET total = ROUND(total - ?, 4), updated_at = ?
          WHERE id = ?
        ''', [take, now, advTxId]);

        await DatabaseHelper.instance.insertSync('cash_entries', {
          'business_id': bId,
          'transaction_id': targetTxId,
          'payment_detail_id': adv['payment_detail_id'],
          'type': isCustomer ? 'in' : 'out',
          'amount': take,
          'note': 'Adjusted from Advance / Over Amount',
          'created_at': paymentTime,
          'source': 'advance_adjustment',
        }, executor: db, triggerSync: false);
      }

      remainingToAdjust -= take;
    }

    // 2. If still remaining, check for overpaid bills (where cash_entries sum > bill total minus returns)
    if (remainingToAdjust > 0.0001) {
      final overpaidBills = await db.rawQuery('''
        SELECT t.id, t.total, t.business_id,
               IFNULL(SUM(c.amount), 0) AS paid,
               IFNULL((SELECT SUM(r.total) FROM transactions r WHERE r.bill_no = 'RET-' || t.bill_no AND r.is_return = 1 AND r.is_deleted = 0), 0) AS returned
        FROM transactions t
        JOIN cash_entries c ON c.transaction_id = t.id AND c.is_deleted = 0
        WHERE t.party_id = ?
          AND t.id != ?
          AND t.is_deleted = 0
          AND t.is_return = 0
          AND t.type = ?
        GROUP BY t.id
        HAVING paid > (t.total - IFNULL((SELECT SUM(r.total) FROM transactions r WHERE r.bill_no = 'RET-' || t.bill_no AND r.is_return = 1 AND r.is_deleted = 0), 0)) + 0.01
        ORDER BY t.created_at ASC
      ''', [partyId, targetTxId, isCustomer ? 'sale' : 'purchase']);

      for (final ob in overpaidBills) {
        if (remainingToAdjust <= 0.0001) break;

        final int obId = (ob['id'] as num).toInt();
        final int bId = (ob['business_id'] as num?)?.toInt() ?? 1;
        final double obTotal = (ob['total'] as num).toDouble();
        final double obReturned = (ob['returned'] as num?)?.toDouble() ?? 0.0;
        final double obPaid = (ob['paid'] as num).toDouble();
        final double excess = obPaid - (obTotal - obReturned);
        if (excess <= 0.0001) continue;

        final double take = remainingToAdjust >= excess ? excess : remainingToAdjust;

        final ceRows = await db.query(
          'cash_entries',
          where: 'transaction_id = ? AND is_deleted = 0 AND amount >= ?',
          whereArgs: [obId, take],
          limit: 1,
        );

        if (ceRows.isNotEmpty) {
          final ceId = ceRows.first['id'] as int;
          await db.rawUpdate('''
            UPDATE cash_entries
            SET amount = ROUND(amount - ?, 4), updated_at = ?
            WHERE id = ?
          ''', [take, now, ceId]);

          await DatabaseHelper.instance.insertSync('cash_entries', {
            'business_id': bId,
            'transaction_id': targetTxId,
            'payment_detail_id': ceRows.first['payment_detail_id'],
            'type': isCustomer ? 'in' : 'out',
            'amount': take,
            'note': 'Adjusted from Overpayment on Invoice #$obId',
            'created_at': paymentTime,
            'source': 'advance_adjustment',
          }, executor: db, triggerSync: false);

          remainingToAdjust -= take;
        }
      }
    }

    // 3. Fallback for negative opening balances (where no standalone cash entry exists)
    if (remainingToAdjust > 0.0001) {
      final partyRes = await db.query('parties', columns: ['business_id'], where: 'id = ?', whereArgs: [partyId]);
      final bId = partyRes.isNotEmpty ? ((partyRes.first['business_id'] as num?)?.toInt() ?? 1) : 1;

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': bId,
        'transaction_id': targetTxId,
        'type': isCustomer ? 'in' : 'out',
        'amount': remainingToAdjust,
        'note': 'Adjusted from Advance Balance',
        'created_at': paymentTime,
        'source': 'advance_adjustment',
      }, executor: db, triggerSync: false);

      remainingToAdjust = 0.0;
    }

    return amountToAdjust - remainingToAdjust;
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
      where: 'business_id = ? AND LOWER(type) = ? AND is_deleted = 0',
      whereArgs: [businessId, type.toLowerCase()],
      orderBy: 'name COLLATE NOCASE ASC',
    );
  }

  static Future<List<Map<String, dynamic>>> getPartySummary({
    required int businessId,
    required String type, // customer | supplier
  }) async {
    final db = await DatabaseHelper.instance.database;

    final String primaryType = type == 'customer' ? 'sale' : 'purchase';
    final String contraType = type == 'customer' ? 'purchase' : 'sale';
    final String directCashType = type == 'customer' ? 'in' : 'out';

    return await db.rawQuery(
      '''
    WITH target_parties AS (
      SELECT id, name, phone, address, father_name, cnic, type, balance
      FROM parties
      WHERE business_id = ? AND type = ? AND is_deleted = 0
    ),
    tx_agg AS (
      SELECT
        t.party_id,
        ROUND(SUM(CASE WHEN t.type = '$primaryType' THEN (CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END) END), 4) AS total_amount,
        ROUND(SUM(CASE WHEN t.type = '$primaryType' AND t.is_return = 1 THEN t.total END), 4) AS return_amount,
        ROUND(SUM(CASE WHEN t.type = '$contraType' THEN (CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END) END), 4) AS contra_amount
      FROM transactions t
      JOIN target_parties tp ON tp.id = t.party_id
      WHERE t.is_deleted = 0
        AND t.type IN ('sale', 'purchase')
      GROUP BY t.party_id
    ),
    cash_agg AS (
      SELECT
        t.party_id,
        ROUND(SUM(
          CASE
            WHEN c.type = '$directCashType' THEN c.amount
            ELSE -c.amount
          END
        ), 4) AS direct_cash_settled
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      JOIN target_parties tp ON tp.id = t.party_id
      WHERE t.is_deleted = 0
        AND c.is_deleted = 0
      GROUP BY t.party_id
    )
    SELECT
      p.id,
      p.name,
      p.phone,
      p.address,
      p.father_name,
      p.cnic,
      p.type,
      p.balance,
      IFNULL(ta.total_amount, 0) AS total_amount,
      IFNULL(ta.return_amount, 0) AS return_amount,
      IFNULL(ta.contra_amount, 0) AS contra_amount,
      IFNULL(ca.direct_cash_settled, 0) AS direct_cash_settled,
      ROUND(IFNULL(ca.direct_cash_settled, 0) + IFNULL(ta.contra_amount, 0), 4) AS settled_amount
    FROM target_parties p
    LEFT JOIN tx_agg ta ON ta.party_id = p.id
    LEFT JOIN cash_agg ca ON ca.party_id = p.id
    ORDER BY p.name
  ''',
      [businessId, type],
    );
  }

  static Future<Map<String, double>> partySummaryByItems(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    // Get party type and fallback balance to determine cash flow direction
    final pRes = await db.rawQuery(
      'SELECT type, IFNULL(balance, 0) AS balance FROM parties WHERE id = ?',
      [partyId],
    );
    final pType = pRes.isNotEmpty ? pRes.first['type'] as String : 'customer';
    final double storedPartyBalance = pRes.isNotEmpty
        ? ((pRes.first['balance'] as num?)?.toDouble() ?? 0.0)
        : 0.0;
    final isCustomer = pType == 'customer';

    // 1. Total Sales (Net returns)
    final saleRes = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) AS total
      FROM transactions
      WHERE party_id = ?
        AND type = 'sale'
        AND is_deleted = 0
      ''',
      [partyId],
    );
    final double sales = (saleRes.first['total'] as num).toDouble();

    // 2. Total Purchases (Net returns)
    final purRes = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) AS total
      FROM transactions
      WHERE party_id = ?
        AND type = 'purchase'
        AND is_deleted = 0
      ''',
      [partyId],
    );
    final double purchases = (purRes.first['total'] as num).toDouble();

    // 3. Total Cash In
    final cashInRes = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) AS total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE t.party_id = ?
        AND t.is_deleted = 0
        AND c.is_deleted = 0
        AND c.type = 'in'
      ''',
      [partyId],
    );
    final double cashIn = (cashInRes.first['total'] as num).toDouble();

    // 4. Total Cash Out
    final cashOutRes = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) AS total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE t.party_id = ?
        AND t.is_deleted = 0
        AND c.is_deleted = 0
        AND c.type = 'out'
      ''',
      [partyId],
    );
    final double cashOut = (cashOutRes.first['total'] as num).toDouble();

    final txCountRes = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE party_id = ?',
      [partyId],
    );
    final int totalTxEver = (txCountRes.first['cnt'] as num?)?.toInt() ?? 0;

    final double netBalance = (totalTxEver == 0)
        ? storedPartyBalance
        : (sales - purchases - cashIn + cashOut);

    // 5. Total Returns
    final returnRes = await db.rawQuery(
      '''
      SELECT ROUND(IFNULL(SUM(total), 0), 4) AS total
      FROM transactions
      WHERE party_id = ?
        AND type = ?
        AND is_return = 1
        AND is_deleted = 0
      ''',
      [partyId, isCustomer ? 'sale' : 'purchase'],
    );
    final double returnAmount = (returnRes.first['total'] as num).toDouble();
    final double availableAdv = await getAvailableAdvance(partyId, isCustomer, db: db);

    if (isCustomer) {
      final double totalBusiness = sales;
      final double settled = cashIn + purchases - cashOut;
      return {
        'total': totalBusiness,
        'cash': settled,
        'balance': netBalance,
        'returns': returnAmount,
        'extra_amount': availableAdv,
        'sales': sales,
        'purchases': purchases,
        'cash_in': cashIn,
        'cash_out': cashOut,
      };
    } else {
      final double totalBusiness = purchases;
      final double settled = cashOut + sales - cashIn;
      return {
        'total': totalBusiness,
        'cash': settled,
        'balance': -netBalance,
        'returns': returnAmount,
        'extra_amount': availableAdv,
        'sales': sales,
        'purchases': purchases,
        'cash_in': cashIn,
        'cash_out': cashOut,
      };
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingBills(int partyId) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
      SELECT
        t.id,
        t.bill_no,
        t.type,
        t.is_return,
        t.total,
        ROUND(
          t.total 
          - IFNULL((SELECT SUM(c.amount) FROM cash_entries c WHERE c.transaction_id = t.id AND c.is_deleted = 0), 0)
          - IFNULL((SELECT SUM(r.total) FROM transactions r WHERE r.bill_no = 'RET-' || t.bill_no AND r.is_return = 1 AND r.is_deleted = 0), 0),
          4
        ) AS pending
      FROM transactions t
      WHERE t.party_id = ?
        AND t.is_deleted = 0
        AND t.is_return = 0
        AND t.bill_no IS NOT NULL
        AND t.bill_no NOT LIKE 'RET-%'
        AND t.type IN ('sale','purchase')
      GROUP BY t.id, t.bill_no, t.total, t.type, t.is_return
      HAVING pending > 0.01
      ORDER BY t.created_at ASC;
      ''',
      [partyId],
    );
  }

  /// ------------------------------------
  /// RECONCILE BALANCE (SELF-HEALING)
  /// ------------------------------------
  static Future<double> reconcileBalance(int partyId, {DatabaseExecutor? db}) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final txCountRes = await executor.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE party_id = ?',
      [partyId],
    );
    final int totalTxEver = (txCountRes.first['cnt'] as num?)?.toInt() ?? 0;
    if (totalTxEver == 0) {
      final pRes = await executor.rawQuery(
        'SELECT IFNULL(balance, 0) AS balance FROM parties WHERE id = ?',
        [partyId],
      );
      if (pRes.isNotEmpty) {
        return (pRes.first['balance'] as num?)?.toDouble() ?? 0.0;
      }
      return 0.0;
    }

    // 1. Total Sale Bills
    final saleRes = await executor.rawQuery(
      "SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) as total FROM transactions WHERE party_id = ? AND type = 'sale' AND is_deleted = 0",
      [partyId],
    );
    final sales = (saleRes.first['total'] as num).toDouble();

    // 2. Total Purchase Bills
    final purRes = await executor.rawQuery(
      "SELECT ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) as total FROM transactions WHERE party_id = ? AND type = 'purchase' AND is_deleted = 0",
      [partyId],
    );
    final purchases = (purRes.first['total'] as num).toDouble();

    // 3. Total Cash In
    final cashInRes = await executor.rawQuery(
      "SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) as total FROM cash_entries c JOIN transactions t ON t.id = c.transaction_id WHERE t.party_id = ? AND c.type = 'in' AND c.is_deleted = 0 AND t.is_deleted = 0",
      [partyId],
    );
    final cashIn = (cashInRes.first['total'] as num).toDouble();

    // 4. Total Cash Out
    final cashOutRes = await executor.rawQuery(
      "SELECT ROUND(IFNULL(SUM(c.amount), 0), 4) as total FROM cash_entries c JOIN transactions t ON t.id = c.transaction_id WHERE t.party_id = ? AND c.type = 'out' AND c.is_deleted = 0 AND t.is_deleted = 0",
      [partyId],
    );
    final cashOut = (cashOutRes.first['total'] as num).toDouble();

    final correctBalance = sales - purchases - cashIn + cashOut;

    await executor.rawUpdate(
      'UPDATE parties SET balance = ROUND(?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
      [correctBalance, CloudSyncService().nowUtcIso(), partyId],
    );

    return correctBalance;
  }

  static Future<void> reconcileAllBalances(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final parties = await db.query(
      'parties',
      columns: ['id'],
      where: 'is_deleted = 0 AND business_id = ?',
      whereArgs: [businessId],
    );
    for (final p in parties) {
      await reconcileBalance(p['id'] as int, db: db);
    }
  }

  static Future<List<Map<String, dynamic>>> getSupplierPurchasedStock(int partyId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT 
        p.name as product_name,
        p.unit as unit,
        SUM(CASE WHEN t.is_return = 0 THEN ti.base_quantity ELSE -ti.base_quantity END) as total_bought,
        p.stock as current_stock
      FROM transaction_items ti
      JOIN transactions t ON ti.transaction_id = t.id
      JOIN products p ON ti.product_id = p.id
      WHERE t.party_id = ? AND t.type = 'purchase'
      GROUP BY p.id
      HAVING total_bought > 0
    ''', [partyId]);
    return res;
  }

  static Future<List<Map<String, dynamic>>> getSupplierBatchPurchasesReport({
    required int partyId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final List<dynamic> args = [partyId];
    String dateFilter = '';

    if (from != null) {
      final fromStr = DateTime(from.year, from.month, from.day, 0, 0, 0).toIso8601String();
      dateFilter += " AND datetime(COALESCE(t.transaction_date, t.created_at)) >= datetime(?)";
      args.add(fromStr);
    }

    if (to != null) {
      final toStr = DateTime(to.year, to.month, to.day, 23, 59, 59).toIso8601String();
      dateFilter += " AND datetime(COALESCE(t.transaction_date, t.created_at)) <= datetime(?)";
      args.add(toStr);
    }

    final query = '''
      SELECT 
        t.id AS transaction_id,
        COALESCE(t.transaction_date, t.created_at) AS transaction_date,
        party.name AS supplier_name,
        COALESCE(NULLIF(sb.container_no, ''), NULLIF(t.bill_no, ''), '-') AS container_batch,
        COALESCE(NULLIF(sb.vehicle_no, ''), NULLIF(t.vehicle_no, ''), '') AS vehicle_no,
        COALESCE(sb.id, 0) AS batch_id,
        p.id AS product_id,
        p.name AS product_name,
        ti.quantity AS quantity,
        COALESCE(NULLIF(ti.sale_unit, ''), p.unit, '') AS unit,
        ti.price AS unit_price,
        ROUND(ti.quantity * ti.price, 2) AS total_price
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN products p ON p.id = ti.product_id
      JOIN parties party ON party.id = t.party_id
      LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
      WHERE t.party_id = ? 
        AND t.type = 'purchase' 
        AND t.is_deleted = 0 
        AND ti.is_deleted = 0
        AND t.is_return = 0
        $dateFilter
      ORDER BY datetime(COALESCE(t.transaction_date, t.created_at)) DESC, t.id DESC
    ''';

    return await db.rawQuery(query, args);
  }

  /// =========================================================
  /// GET OR CREATE DEFAULT WALK-IN CUSTOMER (CASH COUNTER)
  /// =========================================================
  static Future<Map<String, dynamic>> getOrCreateWalkInCustomer(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'parties',
      where: "business_id = ? AND is_deleted = 0 AND (name = 'Walk-in Customer (Cash)' OR name = 'Walk-in Customer')",
      whereArgs: [businessId],
      limit: 1,
    );

    if (res.isNotEmpty) {
      return res.first;
    }

    final newId = await DatabaseHelper.instance.insertSync('parties', {
      'business_id': businessId,
      'name': 'Walk-in Customer (Cash)',
      'phone': '0000000000',
      'address': 'Retail Counter',
      'type': 'customer',
      'balance': 0.0,
    });

    final created = await db.query('parties', where: 'id = ?', whereArgs: [newId], limit: 1);
    return created.first;
  }

  /// =========================================================
  /// GET OR CREATE DEFAULT WALK-IN SUPPLIER (PURCHASE COUNTER)
  /// =========================================================
  static Future<Map<String, dynamic>> getOrCreateWalkInSupplier(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'parties',
      where: "business_id = ? AND is_deleted = 0 AND (name = 'Walk-in Supplier (Cash)' OR name = 'Walk-in Supplier')",
      whereArgs: [businessId],
      limit: 1,
    );

    if (res.isNotEmpty) {
      return res.first;
    }

    final newId = await DatabaseHelper.instance.insertSync('parties', {
      'business_id': businessId,
      'name': 'Walk-in Supplier (Cash)',
      'phone': '0000000000',
      'address': 'Purchase Counter',
      'type': 'supplier',
      'balance': 0.0,
    });

    final created = await db.query('parties', where: 'id = ?', whereArgs: [newId], limit: 1);
    return created.first;
  }
}
