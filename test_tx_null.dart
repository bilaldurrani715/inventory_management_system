import 'package:sqflite_common_ffi/sqflite_ffi.dart';
void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final res = await db.rawQuery('''
    SELECT ce.transaction_id, p.name 
    FROM cash_entries ce
    JOIN transactions t ON t.id = ce.transaction_id
    JOIN parties p ON p.id = t.party_id
    WHERE ce.type = 'in' AND ce.is_deleted = 0 AND substr(ce.created_at, 1, 10) = '2026-08-25'
  ''');
  for (var r in res) {
    print(r['name'].toString() + ' ' + r['transaction_id'].toString());
  }
  await db.close();
}
