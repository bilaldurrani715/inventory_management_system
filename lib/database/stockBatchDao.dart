import '../../../database/database_helper.dart';

class StockBatchDao {
  /// =========================================================
  /// CREATE STOCK BATCH (ON PURCHASE)
  /// =========================================================
  static Future<int> createBatch({
    required int productId,
    required int supplierId,
    required String containerNo,
    required double quantityBaseUnit, // ALWAYS base unit (KG)
    required double purchaseRate,
    required int sourceTransactionId,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    return db.insert('stock_batches', {
      'product_id': productId,
      'supplier_id': supplierId,
      'container_no': containerNo,
      'received_qty': quantityBaseUnit,
      'remaining_qty': quantityBaseUnit,
      'purchase_rate': purchaseRate,
      'received_at': now,
      'created_at': now,
      'source_transaction_id': sourceTransactionId,
    });
  }

  static Future<String> getNextBatchNo(int productId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
    SELECT MAX(CAST(container_no AS INTEGER)) AS max_no
    FROM stock_batches
    WHERE product_id = ?
  ''', [productId]);

    final maxNo = (res.first['max_no'] as int?) ?? 0;
    return (maxNo + 1).toString();
  }


  static Future<bool> batchExists(String containerNo) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.query(
      'stock_batches',
      where: 'container_no = ?',
      whereArgs: [containerNo],
      limit: 1,
    );

    return res.isNotEmpty;
  }


  /// =========================================================
  /// GET AVAILABLE BATCHES (FOR SALE SELECTION)
  /// =========================================================
  static Future<List<Map<String, dynamic>>> getAvailableBatches({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.query(
      'stock_batches',
      where: 'product_id = ? AND remaining_qty > 0',
      whereArgs: [productId],
      orderBy: 'received_at ASC', // FIFO
    );
  }

  /// =========================================================
  /// DEDUCT STOCK FROM A SPECIFIC BATCH
  /// =========================================================
  static Future<void> deductFromBatch({
    required int batchId,
    required double quantityBaseUnit,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.rawUpdate('''
      UPDATE stock_batches
      SET remaining_qty = remaining_qty - ?
      WHERE id = ? AND remaining_qty >= ?
    ''', [quantityBaseUnit, batchId, quantityBaseUnit]);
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
  }) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery('''
      SELECT IFNULL(SUM(remaining_qty), 0) AS stock
      FROM stock_batches
      WHERE product_id = ?
    ''', [productId]);

    return (result.first['stock'] as num).toDouble();
  }

  /// =========================================================
  /// GET STOCK BY SUPPLIER (OPTIONAL REPORT)
  /// =========================================================
  static Future<List<Map<String, dynamic>>> getStockBySupplier({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
      SELECT
        p.name AS supplier_name,
        sb.container_no,
        sb.remaining_qty
      FROM stock_batches sb
      JOIN parties p ON p.id = sb.supplier_id
      WHERE sb.product_id = ?
        AND sb.remaining_qty > 0
      ORDER BY sb.received_at
    ''', [productId]);
  }

  // StockBatchDao
  static Future<List<Map<String, dynamic>>> getSuppliersByProduct({
    required int productId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.rawQuery('''
    SELECT DISTINCT p.id, p.name
    FROM stock_batches sb
    JOIN parties p ON p.id = sb.supplier_id
    WHERE sb.product_id = ? AND sb.remaining_qty > 0
  ''', [productId]);
  }

  static Future<List<Map<String, dynamic>>> getBatchesForSale({
    required int productId,
    required int supplierId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.query(
      'stock_batches',
      where: 'product_id = ? AND supplier_id = ? AND remaining_qty > 0',
      whereArgs: [productId, supplierId],
      orderBy: 'received_at ASC',
    );
  }

}
