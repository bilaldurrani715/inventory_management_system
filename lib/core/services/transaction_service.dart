import '../../database/database_helper.dart';

class TransactionService {
  TransactionService._();

  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required double newTotal,
    required String? newBillNo,
    required int? newPartyId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final tx = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );

      if (tx.isEmpty) {
        throw Exception('Transaction not found');
      }

      final type = tx.first['type'] as String;
      final oldPartyId = tx.first['party_id'] as int?;
      final oldTotal = (tx.first['total'] as num).toDouble();

      final isSale = type == 'sale';

      final oldItems = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// SALE UPDATE LOGIC
      /// ===============================
      if (isSale) {
        // 1️⃣ Reverse FIFO
        for (final item in oldItems) {
          final productId = item['product_id'] as int;
          final baseQty = (item['base_quantity'] as num).toDouble();

          double remainingToRestore = baseQty;

          while (remainingToRestore > 0) {
            final batch = await txn.rawQuery(
              '''
            SELECT id, remaining_qty, received_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty < received_qty
            ORDER BY received_at ASC
            LIMIT 1
          ''',
              [productId],
            );

            if (batch.isEmpty) break;

            final batchId = batch.first['id'] as int;
            final remainingQty = (batch.first['remaining_qty'] as num)
                .toDouble();
            final receivedQty = (batch.first['received_qty'] as num).toDouble();

            final canRestore = receivedQty - remainingQty;
            final restoreQty = remainingToRestore > canRestore
                ? canRestore
                : remainingToRestore;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty + ? WHERE id = ?',
              [restoreQty, batchId],
            );

            remainingToRestore -= restoreQty;
          }
        }
      }

      /// ===============================
      /// PURCHASE UPDATE LOGIC
      /// ===============================
      if (!isSale) {
        for (final item in oldItems) {
          final productId = item['product_id'] as int;

          final batch = await txn.query(
            'stock_batches',
            where: 'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
            limit: 1,
          );

          if (batch.isEmpty) {
            throw Exception('Batch not found');
          }

          final received = (batch.first['received_qty'] as num).toDouble();
          final remaining = (batch.first['remaining_qty'] as num).toDouble();

          final soldQty = received - remaining;

          final newItem = newItems.firstWhere(
            (e) => e['product_id'] == productId,
          );

          final newBase = (newItem['base_quantity'] as num).toDouble();

          if (newBase < soldQty) {
            throw Exception(
              'Cannot reduce purchase below sold quantity (${soldQty.toStringAsFixed(2)})',
            );
          }

          await txn.update(
            'stock_batches',
            {
              'received_qty': newBase,
              'remaining_qty': newBase - soldQty,
              'purchase_rate': newItem['price'],
              'container_no': newBillNo,
            },
            where: 'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
          );
        }
      }

      /// ===============================
      /// REVERSE OLD PARTY BALANCE
      /// ===============================
      if (oldPartyId != null) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance - ? WHERE id = ?',
          [oldTotal, oldPartyId],
        );
      }

      /// ===============================
      /// DELETE OLD ITEMS
      /// ===============================
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// INSERT NEW ITEMS
      /// ===============================
      for (final item in newItems) {
        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': item['product_id'],
          'batch_id': item['batch_id'],
          'quantity': item['quantity'],
          'base_quantity': item['base_quantity'],
          'price': item['price'],
          'sale_unit': item['sale_unit'],
          'base_unit': item['base_unit'],
        });

        if (isSale) {
          double remainingToDeduct = (item['base_quantity'] as num).toDouble();
          final productId = item['product_id'] as int;

          while (remainingToDeduct > 0) {
            final batch = await txn.rawQuery(
              '''
            SELECT id, remaining_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty > 0
            ORDER BY received_at ASC
            LIMIT 1
          ''',
              [productId],
            );

            if (batch.isEmpty) {
              throw Exception('Insufficient stock');
            }

            final batchId = batch.first['id'] as int;
            final remainingQty = (batch.first['remaining_qty'] as num)
                .toDouble();

            final deduct = remainingToDeduct > remainingQty
                ? remainingQty
                : remainingToDeduct;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty - ? WHERE id = ?',
              [deduct, batchId],
            );

            remainingToDeduct -= deduct;
          }
        }
      }

      /// ===============================
      /// UPDATE HEADER
      /// ===============================
      await txn.update(
        'transactions',
        {'party_id': newPartyId, 'bill_no': newBillNo, 'total': newTotal},
        where: 'id = ?',
        whereArgs: [transactionId],
      );

      if (!isSale && newPartyId != null) {
        await txn.rawUpdate(
          '''
    UPDATE stock_batches
    SET supplier_id = ?
    WHERE source_transaction_id = ?
    ''',
          [newPartyId, transactionId],
        );
      }

      /// ===============================
      /// APPLY NEW PARTY BALANCE
      /// ===============================
      if (newPartyId != null) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance + ? WHERE id = ?',
          [newTotal, newPartyId],
        );
      }
    });
  }

  static Future<void> deleteTransaction(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // 1️⃣ Get transaction
      final tx = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );

      if (tx.isEmpty) {
        throw Exception('Transaction not found');
      }

      final type = tx.first['type'] as String;
      final partyId = tx.first['party_id'] as int?;
      final total = (tx.first['total'] as num).toDouble();

      // 2️⃣ Get transaction items
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 3️⃣ STOCK REVERSAL
      for (final item in items) {
        final productId = item['product_id'] as int;
        final baseQty =
            (item['base_quantity'] as num?)?.toDouble() ??
            (item['quantity'] as num).toDouble();

        /// SALE DELETE → RESTORE FIFO
        if (type == 'sale') {
          double remainingToRestore = baseQty;

          while (remainingToRestore > 0) {
            final batch = await txn.rawQuery(
              '''
            SELECT id, remaining_qty, received_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty < received_qty
            ORDER BY received_at ASC
            LIMIT 1
          ''',
              [productId],
            );

            if (batch.isEmpty) break;

            final batchId = batch.first['id'] as int;
            final remainingQty = (batch.first['remaining_qty'] as num)
                .toDouble();
            final receivedQty = (batch.first['received_qty'] as num).toDouble();

            final canRestore = receivedQty - remainingQty;
            final restoreQty = remainingToRestore > canRestore
                ? canRestore
                : remainingToRestore;

            await txn.rawUpdate(
              '''
            UPDATE stock_batches
            SET remaining_qty = remaining_qty + ?
            WHERE id = ?
          ''',
              [restoreQty, batchId],
            );

            remainingToRestore -= restoreQty;
          }
        }

        /// PURCHASE DELETE → BLOCK IF SOLD
        if (type == 'purchase') {
          final soldCheck = await txn.rawQuery(
            '''
          SELECT SUM(received_qty - remaining_qty) AS sold
          FROM stock_batches
          WHERE source_transaction_id = ?
            AND product_id = ?
        ''',
            [transactionId, productId],
          );

          final sold = (soldCheck.first['sold'] as num?)?.toDouble() ?? 0;

          if (sold > 0) {
            throw Exception('Cannot delete purchase. Stock already sold.');
          }

          await txn.delete(
            'stock_batches',
            where: 'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
          );
        }
      }

      // 4️⃣ Reverse party balance
      if (partyId != null) {
        await txn.rawUpdate(
          '''
        UPDATE parties
        SET balance = balance - ?
        WHERE id = ?
      ''',
          [total, partyId],
        );
      }

      // 5️⃣ Delete journal entries
      await txn.rawDelete(
        '''
      DELETE FROM journal_lines
      WHERE journal_entry_id IN (
        SELECT id FROM journal_entries WHERE source_id = ?
      )
    ''',
        [transactionId],
      );

      await txn.delete(
        'journal_entries',
        where: 'source_id = ?',
        whereArgs: [transactionId],
      );

      // 6️⃣ Delete children
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      await txn.delete(
        'cash_entries',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      await txn.delete(
        'payment_details',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 7️⃣ Delete transaction
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }
}
