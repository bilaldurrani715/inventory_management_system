import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:sqflite_common/sqlite_api.dart';

class InvestorDao {
  static Future<List<Map<String, dynamic>>> getAll(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'investors',
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
      orderBy: 'name',
    );
  }

  static Future<int> insertInvestor({
    required int businessId,
    required String name,
    String? phone,
    double initialBalance = 0.0,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final investorId = await DatabaseHelper.instance.insertSync('investors', {
      'business_id': businessId,
      'name': name,
      'phone': phone,
      'balance': initialBalance,
    });

    if (initialBalance > 0) {
      await DatabaseHelper.instance.insertSync('investor_transactions', {
        'investor_id': investorId,
        'type': 'DEPOSIT',
        'amount': initialBalance,
        'transaction_date': DateTime.now().toIso8601String(),
        'note': 'Opening Balance',
      });
    }

    return investorId;
  }

  static Future<void> updateInvestor(int investorId, String name, String? phone) async {
    await DatabaseHelper.instance.updateSync(
      'investors',
      {'name': name, 'phone': phone},
      where: 'id = ?',
      whereArgs: [investorId],
    );
  }

  static Future<bool> deleteInvestor(int investorId) async {
    final db = await DatabaseHelper.instance.database;
    final txs = await db.rawQuery('SELECT COUNT(*) as count FROM investor_transactions WHERE investor_id = ? AND is_deleted = 0', [investorId]);
    if ((txs.first['count'] as int) > 0) return false;

    final batches = await db.rawQuery('SELECT COUNT(*) as count FROM stock_batches WHERE investor_id = ? AND is_deleted = 0', [investorId]);
    if ((batches.first['count'] as int) > 0) return false;

    await DatabaseHelper.instance.deleteSync('investors', where: 'id = ?', whereArgs: [investorId]);
    return true;
  }

  static Future<void> addTransaction({
    DatabaseExecutor? db,
    required int investorId,
    required String type, // DEPOSIT, WITHDRAWAL, PROFIT, LOSS
    required double amount,
    String? note,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    Future<void> executeTx(DatabaseExecutor txn) async {
      await DatabaseHelper.instance.insertSync('investor_transactions', {
        'investor_id': investorId,
        'type': type,
        'amount': amount,
        'transaction_date': DateTime.now().toIso8601String(),
        'note': note,
      }, executor: txn);

      // Update balance
      double balanceChange = 0.0;
      if (type == 'DEPOSIT' || type == 'PROFIT') {
        balanceChange = amount;
      } else if (type == 'WITHDRAWAL' || type == 'LOSS') {
        balanceChange = -amount;
      }

      await txn.rawUpdate('''
        UPDATE investors 
        SET balance = ROUND(balance + ?, 4),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
      ''', [balanceChange, DateTime.now().toIso8601String(), investorId]);
    }

    if (db == null) {
      await (executor as Database).transaction((txn) async {
        await executeTx(txn);
      });
    } else {
      await executeTx(executor);
    }
  }

  static Future<List<Map<String, dynamic>>> getLedger(int investorId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'investor_transactions',
      where: 'investor_id = ? AND is_deleted = 0',
      whereArgs: [investorId],
      orderBy: 'transaction_date ASC',
    );
  }
}
