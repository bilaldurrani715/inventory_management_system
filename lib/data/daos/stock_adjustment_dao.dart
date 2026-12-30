import 'dart:convert';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class StockAdjustmentDao {
  /// =========================================================
  /// 1. ZERO OUT PRODUCT STOCK (WITH BATCH SNAPSHOT & AUDIT)
  /// =========================================================
  static Future<bool> zeroOutStock({
    required int businessId,
    required int productId,
    required String reason,
    DatabaseExecutor? executor,
  }) async {
    final now = DateTime.now().toIso8601String();

    Future<bool> runZeroOut(DatabaseExecutor txn) async {
      // 1. Fetch active batches that currently hold stock
      final activeBatches = await txn.rawQuery(
        '''
        SELECT id, container_no, remaining_qty, purchase_rate 
        FROM stock_batches 
        WHERE product_id = ? AND remaining_qty > 0 AND (is_deleted = 0 OR is_deleted IS NULL)
        ORDER BY id ASC
        ''',
        [productId],
      );

      double currentStock = 0.0;
      final List<Map<String, dynamic>> snapshotList = [];

      for (final b in activeBatches) {
        final rem = (b['remaining_qty'] as num).toDouble();
        currentStock += rem;
        snapshotList.add({
          'batch_id': b['id'],
          'container_no': b['container_no'],
          'remaining_qty': rem,
          'purchase_rate': (b['purchase_rate'] as num?)?.toDouble() ?? 0.0,
        });
      }

      if (currentStock <= 0) {
        return false; // Already zero stock
      }

      // 2. Insert Audit Record into stock_adjustments
      await DatabaseHelper.instance.insertSync(
        'stock_adjustments',
        {
          'business_id': businessId,
          'product_id': productId,
          'action_type': 'ZERO_OUT',
          'previous_stock': currentStock,
          'new_stock': 0.0,
          'difference_qty': -currentStock,
          'reason': reason.trim().isEmpty ? 'Manual Zero Out' : reason.trim(),
          'batches_snapshot': jsonEncode(snapshotList),
          'created_at': now,
        },
        executor: txn,
      );

      // 3. Set remaining_qty = 0 on all active batches (Purchase invoices/received_qty remain unchanged!)
      await txn.rawUpdate(
        '''
        UPDATE stock_batches 
        SET remaining_qty = 0, is_synced = 0, updated_at = ?
        WHERE product_id = ? AND remaining_qty > 0 AND (is_deleted = 0 OR is_deleted IS NULL)
        ''',
        [now, productId],
      );

      // 4. Update products.stock = 0
      await txn.rawUpdate(
        '''
        UPDATE products 
        SET stock = 0, is_synced = 0, updated_at = ?
        WHERE id = ?
        ''',
        [now, productId],
      );

      return true;
    }

    if (executor != null) {
      return await runZeroOut(executor);
    }
    final db = await DatabaseHelper.instance.database;
    return await db.transaction<bool>(runZeroOut);
  }

  /// =========================================================
  /// 2. RESTORE ZEROED OUT STOCK FROM SNAPSHOT
  /// =========================================================
  static Future<double> restoreStock({
    required int adjustmentId,
    required int businessId,
    String? note,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    return await db.transaction<double>((txn) async {
      final adjList = await txn.rawQuery(
        '''
        SELECT * FROM stock_adjustments 
        WHERE id = ? AND (is_deleted = 0 OR is_deleted IS NULL)
        LIMIT 1
        ''',
        [adjustmentId],
      );

      if (adjList.isEmpty) {
        throw Exception('Adjustment record not found.');
      }

      final adj = adjList.first;
      final productId = adj['product_id'] as int;
      final snapshotRaw = adj['batches_snapshot'] as String?;

      if (snapshotRaw == null || snapshotRaw.trim().isEmpty) {
        throw Exception('No batch snapshot found to restore.');
      }

      final List<dynamic> snapshot = jsonDecode(snapshotRaw);
      double restoredTotal = 0.0;

      for (final item in snapshot) {
        final batchId = item['batch_id'] as int;
        final qty = (item['remaining_qty'] as num).toDouble();

        // Check if the batch still exists
        final existingBatch = await txn.rawQuery(
          'SELECT id FROM stock_batches WHERE id = ?',
          [batchId],
        );

        if (existingBatch.isNotEmpty) {
          await txn.rawUpdate(
            '''
            UPDATE stock_batches 
            SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ?
            WHERE id = ?
            ''',
            [qty, now, batchId],
          );
        } else {
          // If batch was deleted, create an adjustment batch to restore the qty
          final containerNo = item['container_no'] ?? 'RESTORE-ADJ';
          final purchaseRate = (item['purchase_rate'] as num?)?.toDouble() ?? 0.0;
          await DatabaseHelper.instance.insertSync(
            'stock_batches',
            {
              'business_id': businessId,
              'product_id': productId,
              'supplier_id': null,
              'container_no': containerNo.toString(),
              'received_qty': qty,
              'remaining_qty': qty,
              'purchase_rate': purchaseRate,
              'received_at': now,
              'created_at': now,
              'source_transaction_id': 0,
              'investor_id': null,
            },
            executor: txn,
          );
        }

        restoredTotal += qty;
      }

      // Check previous current stock
      final currentStockRes = await txn.rawQuery(
        '''
        SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) as stock 
        FROM stock_batches 
        WHERE product_id = ? AND (is_deleted = 0 OR is_deleted IS NULL)
        ''',
        [productId],
      );
      final newTotalStock = (currentStockRes.first['stock'] as num?)?.toDouble() ?? restoredTotal;
      final prevStock = (newTotalStock - restoredTotal) > 0 ? (newTotalStock - restoredTotal) : 0.0;

      // Log Restore Action in stock_adjustments
      await DatabaseHelper.instance.insertSync(
        'stock_adjustments',
        {
          'business_id': businessId,
          'product_id': productId,
          'action_type': 'RESTORE',
          'previous_stock': prevStock,
          'new_stock': newTotalStock,
          'difference_qty': restoredTotal,
          'reason': (note != null && note.trim().isNotEmpty)
              ? note.trim()
              : 'Restored from Audit #$adjustmentId',
          'batches_snapshot': null,
          'created_at': now,
        },
        executor: txn,
      );

      // Update products.stock
      await txn.rawUpdate(
        '''
        UPDATE products 
        SET stock = ?, is_synced = 0, updated_at = ?
        WHERE id = ?
        ''',
        [newTotalStock, now, productId],
      );

      return restoredTotal;
    });
  }

  /// =========================================================
  /// 3. CUSTOM STOCK ADJUSTMENT (SET STOCK TO SPECIFIC VALUE)
  /// =========================================================
  static Future<void> adjustStockCustom({
    required int businessId,
    required int productId,
    required double targetStock,
    required String reason,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      // 1. Get current stock
      final stockRes = await txn.rawQuery(
        '''
        SELECT ROUND(IFNULL(SUM(remaining_qty), 0), 4) as stock 
        FROM stock_batches 
        WHERE product_id = ? AND (is_deleted = 0 OR is_deleted IS NULL)
        ''',
        [productId],
      );
      final currentStock = (stockRes.first['stock'] as num?)?.toDouble() ?? 0.0;
      final diff = targetStock - currentStock;

      if ((diff).abs() < 0.0001) {
        return; // No change
      }

      if (targetStock <= 0) {
        // Zero out (reuse active transaction to avoid nested db.transaction deadlock)
        await zeroOutStock(
          businessId: businessId,
          productId: productId,
          reason: reason,
          executor: txn,
        );
        return;
      }

      if (diff > 0) {
        // Increasing stock: add to latest batch or create adjustment batch
        final latestBatch = await txn.rawQuery(
          '''
          SELECT id, purchase_rate FROM stock_batches 
          WHERE product_id = ? AND (is_deleted = 0 OR is_deleted IS NULL)
          ORDER BY id DESC LIMIT 1
          ''',
          [productId],
        );

        if (latestBatch.isNotEmpty) {
          final batchId = latestBatch.first['id'] as int;
          await txn.rawUpdate(
            '''
            UPDATE stock_batches 
            SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ?
            WHERE id = ?
            ''',
            [diff, now, batchId],
          );
        } else {
          // No batch exists, create an opening adjustment batch
          await DatabaseHelper.instance.insertSync(
            'stock_batches',
            {
              'business_id': businessId,
              'product_id': productId,
              'supplier_id': null,
              'container_no': 'STOCK-ADJUST',
              'received_qty': diff,
              'remaining_qty': diff,
              'purchase_rate': 0.0,
              'received_at': now,
              'created_at': now,
              'source_transaction_id': 0,
              'investor_id': null,
            },
            executor: txn,
          );
        }
      } else {
        // Decreasing stock: deduct diff (which is negative) from latest active batches
        double toDeduct = -diff;
        final batches = await txn.rawQuery(
          '''
          SELECT id, remaining_qty FROM stock_batches 
          WHERE product_id = ? AND remaining_qty > 0 AND (is_deleted = 0 OR is_deleted IS NULL)
          ORDER BY id DESC
          ''',
          [productId],
        );

        for (final b in batches) {
          if (toDeduct <= 0) break;
          final batchId = b['id'] as int;
          final rem = (b['remaining_qty'] as num).toDouble();
          final deduct = rem >= toDeduct ? toDeduct : rem;

          await txn.rawUpdate(
            '''
            UPDATE stock_batches 
            SET remaining_qty = ROUND(remaining_qty - ?, 4), is_synced = 0, updated_at = ?
            WHERE id = ?
            ''',
            [deduct, now, batchId],
          );
          toDeduct -= deduct;
        }
      }

      // Log adjustment in stock_adjustments
      await DatabaseHelper.instance.insertSync(
        'stock_adjustments',
        {
          'business_id': businessId,
          'product_id': productId,
          'action_type': 'ADJUST',
          'previous_stock': currentStock,
          'new_stock': targetStock,
          'difference_qty': diff,
          'reason': reason.trim().isEmpty ? 'Manual Stock Adjustment' : reason.trim(),
          'batches_snapshot': null,
          'created_at': now,
        },
        executor: txn,
      );

      // Update products.stock
      await txn.rawUpdate(
        '''
        UPDATE products 
        SET stock = ?, is_synced = 0, updated_at = ?
        WHERE id = ?
        ''',
        [targetStock, now, productId],
      );
    });
  }

  /// =========================================================
  /// 4. GET AUDIT HISTORY FOR PRODUCT
  /// =========================================================
  static Future<List<Map<String, dynamic>>> getHistory(int productId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery(
      '''
      SELECT * FROM stock_adjustments 
      WHERE product_id = ? AND (is_deleted = 0 OR is_deleted IS NULL)
      ORDER BY id DESC
      ''',
      [productId],
    );
  }
}
