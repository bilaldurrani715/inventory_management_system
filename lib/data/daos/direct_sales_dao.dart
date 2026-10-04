import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class DirectSalesDao {
  final Database db;
  DirectSalesDao(this.db);

  Future<void> insert({
    required int businessId,
    required int supplierId,
    required int customerId,
    required int productId,
    required int quantity,
    required double buyPrice,
    required double salePrice,
    required DateTime createdAt,
    String paymentType = 'cash',
    int? bankAccountId,
    String? bankName,
    String? accountNumber,
    String? transactionRef,
    String? note,
  }) async {
    final totalBuy = double.parse((quantity * buyPrice).toStringAsFixed(4));
    final totalSale = double.parse((quantity * salePrice).toStringAsFixed(4));
    final profit = double.parse((totalSale - totalBuy).toStringAsFixed(4));
    final isBank = paymentType.toLowerCase() == 'bank';

    await DatabaseHelper.instance.insertSync('direct_sales', {
      'business_id': businessId,
      'supplier_id': supplierId,
      'customer_id': customerId,
      'product_id': productId,
      'quantity': quantity,
      'buy_price': buyPrice,
      'sale_price': salePrice,
      'total_buy': totalBuy,
      'total_sale': totalSale,
      'profit': profit,
      'payment_type': isBank ? 'bank' : 'cash',
      'bank_account_id': isBank ? bankAccountId : null,
      'bank_name': isBank ? bankName : null,
      'account_number': isBank ? accountNumber : null,
      'transaction_ref': isBank ? transactionRef : null,
      'note': note?.trim(),
      'created_at': createdAt.toIso8601String(),
    }, executor: db);
  }

  Future<void> update({
    required int id,
    required int supplierId,
    required int customerId,
    required int productId,
    required int quantity,
    required double buyPrice,
    required double salePrice,
    required DateTime createdAt,
    String paymentType = 'cash',
    int? bankAccountId,
    String? bankName,
    String? accountNumber,
    String? transactionRef,
    String? note,
  }) async {
    final totalBuy = double.parse((quantity * buyPrice).toStringAsFixed(4));
    final totalSale = double.parse((quantity * salePrice).toStringAsFixed(4));
    final profit = double.parse((totalSale - totalBuy).toStringAsFixed(4));
    final isBank = paymentType.toLowerCase() == 'bank';

    await DatabaseHelper.instance.updateSync(
      'direct_sales',
      {
        'supplier_id': supplierId,
        'customer_id': customerId,
        'product_id': productId,
        'quantity': quantity,
        'buy_price': buyPrice,
        'sale_price': salePrice,
        'total_buy': totalBuy,
        'total_sale': totalSale,
        'profit': profit,
        'payment_type': isBank ? 'bank' : 'cash',
        'bank_account_id': isBank ? bankAccountId : null,
        'bank_name': isBank ? bankName : null,
        'account_number': isBank ? accountNumber : null,
        'transaction_ref': isBank ? transactionRef : null,
        'note': note?.trim(),
        'created_at': createdAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
      executor: db,
    );
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.deleteSync(
      'direct_sales',
      where: 'id = ?',
      whereArgs: [id],
      executor: db,
    );
  }

  Future<Map<String, num>> getSummary({
    required int businessId,
    DateTime? from,
    DateTime? to,
    String? customer,
  }) async {
    final where = <String>['ds.business_id = ?'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('date(ds.created_at) >= date(?)');
      args.add(from.toIso8601String());
    }

    if (to != null) {
      where.add('date(ds.created_at) <= date(?)');
      args.add(to.toIso8601String());
    }

    if (customer != null && customer.isNotEmpty) {
      where.add('pc.name LIKE ?');
      args.add('%$customer%');
    }

    final sql =
        '''
  SELECT
    ROUND(IFNULL(SUM(ds.total_buy),0), 4) AS total_buy,
    ROUND(IFNULL(SUM(ds.total_sale),0), 4) AS total_sale,
    ROUND(IFNULL(SUM(ds.profit),0), 4) AS profit,
    COUNT(*) AS count
  FROM direct_sales ds
  LEFT JOIN parties pc ON pc.id = ds.customer_id
  WHERE ds.is_deleted = 0 ${where.isEmpty ? '' : 'AND ${where.join(' AND ')}'}
  ''';

    final r = (await db.rawQuery(sql, args)).first;

    return {
      'totalBuy': (r['total_buy'] as num?) ?? 0,
      'totalSale': (r['total_sale'] as num?) ?? 0,
      'profit': (r['profit'] as num?) ?? 0,
      'count': (r['count'] as num?) ?? 0,
    };
  }

  Future<List<Map<String, dynamic>>> getList({
    required int businessId,
    DateTime? from,
    DateTime? to,
    String? customer,
  }) async {
    final where = <String>['ds.business_id = ?'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('date(ds.created_at) >= date(?)');
      args.add(from.toIso8601String());
    }

    if (to != null) {
      where.add('date(ds.created_at) <= date(?)');
      args.add(to.toIso8601String());
    }

    if (customer != null && customer.isNotEmpty) {
      where.add('pc.name LIKE ?');
      args.add('%$customer%');
    }

    final sql =
        '''
  SELECT
    ds.*,
    pc.name AS customer,
    ps.name AS supplier,
    p.name AS product
  FROM direct_sales ds
  LEFT JOIN parties pc ON pc.id = ds.customer_id
  LEFT JOIN parties ps ON ps.id = ds.supplier_id
  LEFT JOIN products p ON p.id = ds.product_id
  WHERE ds.is_deleted = 0 ${where.isEmpty ? '' : 'AND ${where.join(' AND ')}'}
  ORDER BY ds.created_at DESC
  ''';

    return db.rawQuery(sql, args);
  }
}
