import 'package:inventory_management_system/data/database/database_helper.dart';

class SalesDao {
  /// SAVE FULL SALE (TRANSACTION)
  ///
  ///
  static Future<void> createSale({
    required int productId,
    int? variantId,
    required double quantity,
    required double unitPrice,
    required String paymentMethod,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final totalAmount = quantity * unitPrice;
    final saleDate = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      // 1️⃣ Insert sale
      final saleId = await txn.insert('sales', {
        'productId': productId,
        'variantId': variantId,
        'quantity': quantity,
        'unitPrice': unitPrice,
        'totalAmount': totalAmount,
        'saleDate': saleDate,
      });

      // 2️⃣ Insert payment
      await txn.insert('sales_payments', {
        'saleId': saleId,
        'method': paymentMethod,
        'amount': totalAmount,
      });

      // 3️⃣ Deduct stock
      await txn.insert('stock', {
        'variantId': variantId,
        'quantity': -quantity, // ⬅️ NEGATIVE = STOCK OUT
      });
    });
  }

  /// ----------------------------
  /// SALES HISTORY (REPORTS)
  /// ----------------------------
  static Future<List<Map<String, dynamic>>> getSalesHistory() async {
    final db = await DatabaseHelper.instance.database;

    return await db.rawQuery('''
      SELECT 
        s.id,
        p.name AS productName,
        p.category,
        s.quantity,
        s.unitPrice,
        s.totalAmount,
        s.saleDate
      FROM sales s
      JOIN products p ON p.id = s.productId
      ORDER BY s.saleDate DESC
    ''');
  }

}
