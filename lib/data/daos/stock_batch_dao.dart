import 'package:sqflite_common/sqlite_api.dart';

import 'package:inventory_management_system/data/database/database_helper.dart';

class StockBatchDao {
  /// =========================================================
  /// CREATE STOCK BATCH (ON PURCHASE)
  /// =========================================================
  static Future<int> createBatch({
    DatabaseExecutor? db,
    required int businessId,
    required int productId,
    int? supplierId,
    required String containerNo,
    String? vehicleNo,
    required double quantityBaseUnit,
    required double purchaseRate,
    required int sourceTransactionId,
    int? investorId,
    DateTime? receivedAt,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final dateStr = (receivedAt ?? DateTime.now()).toIso8601String();

    return DatabaseHelper.instance.insertSync('stock_batches', {
      'business_id': businessId,
      'product_id': productId,
      'supplier_id': supplierId,
      'container_no': containerNo,
      'vehicle_no': vehicleNo,
      'received_qty': quantityBaseUnit,
      'remaining_qty': quantityBaseUnit,
      'purchase_rate': purchaseRate,
      'received_at': dateStr,
      'created_at': now,
      'source_transaction_id': sourceTransactionId,
      'investor_id': investorId,
    }, executor: executor);
  }

  static Future<int> addProductionStock({
    required int businessId,
    required int productId,
    required double quantity,
    required double costPrice,
    String? note,
  }) async {
    final batchNo = await getNextBatchNo(productId);
    final now = DateTime.now().toIso8601String();

    final batchId = await DatabaseHelper.instance.insertSync('stock_batches', {
      'business_id': businessId,
      'product_id': productId,
      'supplier_id': null,
      'container_no': (note != null && note.trim().isNotEmpty) ? note.trim() : 'BATCH-$batchNo',
      'received_qty': quantity,
      'remaining_qty': quantity,
      'purchase_rate': costPrice,
      'received_at': now,
      'created_at': now,
      'source_transaction_id': 0,
      'investor_id': null,
    });

    final db = await DatabaseHelper.instance.database;
    await db.rawUpdate('''
      UPDATE products 
      SET stock = (SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) FROM stock_batches WHERE product_id = ? AND is_deleted = 0),
          is_synced = 0,
          updated_at = ?
      WHERE id = ?
    ''', [productId, now, productId]);

    return batchId;
  }

  static Future<String> getNextBatchNo(
    int productId, {
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final res = await executor.rawQuery(
      '''
    SELECT MAX(CAST(container_no AS INTEGER)) AS max_no
    FROM stock_batches
    WHERE product_id = ?
  ''',
      [productId],
    );

    final maxNo = (res.first['max_no'] as int?) ?? 0;
    return (maxNo + 1).toString();
  }

  static Future<bool> batchExists(
    String containerNo, {
    int? businessId,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final where = businessId != null
        ? 'container_no = ? AND (business_id = ? OR business_id IS NULL) AND is_deleted = 0'
        : 'container_no = ? AND is_deleted = 0';
    final args = businessId != null ? [containerNo, businessId] : [containerNo];

    final res = await executor.query(
      'stock_batches',
      where: where,
      whereArgs: args,
      limit: 1,
    );

    return res.isNotEmpty;
  }

  /// =========================================================
  /// GET AVAILABLE BATCHES (FOR SALE SELECTION)
  /// =========================================================
  static Future<List<Map<String, dynamic>>> getAvailableBatches({
    required int productId,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return executor.query(
      'stock_batches',
      where: 'product_id = ? AND remaining_qty > 0 AND is_deleted = 0',
      whereArgs: [productId],
      orderBy: 'received_at ASC',
    );
  }

  /// =========================================================
  /// DEDUCT STOCK FROM A SPECIFIC BATCH
  /// =========================================================
  static Future<void> deductFromBatch({
    DatabaseExecutor? db,
    required int batchId,
    required double quantityBaseUnit,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final updated = await executor.rawUpdate(
      '''
    UPDATE stock_batches
    SET remaining_qty = ROUND(remaining_qty - ?, 4),
        is_synced = 0,
        updated_at = ?
    WHERE id = ? AND remaining_qty >= ?
  ''',
      [
        quantityBaseUnit,
        DateTime.now().toIso8601String(),
        batchId,
        quantityBaseUnit,
      ],
    );

    if (updated == 0) {
      throw Exception('Insufficient batch stock');
    }
  }

  /// =========================================================
  /// FIFO STOCK DEDUCTION (DEFAULT SALE LOGIC)
  /// =========================================================
  // static Future<void> deductFIFO({
  //   required int productId,
  //   required double quantityBaseUnit,
  // }) async {
  //   final db = await DatabaseHelper.instance.database;
  //
  //   double remainingToDeduct = quantityBaseUnit;
  //
  //   final batches = await getAvailableBatches(productId: productId);
  //
  //   for (final batch in batches) {
  //     if (remainingToDeduct <= 0) break;
  //
  //     final batchId = batch['id'] as int;
  //     final available = (batch['remaining_qty'] as num).toDouble();
  //
  //     final deductQty =
  //     available >= remainingToDeduct ? remainingToDeduct : available;
  //
  //     await deductFromBatch(
  //       batchId: batchId,
  //       quantityBaseUnit: deductQty,
  //     );
  //
  //     remainingToDeduct -= deductQty;
  //   }
  //
  //   if (remainingToDeduct > 0) {
  //     throw Exception('Insufficient stock for product $productId');
  //   }
  // }

  /// =========================================================
  /// GET TOTAL STOCK (BASE UNIT)
  /// =========================================================
  static Future<double> getTotalStock({
    required int productId,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final result = await executor.rawQuery(
      '''
    SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) AS stock
    FROM stock_batches
    WHERE product_id = ? AND is_deleted = 0
  ''',
      [productId],
    );

    return (result.first['stock'] as num).toDouble();
  }

  /// =========================================================
  /// GET STOCK BY SUPPLIER (OPTIONAL REPORT)
  /// =========================================================
  static Future<List<Map<String, dynamic>>> getStockBySupplier({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
      SELECT
        p.name AS supplier_name,
        sb.container_no,
        sb.remaining_qty
      FROM stock_batches sb
      JOIN parties p ON p.id = sb.supplier_id
      WHERE sb.product_id = ?
        AND sb.remaining_qty > 0
      ORDER BY sb.received_at
    ''',
      [productId],
    );
  }

  static Future<List<Map<String, dynamic>>> getSuppliersByProduct({
    required int productId,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final suppliers = await executor.rawQuery(
      '''
    SELECT DISTINCT p.id, p.name, p.type
    FROM stock_batches sb
    JOIN parties p ON p.id = sb.supplier_id
    WHERE sb.product_id = ? AND sb.remaining_qty > 0 AND sb.is_deleted = 0
  ''',
      [productId],
    );

    final list = suppliers.map((s) {
      final isCustomer = (s['type']?.toString().toLowerCase() == 'customer');
      final name = isCustomer ? '${s['name']} (Return Stock)' : s['name'].toString();
      return {
        'id': s['id'] as int,
        'name': name,
      };
    }).toList();

    // Check if there are in-house / self-manufactured batches (supplier_id IS NULL)
    final inHouse = await executor.rawQuery(
      '''
    SELECT COUNT(*) as count
    FROM stock_batches
    WHERE product_id = ? AND supplier_id IS NULL AND remaining_qty > 0 AND is_deleted = 0
  ''',
      [productId],
    );
    final inHouseCount = (inHouse.first['count'] as num?)?.toInt() ?? 0;

    if (inHouseCount > 0) {
      list.insert(0, {'id': -1, 'name': 'Self-Manufactured (In-House)'});
    }

    return list;
  }

  static Future<List<Map<String, dynamic>>> getBatchesForSale({
    required int productId,
    required int? supplierId,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    if (supplierId == null || supplierId == -1) {
      return executor.query(
        'stock_batches',
        where:
            'product_id = ? AND supplier_id IS NULL AND remaining_qty > 0 AND is_deleted = 0',
        whereArgs: [productId],
        orderBy: 'received_at ASC',
      );
    }

    return executor.query(
      'stock_batches',
      where:
          'product_id = ? AND supplier_id = ? AND remaining_qty > 0 AND is_deleted = 0',
      whereArgs: [productId, supplierId],
      orderBy: 'received_at ASC',
    );
  }

  static Future<Map<String, dynamic>?> getBatchBasicInfo(int batchId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery(
      '''
      SELECT 
       sb.container_no,
       sb.vehicle_no,
       sb.received_qty,
       sb.remaining_qty,
       sb.purchase_rate,
       sb.received_at,
       p.name as product_name,
       p.unit as base_unit
      FROM stock_batches sb
      JOIN products p ON p.id = sb.product_id
      WHERE sb.id = ? AND sb.is_deleted = 0
      ''',
      [batchId],
    );
    return res.isNotEmpty ? res.first : null;
  }

  static Future<List<Map<String, dynamic>>> getBatchSalesAudit(
    int batchId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery(
      '''
      SELECT 
        COALESCE(t.transaction_date, t.created_at) as sale_date,
        p.name as customer_name,
        ti.quantity,
        ti.base_quantity,
        ti.sale_unit,
        ti.base_unit,
        ti.price as unit_price,
        (ti.quantity * ti.price) as total_price
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      JOIN parties p ON p.id = t.party_id
      WHERE ti.batch_id = ? AND ti.is_deleted = 0 AND t.is_deleted = 0 AND t.type = 'sale'
      ORDER BY datetime(COALESCE(t.transaction_date, t.created_at)) ASC
      ''',
      [batchId],
    );
  }
}
