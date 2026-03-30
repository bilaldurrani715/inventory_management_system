import 'package:inventory_management_system/data/database/database_helper.dart';

class CashBookDao {
  /// ==========================
  /// INTERNAL HELPERS
  /// ==========================
  static DateTime _startOfDay(DateTime d) {
    return DateTime(d.year, d.month, d.day);
  }

  static DateTime _endOfDay(DateTime d) {
    return DateTime(d.year, d.month, d.day, 23, 59, 59, 999);
  }

  /// ==========================
  /// SUMMARY (IN / OUT / BAL)
  /// ==========================
  static Future<Map<String, double>> getSummary({
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>[];
    final args = <Object?>[];

    if (from != null) {
      where.add('created_at >= ?');
      args.add(_startOfDay(from).toIso8601String());
    }

    if (to != null) {
      where.add('created_at <= ?');
      args.add(_endOfDay(to).toIso8601String());
    }

    final res = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(CASE WHEN type = 'in' THEN amount END), 0), 4) AS cash_in,
        ROUND(IFNULL(SUM(CASE WHEN type = 'out' THEN amount END), 0), 4) AS cash_out
      FROM cash_entries
      WHERE is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
    ''', args);

    final cashIn = (res.first['cash_in'] as num).toDouble();
    final cashOut = (res.first['cash_out'] as num).toDouble();

    return {
      'in': cashIn,
      'out': cashOut,
      'balance': cashIn - cashOut,
    };
  }

  /// ==========================
  /// CASH ENTRIES (FILTERABLE)
  /// ==========================
  static Future<List<Map<String, dynamic>>> getEntries({
    String? type, // in | out
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>[];
    final args = <Object?>[];

    if (type != null) {
      where.add('ce.type = ?');
      args.add(type);
    }

    if (from != null) {
      where.add('ce.created_at >= ?');
      args.add(_startOfDay(from).toIso8601String());
    }

    if (to != null) {
      where.add('ce.created_at <= ?');
      args.add(_endOfDay(to).toIso8601String());
    }

    return db.rawQuery('''
      SELECT
        ce.id,
        ce.type,
        ce.amount,
        ce.created_at,
        t.type AS transaction_type
      FROM cash_entries ce
      LEFT JOIN transactions t ON t.id = ce.transaction_id
      WHERE ce.is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
      ORDER BY ce.created_at DESC
    ''', args);
  }
}
