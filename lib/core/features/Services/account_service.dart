import '../../../database/database_helper.dart';


class AccountService {
  static Future<int> _getOrCreateAccount({
    required int businessId,
    required String name,
    required String type,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final existing = await db.query(
      'accounts',
      where: 'business_id = ? AND name = ?',
      whereArgs: [businessId, name],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return existing.first['id'] as int;
    }

    return await db.insert('accounts', {
      'business_id': businessId,
      'name': name,
      'type': type,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<Map<String, int>> ensureDefaultAccounts(int businessId) async {
    return {
      'Cash': await _getOrCreateAccount(
        businessId: businessId,
        name: 'Cash',
        type: 'asset',
      ),
      'Sales': await _getOrCreateAccount(
        businessId: businessId,
        name: 'Sales',
        type: 'income',
      ),
      'Purchases': await _getOrCreateAccount(
        businessId: businessId,
        name: 'Purchases',
        type: 'expense',
      ),
    };
  }

  static Future<int> getOrCreatePartyAccount({
    required int businessId,
    required int partyId,
    required String partyName,
    required String type, // asset / liability
  }) async {
    final db = await DatabaseHelper.instance.database;

    final existing = await db.query(
      'accounts',
      where: 'business_id = ? AND ref_type = ? AND ref_id = ?',
      whereArgs: [businessId, 'party', partyId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return existing.first['id'] as int;
    }

    return await db.insert('accounts', {
      'business_id': businessId,
      'name': partyName,
      'type': type,
      'ref_type': 'party',
      'ref_id': partyId,
      'created_at': DateTime.now().toIso8601String(),
    });
  }



}
