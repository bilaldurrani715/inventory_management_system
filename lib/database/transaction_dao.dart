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
  }) async {
    final db = await DatabaseHelper.instance.database;

    return db.insert('transactions', {
      'business_id': businessId,
      'party_id': partyId,
      'type': type,
      'total': total,
      'bill_no': billNo,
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
    });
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
