import '../../database/database_helper.dart';

class TransactionService {
  TransactionService._();

  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required String? newBillNo,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {

      // 1️⃣ Get transaction header
      final transaction = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );

      if (transaction.isEmpty) {
        throw Exception('Transaction not found');
      }

      final type = transaction.first['type'] as String;
      // expected: 'sale' or 'purchase'

      final isSale = type == 'sale';

      // 2️⃣ Load old items
      final oldItems = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 3️⃣ Reverse old stock safely
      for (final item in oldItems) {
        final productId = item['product_id'] as int;
        final qty = (item['quantity'] as num).toDouble();

        await txn.rawUpdate(
          '''
          UPDATE products
          SET stock = stock ${isSale ? '+' : '-'} ?
          WHERE id = ?
          ''',
          [qty, productId],
        );
      }

      // 4️⃣ Delete old items
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 5️⃣ Insert new items with validation
      for (final item in newItems) {
        final productId = item['product_id'] as int;
        final qty = (item['quantity'] as num).toDouble();
        final price = (item['price'] as num).toDouble();

        if (qty <= 0) {
          throw Exception('Quantity must be greater than 0');
        }

        // STOCK VALIDATION (only for sale)
        if (isSale) {
          final product = await txn.query(
            'products',
            where: 'id = ?',
            whereArgs: [productId],
            limit: 1,
          );

          final currentStock =
          (product.first['stock'] as num).toDouble();

          if (currentStock < qty) {
            throw Exception(
              'Insufficient stock for product ID $productId',
            );
          }
        }

        // Insert item
        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': productId,
          'quantity': qty,
          'price': price,
        });

        // Apply stock
        await txn.rawUpdate(
          '''
          UPDATE products
          SET stock = stock ${isSale ? '-' : '+'} ?
          WHERE id = ?
          ''',
          [qty, productId],
        );
      }

      // 6️⃣ Update transaction header
      await txn.update(
        'transactions',
        {
          'bill_no': newBillNo,
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }
}