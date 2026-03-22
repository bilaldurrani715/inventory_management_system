import 'package:inventory_management_system/data/models/daily_expense.dart';
import 'package:sqflite_common/sqlite_api.dart';

class ExpenseDao {
  final Database db;
  ExpenseDao(this.db);

  Future<void> addExpenseWithCashCut(DailyExpense expense) async {
    await db.transaction((txn) async {
      final expenseId = await txn.insert('expenses', expense.toMap());

      await txn.insert('cash_ledger', {
        'type': 'OUT',
        'source': 'EXPENSE',
        'ref_id': expenseId,
        'amount': expense.amount,
        'date': expense.expenseDate.toIso8601String(),
        'note': expense.title,
        'created_at': DateTime.now().toIso8601String(), // 🔥 FIX
      });
    });
  }

  Future<List<DailyExpense>> fetchByDate(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final rows = await db.query(
      'expenses',
      where: 'expense_date >= ? AND expense_date < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'expense_date DESC',
    );

    return rows.map(DailyExpense.fromMap).toList();
  }

  Future<double> totalExpenseByDate(DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final result = await db.rawQuery(
      '''
      SELECT SUM(amount) as total
      FROM expenses
      WHERE expense_date >= ? AND expense_date < ?
      ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }
}
