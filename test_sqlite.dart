import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  
  var res = await db.rawQuery("SELECT sqlite_version()");
  print('SQLite Version: \${res}');
  
  await db.close();
}
