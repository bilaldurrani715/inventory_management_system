// ignore_for_file: avoid_print

import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

void main() async {
  sqfliteFfiInit();
  var databaseFactory = databaseFactoryFfi;

  // Get the same path as DatabaseHelper
  // On windows, it's usually Documents/inventory.db
  // But let's check the user's home directory
  final home = Platform.environment['USERPROFILE'] ?? '';
  final dbPath = join(home, 'Documents', 'inventory.db');

  print('Checking database at: $dbPath');

  if (!File(dbPath).existsSync()) {
    print('Error: Database file not found!');
    return;
  }

  var db = await databaseFactory.openDatabase(dbPath);

  print('\n--- BUSINESSES ---');
  final businesses = await db.query('businesses');
  for (var b in businesses) {
    print(b);
  }

  print('\n--- PRODUCTS ---');
  final products = await db.query('products');
  for (var p in products) {
    print(p);
  }

  print('\n--- APP SETTINGS ---');
  final settings = await db.query('app_settings');
  for (var s in settings) {
    print(s);
  }

  await db.close();
}
