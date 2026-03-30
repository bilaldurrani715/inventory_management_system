import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

class AccountService {
  static Future<int> _getOrCreateAccount({
    DatabaseExecutor? db,
    required int businessId,
    required String name,
    required String type,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final existing = await executor.query(
      'accounts',
      where: 'business_id = ? AND name = ?',
      whereArgs: [businessId, name],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return existing.first['id'] as int;
    }

    return await DatabaseHelper.instance.insertSync('accounts', {
      'business_id': businessId,
      'name': name,
      'type': type,
      'created_at': DateTime.now().toIso8601String(),
    }, executor: executor);
  }

  static Future<Map<String, int>> ensureDefaultAccounts(
      int businessId, {
        DatabaseExecutor? db,
      }) async {
    return {
      'Cash': await _getOrCreateAccount(
        db: db,
        businessId: businessId,
        name: 'Cash',
        type: 'asset',
      ),
      'Sales': await _getOrCreateAccount(
        db: db,
        businessId: businessId,
        name: 'Sales',
        type: 'income',
      ),
      'Purchases': await _getOrCreateAccount(
        db: db,
        businessId: businessId,
        name: 'Purchases',
        type: 'expense',
      ),
    };
  }

  static Future<int> getOrCreatePartyAccount({
    DatabaseExecutor? db,
    required int businessId,
    required int partyId,
    required String partyName,
    required String type, // asset / liability
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final existing = await executor.query(
      'accounts',
      where: 'business_id = ? AND ref_type = ? AND ref_id = ?',
      whereArgs: [businessId, 'party', partyId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return existing.first['id'] as int;
    }

    return await DatabaseHelper.instance.insertSync('accounts', {
      'business_id': businessId,
      'name': partyName,
      'type': type,
      'ref_type': 'party',
      'ref_id': partyId,
      'created_at': DateTime.now().toIso8601String(),
    }, executor: executor);
  }
}
