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
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['c.business_id = ?'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('c.created_at >= ?');
      args.add(_startOfDay(from).toIso8601String());
    }

    if (to != null) {
      where.add('c.created_at <= ?');
      args.add(_endOfDay(to).toIso8601String());
    }

    final res = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(CASE WHEN c.type = 'in' THEN c.amount END), 0), 4) AS cash_in,
        ROUND(IFNULL(SUM(CASE WHEN c.type = 'out' THEN c.amount END), 0), 4) AS cash_out
      FROM cash_entries c
      LEFT JOIN transactions t ON t.id = c.transaction_id
      WHERE c.is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
    ''', args);

    final cashIn = (res.first['cash_in'] as num).toDouble();
    final cashOut = (res.first['cash_out'] as num).toDouble();

    return {'in': cashIn, 'out': cashOut, 'balance': cashIn - cashOut};
  }

  /// ==========================
  /// CASH ENTRIES (FILTERABLE)
  /// ==========================
  static Future<List<Map<String, dynamic>>> getEntries({
    required int businessId,
    String? type, // in | out
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['ce.business_id = ?'];
    final args = <Object?>[businessId];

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

    final raw = await db.rawQuery('''
      SELECT
        ce.id,
        ce.voucher_id,
        ce.type,
        ce.amount,
        ce.created_at,
        ce.source,
        t.type AS transaction_type,
        t.bill_no,
        t.total AS bill_total,
        t.created_at AS bill_date,
        p.name AS party_name,
        pd.payment_type,
        pd.bank_name,
        pd.account,
        pd.transaction_ref
      FROM cash_entries ce
      LEFT JOIN transactions t ON t.id = ce.transaction_id
      LEFT JOIN parties p ON p.id = t.party_id
      LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
      WHERE ce.is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
      ORDER BY ce.created_at DESC
    ''', args);

    final List<Map<String, dynamic>> consolidated = [];
    final Map<String, Map<String, dynamic>> voucherGroups = {};

    for (final row in raw) {
      final String? voucherId = row['voucher_id'] as String?;
      if (voucherId != null && voucherId.isNotEmpty) {
        final double itemAmt = (row['amount'] as num?)?.toDouble() ?? 0.0;
        final double itemBillTotal = (row['bill_total'] as num?)?.toDouble() ?? 0.0;
        final String? itemBillNo = row['bill_no'] as String?;
        final dynamic itemBillDate = row['bill_date'] ?? row['created_at'];

        final billDisplay = itemBillNo ?? (itemBillTotal == 0 ? 'Advance / Excess' : 'Invoice #${row['id']}');

        if (!voucherGroups.containsKey(voucherId)) {
          final group = Map<String, dynamic>.from(row);
          group['is_lump_sum'] = true;
          group['amount'] = itemAmt;
          group['settlement_items'] = <Map<String, dynamic>>[
            {
              'bill_no': billDisplay,
              'paid_amount': itemAmt,
              'bill_total': itemBillTotal,
              'bill_date': itemBillDate,
            }
          ];
          voucherGroups[voucherId] = group;
          consolidated.add(group);
        } else {
          final group = voucherGroups[voucherId]!;
          group['amount'] = ((group['amount'] as num?)?.toDouble() ?? 0.0) + itemAmt;
          (group['settlement_items'] as List<Map<String, dynamic>>).add({
            'bill_no': billDisplay,
            'paid_amount': itemAmt,
            'bill_total': itemBillTotal,
            'bill_date': itemBillDate,
          });
        }
      } else {
        final single = Map<String, dynamic>.from(row);
        single['is_lump_sum'] = false;
        consolidated.add(single);
      }
    }

    return consolidated;
  }
}
