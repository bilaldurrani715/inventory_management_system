// ignore_for_file: avoid_print
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart' as p;

void main() async {
  sqfliteFfiInit();
  var databaseFactory = databaseFactoryFfi;

  final home =
      Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
  final dbPath = p.join(home!, 'OneDrive', 'Documents', 'inventory.db');

  final db = await databaseFactory.openDatabase(dbPath);

  final name = "Altaf Cement Dealer";
  print('--- Final Comparison: $name ---');

  final pRes = await db.query(
    'parties',
    where: 'name = ? AND is_deleted = 0',
    whereArgs: [name],
  );
  final partyId = pRes.first['id'] as int;

  final res = await db.rawQuery(
    '''
    SELECT 
      t.id, 
      t.bill_no, 
      t.total as bill_total,
      (SELECT IFNULL(SUM(ti.quantity * ti.price), 0) FROM transaction_items ti WHERE ti.transaction_id = t.id AND ti.is_deleted = 0) as items_sum,
      (SELECT IFNULL(SUM(c.amount), 0) FROM cash_entries c WHERE c.transaction_id = t.id AND c.is_deleted = 0) as paid_sum
    FROM transactions t
    WHERE t.party_id = ? AND t.is_deleted = 0
  ''',
    [partyId],
  );

  print(
    'ID | Bill No | Bill Total (Party List) | Item Sum (Ledger) | Paid Sum',
  );
  print('-------------------------------------------------------------------');
  for (final r in res) {
    print(
      '${r['id']} | ${r['bill_no']} | ${r['bill_total']} | ${r['items_sum']} | ${r['paid_sum']}',
    );
  }

  await db.close();
}
