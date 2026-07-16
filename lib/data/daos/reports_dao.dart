import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/models/trial_balance_row.dart';

class ReportDao {
  /// ==========================
  /// 1️⃣ SALES vs PURCHASES
  /// ==========================
  static Future<Map<String, double>> salesVsPurchases({
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['t.business_id = ?', 't.is_deleted = 0', 'ti.is_deleted = 0'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('t.created_at >= ?');
      args.add(from.toIso8601String());
    }

    if (to != null) {
      // 🔥 INCLUDE END DATE FULL DAY
      final end = DateTime(to.year, to.month, to.day, 23, 59, 59);
      where.add('t.created_at <= ?');
      args.add(end.toIso8601String());
    }

    final res = await db.rawQuery('''
      SELECT
        t.type,
        ROUND(SUM(ti.quantity * ti.price), 4) AS amount
      FROM transactions t
      JOIN transaction_items ti ON ti.transaction_id = t.id
      ${where.isNotEmpty ? 'WHERE ${where.join(' AND ')}' : ''}
      GROUP BY t.type
    ''', args);

    double sales = 0;
    double purchases = 0;

    for (final row in res) {
      if (row['type'] == 'sale') {
        sales = (row['amount'] as num?)?.toDouble() ?? 0;
      } else if (row['type'] == 'purchase') {
        purchases = (row['amount'] as num?)?.toDouble() ?? 0;
      }
    }

    return {'sales': sales, 'purchases': purchases};
  }

  /// ==========================
  /// 2️⃣ CASH FLOW
  /// ==========================
  static Future<Map<String, double>> cashFlow({
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['t.business_id = ?', 't.is_deleted = 0', 'ce.is_deleted = 0'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('ce.created_at >= ?');
      args.add(from.toIso8601String());
    }

    if (to != null) {
      final end = DateTime(to.year, to.month, to.day, 23, 59, 59);
      where.add('ce.created_at <= ?');
      args.add(end.toIso8601String());
    }

    final res = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(CASE WHEN ce.type='in' THEN ce.amount END),0), 4) AS cash_in,
        ROUND(IFNULL(SUM(CASE WHEN ce.type='out' THEN ce.amount END),0), 4) AS cash_out
      FROM cash_entries ce
      JOIN transactions t ON t.id = ce.transaction_id
      ${where.isNotEmpty ? 'WHERE ${where.join(' AND ')}' : ''}
    ''', args);

    final cashIn = (res.first['cash_in'] as num).toDouble();
    final cashOut = (res.first['cash_out'] as num).toDouble();

    return {'in': cashIn, 'out': cashOut, 'balance': cashIn - cashOut};
  }

  /// ==========================
  /// 3️⃣ PARTY OUTSTANDING
  /// ==========================
  static Future<Map<String, double>> partyOutstanding({
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final whereTx = <String>['t.business_id = ?', 't.is_deleted = 0', 'ti.is_deleted = 0'];
    final whereCash = <String>['t.business_id = ?', 't.is_deleted = 0', 'ce.is_deleted = 0'];
    final args = <Object?>[businessId];

    if (from != null) {
      whereTx.add('t.created_at >= ?');
      whereCash.add('ce.created_at >= ?');
      args.add(from.toIso8601String());
    }

    if (to != null) {
      final end = DateTime(to.year, to.month, to.day, 23, 59, 59);
      whereTx.add('t.created_at <= ?');
      whereCash.add('ce.created_at <= ?');
      args.add(end.toIso8601String());
    }

    // 1) Total Sales & Purchases (item-based)
    final business = await db.rawQuery('''
      SELECT
        t.type,
        ROUND(SUM(ti.quantity * ti.price), 4) AS amount
      FROM transactions t
      JOIN transaction_items ti ON ti.transaction_id = t.id
      ${whereTx.isNotEmpty ? 'WHERE ${whereTx.join(' AND ')}' : ''}
      GROUP BY t.type
    ''', args);

    double totalSales = 0;
    double totalPurchases = 0;

    for (final r in business) {
      if (r['type'] == 'sale') {
        totalSales = (r['amount'] as num?)?.toDouble() ?? 0;
      } else if (r['type'] == 'purchase') {
        totalPurchases = (r['amount'] as num?)?.toDouble() ?? 0;
      }
    }

    // 2) Total Cash In / Out (same period)
    final cash = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(CASE WHEN ce.type='in' THEN ce.amount END),0), 4) AS cash_in,
        ROUND(IFNULL(SUM(CASE WHEN ce.type='out' THEN ce.amount END),0), 4) AS cash_out
      FROM cash_entries ce
      JOIN transactions t ON t.id = ce.transaction_id
      ${whereCash.isNotEmpty ? 'WHERE ${whereCash.join(' AND ')}' : ''}
    ''', args);

