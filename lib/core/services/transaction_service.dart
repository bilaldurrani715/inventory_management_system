import '../../database/database_helper.dart';

class TransactionService {
  TransactionService._();

  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required double newTotal,
    required String? newBillNo,
    required int newPartyId,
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
      /// 1️⃣ SALE → Reverse FIFO
      /// ===============================
      if (isSale) {
        for (final item in oldItems) {
          final productId = item['product_id'] as int;
          final baseQty =
          (item['base_quantity'] as num).toDouble();

          double restoreQty = baseQty;

          while (restoreQty > 0) {
            final batch = await txn.rawQuery('''
            SELECT id, remaining_qty, received_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty < received_qty
            ORDER BY received_at ASC
            LIMIT 1
          ''', [productId]);

            if (batch.isEmpty) break;

            final batchId = batch.first['id'] as int;
            final remaining =
            (batch.first['remaining_qty'] as num).toDouble();
            final received =
            (batch.first['received_qty'] as num).toDouble();

            final canRestore = received - remaining;
            final restore =
            restoreQty > canRestore ? canRestore : restoreQty;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty + ? WHERE id = ?',
              [restore, batchId],
            );

            restoreQty -= restore;
          }
        }
      }

      /// ===============================
      /// 2️⃣ PURCHASE → Validate & Delete old batches
      /// ===============================
      if (!isSale) {
        for (final old in oldItems) {
          final productId = old['product_id'] as int;

          final batch = await txn.query(
            'stock_batches',
            where:
            'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
            limit: 1,
          );

          if (batch.isEmpty) continue;

          final received =
          (batch.first['received_qty'] as num).toDouble();
          final remaining =
          (batch.first['remaining_qty'] as num).toDouble();

          final soldQty = received - remaining;

          final newItem = newItems.firstWhere(
                (e) => e['product_id'] == productId,
            orElse: () => {},
          );

          if (newItem.isEmpty) {
            if (soldQty > 0) {
              throw Exception(
                  'Cannot remove product. Already sold $soldQty');
            }
          } else {
            final newBase =
            (newItem['base_quantity'] as num).toDouble();

            if (newBase < soldQty) {
              throw Exception(
                  'Cannot reduce below sold quantity ($soldQty)');
            }
          }
        }

        await txn.delete(
          'stock_batches',
          where: 'source_transaction_id = ?',
          whereArgs: [transactionId],
        );
      }

      /// ===============================
      /// 3️⃣ Reverse old party balance
      /// ===============================
      if (oldPartyId != null) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance - ? WHERE id = ?',
          [oldTotal, oldPartyId],
        );
      }

      /// ===============================
      /// 4️⃣ Delete old items
      /// ===============================
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// 5️⃣ Insert new items + stock logic
      /// ===============================
      for (final item in newItems) {
        final productId = item['product_id'] as int;
        final baseQty =
        (item['base_quantity'] as num).toDouble();
        final price = (item['price'] as num).toDouble();

        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': productId,
          'batch_id': item['batch_id'],
          'quantity': item['quantity'],
          'base_quantity': baseQty,
          'price': price,
          'sale_unit': item['sale_unit'],
          'base_unit': item['base_unit'],
        });

        if (isSale) {
          double deductQty = baseQty;

          while (deductQty > 0) {
            final batch = await txn.rawQuery('''
            SELECT id, remaining_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty > 0
            ORDER BY received_at ASC
            LIMIT 1
          ''', [productId]);

            if (batch.isEmpty) {
              throw Exception('Insufficient stock');
            }

            final batchId = batch.first['id'] as int;
            final remaining =
            (batch.first['remaining_qty'] as num).toDouble();

            final deduct =
            deductQty > remaining ? remaining : deductQty;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty - ? WHERE id = ?',
              [deduct, batchId],
            );

            deductQty -= deduct;
          }
        } else {
          await txn.insert('stock_batches', {
            'product_id': productId,
            'supplier_id': newPartyId,
            'source_transaction_id': transactionId,
            'received_qty': baseQty,
            'remaining_qty': baseQty,
            'purchase_rate': price,
            'container_no': newBillNo,
            'received_at':
            DateTime.now().toIso8601String(),
          });
        }
      }

      /// ===============================
      /// 6️⃣ Update header
      /// ===============================
      await txn.update(
        'transactions',
        {
          'party_id': newPartyId,
          'bill_no': newBillNo,
          'total': newTotal
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// 7️⃣ Apply new balance
      /// ===============================
      await txn.rawUpdate(
        'UPDATE parties SET balance = balance + ? WHERE id = ?',
        [newTotal, newPartyId],
      );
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
