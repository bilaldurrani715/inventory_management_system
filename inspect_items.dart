// ignore_for_file: avoid_print
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as p;

void main() async {
  sqfliteFfiInit();
  var db = await databaseFactoryFfi.openDatabase(
    p.join(
      Platform.environment['USERPROFILE']!,
      'OneDrive',
      'Documents',
      'inventory.db',
    ),
  );

  print('--- All Items for Transaction 383 ---');
  var res = await db.query('transaction_items', where: 'transaction_id = 383');
  for (var r in res) {
    print(
      'ID: ${r['id']}, Qty: ${r['quantity']}, Price: ${r['price']}, Total: ${(r['quantity'] as num) * (r['price'] as num)}, Deleted: ${r['is_deleted']}',
    );
  }

  print('\n--- All Items for Transaction 225 ---');
  var res2 = await db.query('transaction_items', where: 'transaction_id = 225');
  for (var r in res2) {
    print(
      'ID: ${r['id']}, Qty: ${r['quantity']}, Price: ${r['price']}, Total: ${(r['quantity'] as num) * (r['price'] as num)}, Deleted: ${r['is_deleted']}',
    );
  }

  await db.close();
}
