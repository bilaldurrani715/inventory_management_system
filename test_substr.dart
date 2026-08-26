import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  // Test if substr works identically to what we wrote in Dart
  final res = await db.rawQuery('''
    SELECT p.name, ce.created_at, substr(ce.created_at, 1, 10) as extracted_date
    FROM cash_entries ce
    JOIN transactions t ON ce.transaction_id = t.id
    JOIN parties p ON p.id = t.party_id
    WHERE ce.type = 'in' 
      AND p.type = 'customer'
      AND ce.is_deleted = 0
      AND t.is_deleted = 0
      AND substr(ce.created_at, 1, 10) >= '2026-08-25'
      AND substr(ce.created_at, 1, 10) <= '2026-08-25'
  ''');
  print('Total matched: \${res.length}');
  for (var r in res) {
    print(r['name']);
  }
  
  await db.close();
}
