import 'package:inventory_management_system/data/database/database_helper.dart';

class BankAccountDao {
  static Future<List<Map<String, dynamic>>> getAllAccounts(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    final accounts = await db.query(
      'bank_accounts',
      where: 'is_deleted = 0 AND business_id = ?',
      whereArgs: [businessId],
      orderBy: 'account_title ASC',
    );

    final List<Map<String, dynamic>> reconciled = [];
    for (final acc in accounts) {
      final int accId = (acc['id'] as num).toInt();
      final txRes = await db.rawQuery('''
        SELECT
          ROUND(IFNULL(SUM(CASE WHEN type = 'DEPOSIT' THEN amount ELSE 0 END), 0), 4) as total_deposit,
          ROUND(IFNULL(SUM(CASE WHEN type = 'WITHDRAWAL' THEN amount ELSE 0 END), 0), 4) as total_withdrawal
        FROM bank_transactions
        WHERE account_id = ? AND is_deleted = 0
      ''', [accId]);

      final double deposits = (txRes.first['total_deposit'] as num?)?.toDouble() ?? 0.0;
      final double withdrawals = (txRes.first['total_withdrawal'] as num?)?.toDouble() ?? 0.0;
      final double correctBalance = deposits - withdrawals;

      final double storedBal = (acc['balance'] as num?)?.toDouble() ?? 0.0;
      if ((storedBal - correctBalance).abs() > 0.001) {
        await db.update(
          'bank_accounts',
          {'balance': correctBalance},
          where: 'id = ?',
          whereArgs: [accId],
        );
      }

      final copy = Map<String, dynamic>.from(acc);
      copy['balance'] = correctBalance;
      reconciled.add(copy);
    }
    return reconciled;
  }

  static Future<Map<String, dynamic>?> getAccountById(int accountId) async {
    final db = await DatabaseHelper.instance.database;
    final result = await db.query(
      'bank_accounts',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [accountId],
      limit: 1,
    );
    if (result.isNotEmpty) {
      final acc = Map<String, dynamic>.from(result.first);
      final txRes = await db.rawQuery('''
        SELECT
          ROUND(IFNULL(SUM(CASE WHEN type = 'DEPOSIT' THEN amount ELSE 0 END), 0), 4) as total_deposit,
          ROUND(IFNULL(SUM(CASE WHEN type = 'WITHDRAWAL' THEN amount ELSE 0 END), 0), 4) as total_withdrawal
        FROM bank_transactions
        WHERE account_id = ? AND is_deleted = 0
      ''', [accountId]);

      final double deposits = (txRes.first['total_deposit'] as num?)?.toDouble() ?? 0.0;
      final double withdrawals = (txRes.first['total_withdrawal'] as num?)?.toDouble() ?? 0.0;
      acc['balance'] = deposits - withdrawals;
      return acc;
    }
    return null;
  }

  static Future<int> createAccount({
    required int businessId,
    required String bankName,
    required String accountTitle,
    required String accountNumber,
    double initialBalance = 0.0,
  }) async {
    final accId = await DatabaseHelper.instance.insertSync('bank_accounts', {
      'business_id': businessId,
      'bank_name': bankName,
      'account_title': accountTitle,
      'account_number': accountNumber,
      'balance': initialBalance,
      'created_at': DateTime.now().toIso8601String(),
    });

    if (initialBalance > 0) {
      await DatabaseHelper.instance.insertSync('bank_transactions', {
        'business_id': businessId,
        'account_id': accId,
        'type': 'DEPOSIT',
        'amount': initialBalance,
        'transaction_date': DateTime.now().toIso8601String(),
        'description': 'Opening / Initial Balance',
        'created_at': DateTime.now().toIso8601String(),
      });
    }

    return accId;
  }

  static Future<int> updateAccount(
    int accountId, {
    required String bankName,
    required String accountTitle,
    required String accountNumber,
  }) async {
    return await DatabaseHelper.instance.updateSync(
      'bank_accounts',
      {
        'bank_name': bankName,
        'account_title': accountTitle,
        'account_number': accountNumber,
      },
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }

  static Future<int> deleteAccount(int accountId) async {
    return await DatabaseHelper.instance.deleteSync(
      'bank_accounts',
      where: 'id = ?',
      whereArgs: [accountId],
    );
  }
}
