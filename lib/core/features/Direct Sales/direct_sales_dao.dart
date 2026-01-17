import 'package:sqflite_common/sqlite_api.dart';

class DirectSalesDao {
  final Database db;
  DirectSalesDao(this.db);

  Future<void> insert({
    required int supplierId,
    required int customerId,
    required int productId,
    required int quantity,
    required double buyPrice,
    required double salePrice,
  }) async {
    final totalBuy = quantity * buyPrice;
    final totalSale = quantity * salePrice;
    final profit = totalSale - totalBuy;

    await db.insert('direct_sales', {
      'supplier_id': supplierId,
      'customer_id': customerId,
      'product_id': productId,
      'quantity': quantity,
      'buy_price': buyPrice,
      'sale_price': salePrice,
      'total_buy': totalBuy,
      'total_sale': totalSale,
      'profit': profit,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<Map<String, num>> getSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

    if (from != null) {
      where.add('date(created_at) >= date(?)');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('date(created_at) <= date(?)');
      args.add(to.toIso8601String());
    }

    final sql = '''
    SELECT
      IFNULL(SUM(total_buy),0) as total_buy,
      IFNULL(SUM(total_sale),0) as total_sale,
      IFNULL(SUM(profit),0) as profit,
      COUNT(*) as count
    FROM direct_sales
    ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
  ''';

    final r = (await db.rawQuery(sql, args)).first;
    return {
      'totalBuy': r['total_buy'] as num,
      'totalSale': r['total_sale'] as num,
      'profit': r['profit'] as num,
      'count': r['count'] as num,
    };
  }

  Future<List<Map<String, dynamic>>> getList({
    DateTime? from,
    DateTime? to,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

    if (from != null) {
      where.add('date(created_at) >= date(?)');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('date(created_at) <= date(?)');
      args.add(to.toIso8601String());
    }

    return db.rawQuery('''
    SELECT ds.*, 
           sp.name as supplier,
           cp.name as customer,
           pr.name as product
    FROM direct_sales ds
    JOIN parties sp ON sp.id = ds.supplier_id
    JOIN parties cp ON cp.id = ds.customer_id
    JOIN products pr ON pr.id = ds.product_id
    ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
    ORDER BY ds.created_at DESC
  ''', args);
  }


}
