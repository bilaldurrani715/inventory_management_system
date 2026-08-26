import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  
  var res = await db.rawQuery("SELECT date('2026-08-25T14:29:58.366430') as dt");
  print(res);

  var res2 = await db.rawQuery("SELECT date('2026-08-25 14:29:58') as dt");
  print(res2);
  
  await db.close();
}
