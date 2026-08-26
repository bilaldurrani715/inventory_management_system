import 'package:inventory_management_system/data/database/database_helper.dart';

class BankAccountDao {
  static Future<List<Map<String, dynamic>>> getAllAccounts(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'bank_accounts',
      where: 'is_deleted = 0 AND business_id = ?',
      whereArgs: [businessId],
      orderBy: 'account_title ASC',
    );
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
      return result.first;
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
    return await DatabaseHelper.instance.insertSync('bank_accounts', {
      'business_id': businessId,
      'bank_name': bankName,
      'account_title': accountTitle,
      'account_number': accountNumber,
      'balance': initialBalance,
      'created_at': DateTime.now().toIso8601String(),
    });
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
