import sys

path = r'd:\RND projects\StudioProjects\inventory_management_system\lib\data\daos\expense_dao.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

old_fetch = '''  Future<List<DailyExpense>> fetchByDate(DateTime date, int businessId) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final rows = await db.query(
      'expenses',
      where: 'expense_date >= ? AND expense_date < ? AND is_deleted = 0 AND business_id = ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String(), businessId],
      orderBy: 'expense_date DESC',
    );

    return rows.map(DailyExpense.fromMap).toList();
  }'''

new_fetch = '''  Future<List<DailyExpense>> fetchByDateRange(DateTime? start, DateTime? end, int businessId) async {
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
  }'''

content = content.replace(old_fetch, new_fetch)

old_total = '''  Future<double> totalExpenseByDate(DateTime date, int businessId) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));

    final result = await db.rawQuery(
      \'\'\'
      SELECT ROUND(SUM(amount), 4) as total
      FROM expenses
      WHERE expense_date >= ? AND expense_date < ? AND is_deleted = 0 AND business_id = ?
      \'\'\',
      [start.toIso8601String(), end.toIso8601String(), businessId],
    );

    return (result.first['total'] as num?)?.toDouble() ?? 0;
  }'''

new_total = '''  Future<double> totalExpenseByDateRange(DateTime? start, DateTime? end, int businessId) async {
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
  }'''

content = content.replace(old_total, new_total)

with open(path, 'w', encoding='utf-8') as f:
    f.write(content)
print('DAO updated')
