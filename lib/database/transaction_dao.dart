import '../core/features/transactions/transaction_screen.dart';
import 'database_helper.dart';

class TransactionDao {
  /// ==============================
  /// CREATE TRANSACTION
  /// ==============================
  static Future<int> createTransaction({
    required int businessId,
    int? partyId,
    required String type, // sale | purchase
    required double total,
    String? billNo,

    // 🔥 NEW (OPTIONAL, SALE ONLY)
    String saleMode = 'DIRECT',      // DIRECT | RESERVED
    String saleStatus = 'COMPLETED', // RESERVED | COMPLETED
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.insert('transactions', {
      'business_id': businessId,
      'party_id': partyId,
      'type': type,
      'total': total,
      'bill_no': billNo,
      'sale_mode': saleMode,
      'sale_status': saleStatus,
      'created_at': DateTime.now().toIso8601String(),
    });
  }


  /// ==============================
  /// ADD TRANSACTION ITEM
  /// ==============================
  static Future<void> addItem({
    required int transactionId,
    required int productId,
    required double saleQty,   // what user enters (FT)
    required double baseQty,   // converted (KG)
    required double price,
    required String saleUnit,
    required String baseUnit,
    required int batchId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert('transaction_items', {
      'transaction_id': transactionId,
      'product_id': productId,
      'quantity': saleQty,          // keep old column for UI
      'base_quantity': baseQty,     // 🔥 NEW (stock truth)
      'sale_unit': saleUnit,
      'base_unit': baseUnit,
      'price': price,
      'batch_id' : batchId
    });
  }


  static Future<void> reserveProductStock({
    required int productId,
    required double quantity,
  }) async {
    final db = await DatabaseHelper.instance.database;

    // ⚠️ Do NOT validate stock here
    // Batch validation already happened in UI
    await db.rawUpdate('''
    UPDATE products
    SET
      reserved_qty = reserved_qty + ?
    WHERE id = ?
  ''', [quantity, productId]);
  }





  static Future<void> releaseReservedSale(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      for (final item in items) {
        final qty = item['base_quantity'] as double;
        final productId = item['product_id'] as int;

        await txn.rawUpdate('''
        UPDATE products
        SET reserved_qty = reserved_qty - ?
        WHERE id = ? AND reserved_qty >= ?
      ''', [qty, productId, qty]);
      }

      await txn.update(
        'transactions',
        {
          'sale_status': 'COMPLETED',
          'release_date': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }




  static Future<Map<String, dynamic>> getTransactionWithItems(int txId) async {
    final db = await DatabaseHelper.instance.database;

    final tx = await db.query(
      'transactions',
      where: 'id = ?',
      whereArgs: [txId],
      limit: 1,
    );

    if (tx.isEmpty) {
      throw Exception('Transaction not found');
    }

    final items = await db.rawQuery('''
    SELECT
      ti.product_id,
      ti.quantity,
      ti.base_quantity,
      ti.price,
      ti.sale_unit,
      ti.base_unit,
      ti.batch_id
    FROM transaction_items ti
    WHERE ti.transaction_id = ?
  ''', [txId]);

    return {
      ...tx.first,
      'items': items,
    };
  }




  /// ==============================
  /// CASH ENTRY
  /// ==============================
  static Future<void> cashEntry({
    required int transactionId,
    required String type, // in | out
    required double amount,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert('cash_entries', {
      'transaction_id': transactionId,
      'type': type,
      'amount': amount,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// ==============================
  /// PARTY BALANCE
  /// ==============================
  static Future<void> updatePartyBalance({
    required int partyId,
    required double amount,
    required bool increase,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.rawUpdate('''
      UPDATE parties
      SET balance = balance ${increase ? '+' : '-'} ?
      WHERE id = ?
    ''', [amount, partyId]);
  }

  /// ==============================
  /// PAYMENT DETAILS
  /// ==============================
  static Future<void> savePaymentDetails({
    required int transactionId,
    required PaymentType paymentType,
    String? bankName,
    String? account,
    String? ref,
    required DateTime date,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.insert('payment_details', {
      'transaction_id': transactionId,
      'payment_type': paymentType == PaymentType.cash ? 'cash' : 'bank',
      'bank_name': bankName,
      'account': account,
      'transaction_ref': ref,
      'payment_date': date.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}
