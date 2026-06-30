// ignore_for_file: avoid_print

import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

void main() async {
  sqfliteFfiInit();
  var databaseFactory = databaseFactoryFfi;

  final home = Platform.environment['USERPROFILE'] ?? '';
  final dbPath = join(home, 'Documents', 'inventory.db');

  if (!File(dbPath).existsSync()) {
    print('Error: Database file not found at $dbPath');
    return;
  }

  var db = await databaseFactory.openDatabase(dbPath);

  final businesses = await db.query('businesses');
  print('Total businesses: ${businesses.length}');
  for (var b in businesses) {
    print('Business: ID=${b['id']}, Name=${b['name']}');
  }

  final products = await db.query('products');
  print('\nTotal products: ${products.length}');

  Map<dynamic, int> businessCounts = {};
  for (var p in products) {
    var bid = p['business_id'];
    businessCounts[bid] = (businessCounts[bid] ?? 0) + 1;
  }

  print('\nProducts per business_id:');
  businessCounts.forEach((bid, count) {
    print('business_id=$bid: $count products');
  });

  await db.close();
}
