import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:intl/intl.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final startStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
  
  final parties = await db.rawQuery('''
    SELECT DISTINCT p.id as party_id, p.name as party_name, p.type as party_type
    FROM cash_entries ce
    JOIN transactions t ON ce.transaction_id = t.id
    JOIN parties p ON p.id = t.party_id
    WHERE ce.type = 'in' 
      AND p.type = 'customer'
      AND ce.is_deleted = 0
      AND t.is_deleted = 0
      AND date(ce.created_at) >= date(?)
      AND date(ce.created_at) <= date(?)
  ''', [startStr, startStr]);
  
  print('Parties returned from initial query: ${parties.length}');
  
  int matched = 0;
  for (var p in parties) {
    int partyId = p['party_id'] as int;
    String partyName = p['party_name'] as String;
    
    // Exact SQL from fetchPartyLedger
    final tx = await db.rawQuery('''
      SELECT t.id, t.bill_no, t.type, t.total, t.is_return, t.salesman,
      COALESCE(t.transaction_date, t.created_at) as created_at, 'transaction' as entry_type
      FROM transactions t
      WHERE t.party_id = ? AND t.type IN ('sale','purchase') AND t.is_deleted = 0
    ''', [partyId]);
    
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
    
    final combined = [...tx, ...cash];
    combined.sort((a, b) {
      final aDateStr = (a['created_at'] ?? a['payment_date'])?.toString();
      final bDateStr = (b['created_at'] ?? b['payment_date'])?.toString();
      final aDate = aDateStr != null ? DateTime.parse(aDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bDateStr != null ? DateTime.parse(bDateStr) : DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    
    bool foundInLoop = false;
    for (final entry in combined.reversed.toList()) {
      final entryType = entry['entry_type'];
      final ceType = entry['type'];
      final actualCreatedAt = entry['actual_created_at']?.toString() ?? entry['payment_date']?.toString() ?? '';
      final entryDateOnly = actualCreatedAt.length >= 10 ? actualCreatedAt.substring(0, 10) : actualCreatedAt;
      final isSelectedDate = entryDateOnly.compareTo(startStr) >= 0 && entryDateOnly.compareTo(startStr) <= 0;
      
      if (entryType == 'cash' && ceType == 'in' && isSelectedDate) {
        foundInLoop = true;
      }
    }
    
    if (foundInLoop) {
      matched++;
    } else {
      print('MISSING FROM LOOP: $partyName');
      for (var entry in cash) {
         if (entry['type'] == 'in') {
            print('  Cash entry: actual_created_at=${entry['actual_created_at']}, payment_date=${entry['payment_date']}');
         }
      }
    }
  }
  
  print('Total matched in Dart logic: $matched');
  await db.close();
}
