import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

void main() async {
  sqfliteFfiInit();
  // Using an in-memory DB or copying the file is better, but let's just insert and query.
  var db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  DatabaseHelper.setDatabaseForTesting(db);
  
  // Create tables manually for testing
  await db.execute('''
        CREATE TABLE transactions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          business_id INTEGER,
          party_id INTEGER,
          type TEXT,
          total REAL,
          bill_no TEXT,
          created_at TEXT,
          is_return INTEGER DEFAULT 0,
          is_deleted INTEGER DEFAULT 0
        )
      ''');
  await db.execute('''
        CREATE TABLE transaction_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          transaction_id INTEGER,
          product_id INTEGER,
          quantity REAL,
          base_quantity REAL,
          is_deleted INTEGER DEFAULT 0
        )
      ''');

  // Insert original
  await db.insert('transactions', {
    'id': 1,
    'bill_no': 'SL-1',
    'total': 100,
    'created_at': DateTime.now().toIso8601String(),
    'is_return': 0,
    'type': 'sale'
  });
  
  // Insert return
  await db.insert('transactions', {
    'id': 2,
    'bill_no': 'RET-SL-1',
    'total': 50,
    'created_at': DateTime.now().toIso8601String(),
    'is_return': 1,
    'type': 'sale'
  });
  
  await db.insert('transaction_items', {
    'transaction_id': 2,
    'product_id': 99,
    'quantity': 5,
    'base_quantity': 5,
  });

  // Test
  final map = await TransactionDao.getReturnedQuantities('SL-1');
  print('Returned map: $map');
  
  await db.close();
}