    final cashIn = (cash.first['cash_in'] as num).toDouble();
    final cashOut = (cash.first['cash_out'] as num).toDouble();

    return {
      'receivable': totalSales - cashIn,
      'payable': totalPurchases - cashOut,
    };
  }

  static Future<List<Map<String, dynamic>>> partyOutstandingTable({
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final whereTx = <String>['t.business_id = ?', 't.is_deleted = 0', 'ti.is_deleted = 0'];
    final whereCash = <String>['t.business_id = ?', 't.is_deleted = 0', 'ce.is_deleted = 0'];
    final argsTx = <Object?>[businessId];
    final argsCash = <Object?>[businessId];

    if (from != null) {
      whereTx.add('t.created_at >= ?');
      whereCash.add('t.created_at >= ?');
      argsTx.add(from.toIso8601String());
      argsCash.add(from.toIso8601String());
    }

    if (to != null) {
      final end = DateTime(to.year, to.month, to.day, 23, 59, 59);
      whereTx.add('t.created_at <= ?');
      whereCash.add('t.created_at <= ?');
      argsTx.add(end.toIso8601String());
      argsCash.add(end.toIso8601String());
    }

    return db.rawQuery(
      '''
    SELECT
      p.id,
      p.name,
      p.type,

      IFNULL(tx.total_business, 0) AS total_business,
      IFNULL(ca.total_cash, 0) AS total_cash

    FROM parties p

    -- BUSINESS TOTAL (ITEM BASED)
    LEFT JOIN (
      SELECT
        t.party_id,
        ROUND(SUM(ti.quantity * ti.price), 4) AS total_business
      FROM transactions t
      JOIN transaction_items ti ON ti.transaction_id = t.id
      ${whereTx.isNotEmpty ? 'WHERE ${whereTx.join(' AND ')}' : ''}
      GROUP BY t.party_id
    ) tx ON tx.party_id = p.id

    -- CASH TOTAL
    LEFT JOIN (
      SELECT
        t.party_id,
        ROUND(SUM(
          CASE
            WHEN ce.type = 'in' THEN ce.amount
            WHEN ce.type = 'out' THEN -ce.amount
            ELSE 0
          END
        ), 4) AS total_cash
      FROM cash_entries ce
      JOIN transactions t ON t.id = ce.transaction_id
      ${whereCash.isNotEmpty ? 'WHERE ${whereCash.join(' AND ')}' : ''}
      GROUP BY t.party_id
    ) ca ON ca.party_id = p.id

    WHERE
      IFNULL(tx.total_business, 0) != IFNULL(ca.total_cash, 0)

    ORDER BY p.name
  ''',
      [...argsTx, ...argsCash],
    );
  }

  static Future<List<TrialBalanceRow>> fetchTrialBalance({
    required int businessId,
    String? fromDate,
    String? toDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final whereDate = (fromDate != null && toDate != null)
        ? 'AND je.date BETWEEN ? AND ?'
        : '';

    final args = <Object?>[businessId];
    if (whereDate.isNotEmpty) {
      args.addAll([fromDate, toDate]);
    }

    final result = await db.rawQuery('''
      SELECT
        a.name AS account,
        ROUND(SUM(jl.debit), 4) AS debit,
        ROUND(SUM(jl.credit), 4) AS credit,
        ROUND(SUM(jl.debit) - SUM(jl.credit), 4) AS net_balance
      FROM journal_lines jl
      INNER JOIN journal_entries je 
        ON je.id = jl.journal_entry_id
      INNER JOIN accounts a 
        ON a.id = jl.account_id
      WHERE je.business_id = ?
      $whereDate
      GROUP BY a.id
      HAVING debit != credit
      ORDER BY a.name
    ''', args);

    return result.map((e) {
      final debit = (e['debit'] as num?)?.toDouble() ?? 0;
      final credit = (e['credit'] as num?)?.toDouble() ?? 0;
      final netBalance = (e['net_balance'] as num?)?.toDouble() ?? 0;

      return TrialBalanceRow(
        accountName: e['account'] as String,
        grossDebit: debit,
        grossCredit: credit,
        netDebit: netBalance > 0 ? netBalance : 0,
        netCredit: netBalance < 0 ? netBalance.abs() : 0,
      );
    }).toList();
  }
}
