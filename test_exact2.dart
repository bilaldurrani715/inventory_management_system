import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final startDate = DateTime.parse('2026-08-25');
  final endDate = DateTime.parse('2026-08-25');
  final startStr = startDate.toIso8601String().split('T')[0];
  final endStr = endDate.toIso8601String().split('T')[0];
  
  final parties = await db.rawQuery('''
    SELECT DISTINCT p.id as party_id, p.name as party_name, p.type as party_type
    FROM cash_entries ce
    JOIN transactions t ON ce.transaction_id = t.id
    JOIN parties p ON t.party_id = p.id
    WHERE ce.type = 'in' 
      AND p.type = 'customer'
      AND ce.is_deleted = 0
      AND t.is_deleted = 0
      AND substr(ce.created_at, 1, 10) >= ?
      AND substr(ce.created_at, 1, 10) <= ?
  ''', [startStr, endStr]);

  for (var p in parties) {
    if (p['party_name'] == 'SADIQ GS') {
      int partyId = p['party_id'] as int;

      final cash = await db.rawQuery('''
        SELECT ce.transaction_id as id, t.bill_no, ce.type, ce.amount as total,
        COALESCE(pd.payment_date, ce.created_at) as payment_date,
        ce.created_at as actual_created_at, pd.payment_type, pd.bank_name, pd.account, pd.transaction_ref,
        'cash' as entry_type
        FROM cash_entries ce
        LEFT JOIN transactions t ON t.id = ce.transaction_id
        LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
        WHERE t.party_id = ? AND ce.is_deleted = 0 AND t.is_deleted = 0
      ''', [partyId]);
      
      bool foundInLoop = false;
      for (final entry in cash) {
        final entryType = entry['entry_type'];
        final ceType = entry['type'];
        final actualCreatedAt = entry['actual_created_at']?.toString() ?? entry['payment_date']?.toString() ?? '';
        final entryDateOnly = actualCreatedAt.length >= 10 ? actualCreatedAt.substring(0, 10) : actualCreatedAt;
        final isSelectedDate = entryDateOnly.compareTo(startStr) >= 0 && entryDateOnly.compareTo(endStr) <= 0;
        
        print('In exact loop: actualCreatedAt=' + actualCreatedAt.toString() + ', isSelectedDate=' + isSelectedDate.toString());
        if (entryType == 'cash' && ceType == 'in' && isSelectedDate) {
           foundInLoop = true;
        }
      }
      print('foundInLoop=' + foundInLoop.toString());
    }
  }

  await db.close();
}
