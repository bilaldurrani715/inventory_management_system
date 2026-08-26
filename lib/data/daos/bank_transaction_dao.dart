import 'package:inventory_management_system/data/database/database_helper.dart';

class BankTransactionDao {
  static Future<List<Map<String, dynamic>>> getTransactionsByAccount(int accountId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'bank_transactions',
      where: 'account_id = ? AND is_deleted = 0',
      whereArgs: [accountId],
      orderBy: 'transaction_date DESC, id DESC',
    );
  }

  static Future<int> addTransaction({
    required int businessId,
    required int accountId,
    required String type, // DEPOSIT or WITHDRAWAL
    required double amount,
    required String date,
    String? description,
  }) async {
    final db = await DatabaseHelper.instance.database;
    int transactionId = 0;

    await db.transaction((txn) async {
      // 1. Insert transaction
      transactionId = await DatabaseHelper.instance.insertSync(
        'bank_transactions',
        {
          'business_id': businessId,
          'account_id': accountId,
          'type': type,
          'amount': amount,
          'transaction_date': date,
          'description': description,
          'created_at': DateTime.now().toIso8601String(),
        },
        executor: txn,
      );

      // 2. Update Account Balance
      final accountRes = await txn.query('bank_accounts', where: 'id = ?', whereArgs: [accountId]);
      if (accountRes.isNotEmpty) {
        double currentBalance = (accountRes.first['balance'] as num).toDouble();
        
        if (type == 'DEPOSIT') {
          currentBalance += amount;
        } else if (type == 'WITHDRAWAL') {
          currentBalance -= amount;
        }

        await DatabaseHelper.instance.updateSync(
          'bank_accounts',
          {'balance': currentBalance},
          where: 'id = ?',
          whereArgs: [accountId],
          executor: txn,
        );
      }
    });

    return transactionId;
  }

  static Future<Map<String, double>> getReportSummaries({
    required int businessId,
    required String period, // 'DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY'
  }) async {
    final db = await DatabaseHelper.instance.database;
    String dateFilter = '';

    final now = DateTime.now();
    if (period == 'DAILY') {
      final start = DateTime(now.year, now.month, now.day).toIso8601String();
      final end = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
      dateFilter = "transaction_date BETWEEN '$start' AND '$end'";
    } else if (period == 'WEEKLY') {
      final start = now.subtract(Duration(days: now.weekday - 1));
      final startDate = DateTime(start.year, start.month, start.day).toIso8601String();
      final endDate = DateTime(now.year, now.month, now.day, 23, 59, 59).toIso8601String();
      dateFilter = "transaction_date BETWEEN '$startDate' AND '$endDate'";
    } else if (period == 'MONTHLY') {
      final start = DateTime(now.year, now.month, 1).toIso8601String();
      final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59).toIso8601String();
      dateFilter = "transaction_date BETWEEN '$start' AND '$end'";
    } else if (period == 'YEARLY') {
      final start = DateTime(now.year, 1, 1).toIso8601String();
      final end = DateTime(now.year, 12, 31, 23, 59, 59).toIso8601String();
      dateFilter = "transaction_date BETWEEN '$start' AND '$end'";
    }

    final res = await db.rawQuery('''
      SELECT type, SUM(amount) as total
      FROM bank_transactions
      WHERE business_id = ? AND is_deleted = 0 AND $dateFilter
      GROUP BY type
    ''', [businessId]);

    double totalDeposits = 0.0;
    double totalWithdrawals = 0.0;

    for (var row in res) {
      if (row['type'] == 'DEPOSIT') {
        totalDeposits = (row['total'] as num).toDouble();
      } else if (row['type'] == 'WITHDRAWAL') {
        totalWithdrawals = (row['total'] as num).toDouble();
      }
    }

    return {
      'deposits': totalDeposits,
      'withdrawals': totalWithdrawals,
    };
  }
}

