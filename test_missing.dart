import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final missing = ['SADIQ GS', 'NOOR KHAN CANTEEN', 'IKRAM ALMADINA GS', 'GULDAD GS', 'AMIR BAKERY & SABIR'];
  
  for (var name in missing) {
    print('--- \$name ---');
    final res = await db.rawQuery('''
      SELECT ce.amount, ce.created_at, pd.payment_date, t.is_deleted, ce.is_deleted
      FROM cash_entries ce
      LEFT JOIN transactions t ON t.id = ce.transaction_id
      LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
      LEFT JOIN parties p ON p.id = t.party_id
      WHERE p.name = ? AND ce.type = 'in'
    ''', [name]);
    for (var r in res) {
      print(r);
    }
  }
  
  await db.close();
}
