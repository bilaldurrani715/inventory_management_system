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
    required DateTime createdAt,
  }) async {
    final totalBuy = quantity * buyPrice;
    final totalSale = quantity * salePrice;

    await db.insert('direct_sales', {
      'supplier_id': supplierId,
      'customer_id': customerId,
      'product_id': productId,
      'quantity': quantity,
      'buy_price': buyPrice,
      'sale_price': salePrice,
      'total_buy': totalBuy,
      'total_sale': totalSale,
      'profit': totalSale - totalBuy,
      'created_at': createdAt.toIso8601String(),
    });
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
  }) async {
    final totalBuy = quantity * buyPrice;
    final totalSale = quantity * salePrice;

    await db.update(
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
        'profit': totalSale - totalBuy,
        'created_at': createdAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(int id) async {
    await db.delete(
      'direct_sales',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, num>> getSummary({
    DateTime? from,
    DateTime? to,
    String? customer,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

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

    final sql = '''
  SELECT
    IFNULL(SUM(ds.total_buy),0) AS total_buy,
    IFNULL(SUM(ds.total_sale),0) AS total_sale,
    IFNULL(SUM(ds.profit),0) AS profit,
    COUNT(*) AS count
  FROM direct_sales ds
  LEFT JOIN parties pc ON pc.id = ds.customer_id
  ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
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
    DateTime? from,
    DateTime? to,
    String? customer,
  }) async {
    final where = <String>[];
    final args = <Object?>[];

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

    final sql = '''
  SELECT
    ds.*,
    pc.name AS customer,
    ps.name AS supplier,
    p.name AS product
  FROM direct_sales ds
  LEFT JOIN parties pc ON pc.id = ds.customer_id
  LEFT JOIN parties ps ON ps.id = ds.supplier_id
  LEFT JOIN products p ON p.id = ds.product_id
  ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
  ORDER BY ds.created_at DESC
  ''';

    return db.rawQuery(sql, args);
  }


}
