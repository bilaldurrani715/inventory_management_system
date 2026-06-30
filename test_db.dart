// ignore_for_file: avoid_print
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() async {
  sqfliteFfiInit();
  final databaseFactory = databaseFactoryFfi;
  final path = r'C:\Users\durrani\OneDrive\Documents\inventory.db';

  if (!File(path).existsSync()) {
    print('DB not found at \$path');
    exit(1);
  }

  final db = await databaseFactory.openDatabase(path);
  final buffer = StringBuffer();

  buffer.writeln('--- GARDER PRODUCTS ---');
  final products = await db.query(
    'products',
    where: 'name LIKE ?',
    whereArgs: ['%Garder%'],
  );
  for (var p in products) {
    buffer.writeln(p.toString());
  }

  // Extract IDs of Garder products
  final garderIds = products.map((p) => p['id']).toList();

  if (garderIds.isNotEmpty) {
    buffer.writeln('\n--- GARDER TRANSACTION ITEMS ---');
    final placeholders = List.filled(garderIds.length, '?').join(',');
    final items = await db.query(
      'transaction_items',
      where: 'product_id IN ($placeholders)',
      whereArgs: garderIds,
    );
    for (var i in items) {
      buffer.writeln(i.toString());
    }

    buffer.writeln('\n--- GARDER STOCK BATCHES ---');
    final batches = await db.query(
      'stock_batches',
      where: 'product_id IN ($placeholders)',
      whereArgs: garderIds,
    );
    for (var b in batches) {
      buffer.writeln(b.toString());
    }
  }

  // Sample transactions of OTHER products to verify how generic calculations occurred
  buffer.writeln('\n--- OTHER RANDOM TRANSACTION ITEMS (LIMIT 10) ---');
  final otherItems = await db.rawQuery(
    'SELECT * FROM transaction_items LIMIT 10',
  );
  for (var i in otherItems) {
    buffer.writeln(i.toString());
  }

  File('dump.log').writeAsStringSync(buffer.toString());
  await db.close();
  exit(0);
}
