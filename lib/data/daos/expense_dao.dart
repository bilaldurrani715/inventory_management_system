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

  Future<List<DailyExpense>> fetchByDate(DateTime date, int businessId) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final rows = await db.query(
      'expenses',
      where: 'expense_date >= ? AND expense_date < ? AND is_deleted = 0 AND business_id = ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String(), businessId],
      orderBy: 'expense_date DESC',
    );

    return rows.map(DailyExpense.fromMap).toList();
  }

  Future<double> totalExpenseByDate(DateTime date, int businessId) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final result = await db.rawQuery(
      '''
      SELECT ROUND(SUM(amount), 4) as total
      FROM expenses
      WHERE expense_date >= ? AND expense_date < ? AND is_deleted = 0 AND business_id = ?
      ''',
      [start.toIso8601String(), end.toIso8601String(), businessId],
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
