import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class ExpenseDao {
  final Database db;
  ExpenseDao(this.db);

  Future<void> addExpenseWithCashCut(DailyExpense expense) async {
    await db.transaction((txn) async {
      final expenseId = await DatabaseHelper.instance.insertSync(
        'expenses',
        expense.toMap(),
        executor: txn,
      );

      await DatabaseHelper.instance.insertSync('cash_ledger', {
        'business_id': expense.businessId,
        'type': 'OUT',
        'source': 'EXPENSE',
        'ref_id': expenseId,
        'amount': expense.amount,
        'date': expense.expenseDate.toIso8601String(),
        'note': expense.title,
        'created_at': DateTime.now().toIso8601String(),
      }, executor: txn);
    });
  }

  Future<void> updateExpenseWithCashCut(DailyExpense expense) async {
    await db.transaction((txn) async {
      await DatabaseHelper.instance.updateSync(
        'expenses',
        expense.toMap(),
        where: 'id = ?',
        whereArgs: [expense.id],
        executor: txn,
      );

      await DatabaseHelper.instance.updateSync(
        'cash_ledger',
        {
          'amount': expense.amount,
          'date': expense.expenseDate.toIso8601String(),
          'note': expense.title,
        },
        where: 'source = ? AND ref_id = ?',
        whereArgs: ['EXPENSE', expense.id],
        executor: txn,
      );
    });
  }

  Future<List<DailyExpense>> fetchByDateRange(DateTime? start, DateTime? end, int businessId) async {
    String whereClause = 'is_deleted = 0 AND business_id = ?';
    List<dynamic> args = [businessId];

    if (start != null && end != null) {
      final s = DateTime(start.year, start.month, start.day);
      final e = DateTime(end.year, end.month, end.day, 23, 59, 59);
      whereClause += ' AND expense_date >= ? AND expense_date <= ?';
      args.addAll([s.toIso8601String(), e.toIso8601String()]);
    }

    final rows = await db.query(
      'expenses',
      where: whereClause,
      whereArgs: args,
      orderBy: 'expense_date DESC',
    );

    return rows.map(DailyExpense.fromMap).toList();
  }

  Future<double> totalExpenseByDateRange(DateTime? start, DateTime? end, int businessId) async {
    String whereClause = 'is_deleted = 0 AND business_id = ?';
    List<dynamic> args = [businessId];

    if (start != null && end != null) {
      final s = DateTime(start.year, start.month, start.day);
      final e = DateTime(end.year, end.month, end.day, 23, 59, 59);
      whereClause += ' AND expense_date >= ? AND expense_date <= ?';
      args.addAll([s.toIso8601String(), e.toIso8601String()]);
    }

    final result = await db.rawQuery(
      'SELECT ROUND(SUM(amount), 4) as total FROM expenses WHERE ' + whereClause,
      args,
    );

    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }

  Future<void> deleteExpense(int id) async {
    await DatabaseHelper.instance.deleteSync(
      'expenses',
      where: 'id = ?',
      whereArgs: [id],
      executor: db,
    );

    // Also soft delete cash ledger entry
    await DatabaseHelper.instance.deleteSync(
      'cash_ledger',
      where: 'source = ? AND ref_id = ?',
      whereArgs: ['EXPENSE', id],
      executor: db,
    );
  }
}
