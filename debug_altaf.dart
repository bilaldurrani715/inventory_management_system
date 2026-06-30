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
  print('--- Debugging: $name ---');

  final pRes = await db.query(
    'parties',
    where: 'name = ? AND is_deleted = 0',
    whereArgs: [name],
  );
  if (pRes.isEmpty) {
    print('Party not found.');
    return;
  }
  final partyId = pRes.first['id'] as int;
  print('Party ID: $partyId, Stored Balance: ${pRes.first['balance']}');

  // 1. Transactions
  final txs = await db.query(
    'transactions',
    where: 'party_id = ? AND is_deleted = 0',
    whereArgs: [partyId],
  );
  print('\nTransactions:');
  double totalBillSum = 0;
  for (final t in txs) {
    print(
      'ID: ${t['id']}, Type: ${t['type']}, Bill: ${t['bill_no']}, Total: ${t['total']}',
    );
    totalBillSum += (t['total'] as num).toDouble();
  }
  print('Total Bill Sum (from t.total): $totalBillSum');

  // 2. Items Sum
  final items = await db.rawQuery(
    '''
    SELECT ti.transaction_id, SUM(ti.quantity * ti.price) as item_total
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    WHERE t.party_id = ? AND t.is_deleted = 0 AND ti.is_deleted = 0
    GROUP BY ti.transaction_id
  ''',
    [partyId],
  );

  print('\nItems Sum per Transaction:');
  double totalItemsSum = 0;
  for (final i in items) {
    print('Tx ID: ${i['transaction_id']}, Items Total: ${i['item_total']}');
    totalItemsSum += (i['item_total'] as num).toDouble();
  }
  print('Overall Items Sum: $totalItemsSum');

  // 3. Cash Sum
  final cash = await db.rawQuery(
    '''
    SELECT c.transaction_id, SUM(c.amount) as cash_total, c.type
    FROM cash_entries c
    JOIN transactions t ON t.id = c.transaction_id
    WHERE t.party_id = ? AND c.is_deleted = 0 AND t.is_deleted = 0
    GROUP BY c.transaction_id, c.type
  ''',
    [partyId],
  );

  print('\nCash Entries per Transaction:');
  double totalCashIn = 0;
  double totalCashOut = 0;
  for (final c in cash) {
    print(
      'Tx ID: ${c['transaction_id']}, Type: ${c['type']}, Amount: ${c['cash_total']}',
    );
    if (c['type'] == 'in') totalCashIn += (c['cash_total'] as num).toDouble();
    if (c['type'] == 'out') totalCashOut += (c['cash_total'] as num).toDouble();
  }
  print('Total Cash In: $totalCashIn, Total Cash Out: $totalCashOut');

  await db.close();
}
