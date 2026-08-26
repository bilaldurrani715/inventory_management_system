import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase('C:\\Users\\durrani\\OneDrive\\Documents\\inventory.db');
  
  final res = await db.rawQuery('''
    SELECT t.id, t.bill_no, t.is_return, t.type
    FROM transactions t
    WHERE t.bill_no LIKE 'RET-%'
  ''');
  for (var r in res) {
    print(r);
  }
  
  await db.close();
}
