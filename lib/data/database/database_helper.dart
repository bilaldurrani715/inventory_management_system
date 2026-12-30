import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:path/path.dart';

import 'package:path_provider/path_provider.dart';



import 'package:sqflite/sqflite.dart' as sqflite;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:uuid/uuid.dart';

import 'package:inventory_management_system/services/cloud_sync_service.dart';



class DatabaseHelper {

  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _db;

  static Future<Database>? _dbOpenFuture;

  static const _uuid = Uuid();



  DatabaseHelper._internal();



  /// 🔢 VERSION BUMP (ADD-ONLY CHANGE)

  static const int _dbVersion = 35;



  Future<Database> get database async {

    if (_db != null) return _db!;

    _dbOpenFuture ??= _initDB().then((db) {
      _db = db;
      return db;
    }).catchError((Object e, StackTrace st) {
      _dbOpenFuture = null;
      Error.throwWithStackTrace(e, st);
    });

    return _dbOpenFuture!;

  }



  Future<Database> _initDB() async {

    if (Platform.isAndroid || Platform.isIOS) {

      final dbPath = await sqflite.getDatabasesPath();

      final path = join(dbPath, 'inventory.db');

      return sqflite.openDatabase(

        path,

        version: _dbVersion,

        onConfigure: _onConfigure,

        onCreate: _onCreate,

        onUpgrade: _onUpgrade,

        onOpen: _onOpen,

      );

    } else {

      sqfliteFfiInit();

      final dir = await getApplicationDocumentsDirectory();

      final path = join(dir.path, 'inventory.db');

      // Retry open in case of transient OneDrive/Windows lock during hot restart
      int retries = 0;
      while (true) {
        try {
          return await databaseFactoryFfi.openDatabase(
            path,
            options: OpenDatabaseOptions(
              version: _dbVersion,
              onConfigure: _onConfigure,
              onCreate: _onCreate,
              onUpgrade: _onUpgrade,
              onOpen: _onOpen,
            ),
          );
        } catch (e) {
          retries++;
          if (retries >= 5) rethrow;
          await Future.delayed(Duration(milliseconds: 400 * retries));
        }
      }

    }

  }

  Future<void> _applyPragmas(Database db) async {
    for (final pragma in const [
      'PRAGMA busy_timeout = 30000;',
      'PRAGMA journal_mode = WAL;',
      'PRAGMA synchronous = NORMAL;',
    ]) {
      try {
        await db.rawQuery(pragma);
      } catch (_) {
        try {
          await db.execute(pragma);
        } catch (_) {}
      }
    }
  }

  Future<void> _onConfigure(Database db) async {
    await _applyPragmas(db);
  }

  Future<void> _onOpen(Database db) async {
    await _applyPragmas(db);

    // 1. Ensure all supplementary tables exist before applying column migrations

    await db.execute('''

      CREATE TABLE IF NOT EXISTS investors (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        business_id INTEGER,

        name TEXT NOT NULL,

        phone TEXT,

        balance REAL NOT NULL DEFAULT 0.0,

        created_at TEXT,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS investor_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        investor_id INTEGER NOT NULL,

        type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL','PROFIT','LOSS')),

        amount REAL NOT NULL,

        transaction_date TEXT NOT NULL,

        note TEXT,

        created_at TEXT,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS product_materials (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        business_id INTEGER NOT NULL,

        parent_product_id INTEGER NOT NULL,

        material_product_id INTEGER NOT NULL,

        quantity_per_unit REAL NOT NULL DEFAULT 1.0,

        created_at TEXT,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS qarza_persons (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        business_id INTEGER,

        name TEXT NOT NULL,

        phone TEXT,

        address TEXT,

        type TEXT CHECK(type IN ('TAKEN', 'GIVEN', 'BOTH')) DEFAULT 'BOTH',

        notes TEXT,

        created_at TEXT,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS qarza_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        business_id INTEGER,

        person_id INTEGER NOT NULL,

        type TEXT CHECK(type IN ('TAKEN', 'TAKEN_RETURN', 'GIVEN', 'GIVEN_RETURN')),

        amount REAL NOT NULL,

        date TEXT NOT NULL,

        payment_method TEXT DEFAULT 'CASH',

        payment_type TEXT DEFAULT 'cash',

        bank_account_id INTEGER,

        bank_name TEXT,

        account_number TEXT,

        transaction_ref TEXT,

        note TEXT,

        created_at TEXT,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0

      )

    ''');



    
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sale_custom_fields (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT UNIQUE,
        business_id INTEGER,
        name TEXT NOT NULL,
        type TEXT DEFAULT 'text',
        is_required INTEGER DEFAULT 0,
        sort_order INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        is_synced INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaction_item_custom_values (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT UNIQUE,
        transaction_id INTEGER,
        transaction_item_id INTEGER,
        field_id INTEGER,
        field_name TEXT,
        value TEXT,
        created_at TEXT,
        updated_at TEXT,
        is_synced INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0
      )
    ''');

await db.execute('''

      CREATE TABLE IF NOT EXISTS stock_adjustments (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        uuid TEXT UNIQUE,

        business_id INTEGER,

        product_id INTEGER NOT NULL,

        action_type TEXT CHECK(action_type IN ('ZERO_OUT', 'RESTORE', 'ADJUST')) NOT NULL,

        previous_stock REAL NOT NULL,

        new_stock REAL NOT NULL,

        difference_qty REAL NOT NULL,

        reason TEXT,

        batches_snapshot TEXT,

        created_at TEXT NOT NULL,

        updated_at TEXT,

        is_synced INTEGER DEFAULT 0,

        is_deleted INTEGER DEFAULT 0,

        FOREIGN KEY (product_id) REFERENCES products(id)

      )

    ''');



    // 2. Safely add missing columns to existing tables

    await _addColumnIfMissing(db, 'users', 'is_blocked', 'INTEGER DEFAULT 0');

    await _addColumnIfMissing(db, 'users', 'secret_password', 'TEXT');

    await _addColumnIfMissing(db, 'users', 'assigned_business_uuid', 'TEXT');

    await _addColumnIfMissing(db, 'products', 'is_manufactured', 'INTEGER DEFAULT 0');

    await _addColumnIfMissing(db, 'cash_entries', 'voucher_id', 'TEXT');

    await _addColumnIfMissing(db, 'payment_details', 'voucher_id', 'TEXT');

    await _addColumnIfMissing(db, 'stock_batches', 'investor_id', 'INTEGER');

    await _addColumnIfMissing(db, 'transactions', 'vehicle_no', 'TEXT');

    await _addColumnIfMissing(db, 'stock_batches', 'vehicle_no', 'TEXT');

    await _addColumnIfMissing(db, 'bank_accounts', 'created_at', 'TEXT');

    await _addColumnIfMissing(db, 'bank_transactions', 'created_at', 'TEXT');

    await _addColumnIfMissing(db, 'accounts', 'created_at', 'TEXT');

    await _addColumnIfMissing(db, 'journal_entries', 'created_at', 'TEXT');

    await _addColumnIfMissing(db, 'journal_lines', 'created_at', 'TEXT');

    await _addColumnIfMissing(db, 'transaction_charges', 'borne_by', "TEXT DEFAULT 'company'");

    await _addColumnIfMissing(db, 'payment_details', 'note', 'TEXT');

    await _addColumnIfMissing(db, 'cash_entries', 'note', 'TEXT');

    await _addColumnIfMissing(db, 'bank_transactions', 'note', 'TEXT');

    await _addColumnIfMissing(db, 'qarza_transactions', 'payment_type', "TEXT DEFAULT 'cash'");

    await _addColumnIfMissing(db, 'qarza_transactions', 'bank_account_id', 'INTEGER');

    await _addColumnIfMissing(db, 'qarza_transactions', 'bank_name', 'TEXT');

    await _addColumnIfMissing(db, 'qarza_transactions', 'account_number', 'TEXT');

    await _addColumnIfMissing(db, 'qarza_transactions', 'transaction_ref', 'TEXT');

    await _addColumnIfMissing(db, 'direct_sales', 'payment_type', "TEXT DEFAULT 'cash'");

    await _addColumnIfMissing(db, 'direct_sales', 'bank_account_id', 'INTEGER');

    await _addColumnIfMissing(db, 'direct_sales', 'bank_name', 'TEXT');

    await _addColumnIfMissing(db, 'direct_sales', 'account_number', 'TEXT');

    await _addColumnIfMissing(db, 'direct_sales', 'transaction_ref', 'TEXT');

    await _addColumnIfMissing(db, 'direct_sales', 'note', 'TEXT');

    await _addColumnIfMissing(db, 'products', 'retail_price', 'REAL DEFAULT 0.0');

    await _addColumnIfMissing(db, 'products', 'barcode', 'TEXT');

    await _addColumnIfMissing(db, 'products', 'wholesale_min_qty', 'REAL DEFAULT 1.0');

    await _addColumnIfMissing(db, 'transactions', 'sale_channel', "TEXT DEFAULT 'WHOLESALE'");
    await _addColumnIfMissing(db, 'transactions', 'customer_details', 'TEXT');
    await _addColumnIfMissing(db, 'parties', 'created_at', 'TEXT');
    await _addColumnIfMissing(db, 'parties', 'father_name', 'TEXT');
    await _addColumnIfMissing(db, 'parties', 'cnic', 'TEXT');
    await _addColumnIfMissing(db, 'transaction_items', 'serial_no', 'TEXT');
    await _addColumnIfMissing(db, 'transaction_items', 'custom_attributes', 'TEXT');

    // Business Settings columns
    await _addColumnIfMissing(db, 'business_settings', 'invoice_prefix', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'phone', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'address', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'invoice_footer', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'salesmen_list', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'secret_password', 'TEXT');
    await _addColumnIfMissing(db, 'business_settings', 'currency', "TEXT DEFAULT 'PKR'");
    await _addColumnIfMissing(db, 'business_settings', 'invoice_template', "TEXT DEFAULT 'Standard'");
    await _addColumnIfMissing(db, 'business_settings', 'tax_enabled', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'business_settings', 'tax_percentage', 'REAL DEFAULT 0.0');
    await _addColumnIfMissing(db, 'business_settings', 'show_custom_details', 'INTEGER DEFAULT 1');
    await _addColumnIfMissing(db, 'business_settings', 'business_id', 'INTEGER');
    await _addColumnIfMissing(db, 'business_settings', 'business_type', "TEXT DEFAULT 'GENERAL'");
    await _addColumnIfMissing(db, 'business_settings', 'ask_customer_father_name', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'business_settings', 'ask_customer_cnic', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'business_settings', 'enable_imei_serial', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'business_settings', 'print_imei_on_invoice', 'INTEGER DEFAULT 1');

    // ⚡ PERFORMANCE INDEXES (Eliminates multi-second full-table scans on large databases)
    final perfIndexes = <String>[
      'CREATE INDEX IF NOT EXISTS idx_tx_party_type_del ON transactions(party_id, type, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_tx_bus_type_del ON transactions(business_id, type, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_tx_bus_type_del_bill ON transactions(business_id, type, is_deleted, bill_no)',
      'CREATE INDEX IF NOT EXISTS idx_tx_bus_type_del_id ON transactions(business_id, type, is_deleted, id DESC)',
      'CREATE INDEX IF NOT EXISTS idx_tx_uuid ON transactions(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_tc_tx ON transaction_charges(transaction_id)',
      'CREATE INDEX IF NOT EXISTS idx_ce_tx_del_type ON cash_entries(transaction_id, is_deleted, type)',
      'CREATE INDEX IF NOT EXISTS idx_ce_uuid ON cash_entries(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_ti_tx_del ON transaction_items(transaction_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_ti_prod_del ON transaction_items(product_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_ti_batch_del ON transaction_items(batch_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_ti_uuid ON transaction_items(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_parties_bus_type_del ON parties(business_id, type, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_parties_uuid ON parties(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_products_bus_del ON products(business_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_products_uuid ON products(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_sb_prod_del ON stock_batches(product_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_sb_source_tx ON stock_batches(source_transaction_id)',
      'CREATE INDEX IF NOT EXISTS idx_sb_uuid ON stock_batches(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_pd_tx_del ON payment_details(transaction_id, is_deleted)',
      'CREATE INDEX IF NOT EXISTS idx_pd_uuid ON payment_details(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_je_source ON journal_entries(source_id)',
      'CREATE INDEX IF NOT EXISTS idx_je_uuid ON journal_entries(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_jl_entry ON journal_lines(journal_entry_id)',
      'CREATE INDEX IF NOT EXISTS idx_jl_uuid ON journal_lines(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_exp_uuid ON expenses(uuid)',
      'CREATE INDEX IF NOT EXISTS idx_cl_uuid ON cash_ledger(uuid)',
    ];
    for (final idxSql in perfIndexes) {
      try {
        await db.execute(idxSql);
      } catch (_) {}
    }



    // 🔥 CRITICAL HOTFIX: Backfill missing business_id on existing tables

    try {

      await db.execute('''

        UPDATE transactions 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Transactions business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE parties 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Parties business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE products 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Products business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE stock_batches 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Stock batches business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE direct_sales 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Direct sales business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE transaction_charges 

        SET business_id = (SELECT business_id FROM transactions WHERE transactions.id = transaction_charges.transaction_id)

        WHERE business_id IS NULL AND transaction_id IS NOT NULL

      ''');

    } catch (e) {

      debugPrint('Transaction charges business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE payment_details 

        SET business_id = (SELECT business_id FROM transactions WHERE transactions.id = payment_details.transaction_id)

        WHERE business_id IS NULL AND transaction_id IS NOT NULL

      ''');

    } catch (e) {

      debugPrint('Payment details business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE cash_entries 

        SET business_id = (SELECT business_id FROM transactions WHERE transactions.id = cash_entries.transaction_id)

        WHERE business_id IS NULL AND transaction_id IS NOT NULL

      ''');

    } catch (e) {

      debugPrint('Cash entries business_id backfill skipped: $e');

    }



    try {

      await db.execute('''

        UPDATE expenses 

        SET business_id = (SELECT id FROM businesses WHERE is_deleted = 0 LIMIT 1)

        WHERE business_id IS NULL

      ''');

    } catch (e) {

      debugPrint('Expenses business_id backfill skipped: $e');

    }



    // 🔥 Deduplicate multiple Opening Balance transactions per party (keep only the earliest)

    final partiesWithDupes = await db.rawQuery('''

      SELECT party_id 

      FROM transactions 

      WHERE bill_no = 'Opening Balance' AND is_deleted = 0 

      GROUP BY party_id 

      HAVING COUNT(*) > 1

    ''');

    for (var row in partiesWithDupes) {

      final pid = row['party_id'] as int;

      final openingTxs = await db.query(

        'transactions',

        where: "party_id = ? AND bill_no = 'Opening Balance' AND is_deleted = 0",

        whereArgs: [pid],

        orderBy: 'id ASC',

      );

      // Keep the first (earliest) opening balance, soft-delete the duplicates

      for (int i = 1; i < openingTxs.length; i++) {

        await db.update(

          'transactions',

          {'is_deleted': 1, 'is_synced': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},

          where: 'id = ?',

          whereArgs: [openingTxs[i]['id']],

        );

      }

    }



    // 🔥 Clean and renumber duplicate non-Opening-Balance bill numbers

    final duplicateBills = await db.rawQuery('''

      SELECT bill_no, type, business_id

      FROM transactions

      WHERE is_deleted = 0 

        AND bill_no IS NOT NULL 

        AND bill_no != '' 

        AND bill_no != 'Opening Balance' 

        AND bill_no != 'Quotation' 

        AND bill_no NOT LIKE 'RET-%'

      GROUP BY bill_no, type, business_id

      HAVING COUNT(*) > 1

    ''');

    for (var dup in duplicateBills) {

      final bNo = dup['bill_no'] as String;

      final bType = dup['type'] as String;



      final txRows = await db.query(

        'transactions',

        where: "bill_no = ? AND type = ? AND is_deleted = 0",

        whereArgs: [bNo, bType],

        orderBy: 'created_at ASC, id ASC',

      );

      for (int i = 1; i < txRows.length; i++) {

        final row = txRows[i];

        final allBills = await db.rawQuery('''

          SELECT bill_no FROM transactions 

          WHERE type = ? AND is_deleted = 0 AND bill_no IS NOT NULL AND bill_no != '' 

            AND bill_no != 'Opening Balance' AND bill_no != 'Quotation' AND bill_no NOT LIKE 'RET-%'

        ''', [bType]);

        int maxNo = 0;

        for (final b in allBills) {

          final s = b['bill_no']?.toString().trim() ?? '';

          final m = RegExp(r'(\d+)').allMatches(s);

          if (m.isNotEmpty) {

            final n = int.tryParse(m.last.group(0) ?? '');

            if (n != null && n > maxNo) maxNo = n;

          }

        }

        final nextUnique = (maxNo + 1).toString();

        await db.update(

          'transactions',

          {

            'bill_no': nextUnique,

            'is_synced': 0,

            'updated_at': DateTime.now().toUtc().toIso8601String(),

          },

          where: 'id = ?',

          whereArgs: [row['id']],

        );

      }

    }



    // 🔥 CRITICAL HOTFIX: Automatically recalculate all party balances from ledger (batched to prevent startup freeze & WAL lock contention)
    final parties = await db.query(
      'parties',
      columns: ['id', 'type', 'balance'],
      where: 'is_deleted = 0',
    );
    if (parties.isNotEmpty) {
      final txTotals = await db.rawQuery('''
        SELECT party_id, type,
          ROUND(IFNULL(SUM(CASE WHEN is_return = 1 THEN -total ELSE total END), 0), 4) AS total
        FROM transactions
        WHERE is_deleted = 0 AND type IN ('sale', 'purchase') AND party_id IS NOT NULL
        GROUP BY party_id, type
      ''');

      final cashTotals = await db.rawQuery('''
        SELECT t.party_id, c.type,
          ROUND(IFNULL(SUM(c.amount), 0), 4) AS total
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.is_deleted = 0 AND c.is_deleted = 0 AND t.party_id IS NOT NULL
        GROUP BY t.party_id, c.type
      ''');

      final Map<int, double> salesByParty = {};
      final Map<int, double> purchasesByParty = {};
      for (final row in txTotals) {
        final pid = (row['party_id'] as num?)?.toInt();
        if (pid == null) continue;
        final val = (row['total'] as num?)?.toDouble() ?? 0.0;
        if (row['type'] == 'sale') {
          salesByParty[pid] = val;
        } else if (row['type'] == 'purchase') {
          purchasesByParty[pid] = val;
        }
      }

      final Map<int, double> cashInByParty = {};
      final Map<int, double> cashOutByParty = {};
      for (final row in cashTotals) {
        final pid = (row['party_id'] as num?)?.toInt();
        if (pid == null) continue;
        final val = (row['total'] as num?)?.toDouble() ?? 0.0;
        if (row['type'] == 'in') {
          cashInByParty[pid] = val;
        } else if (row['type'] == 'out') {
          cashOutByParty[pid] = val;
        }
      }

      final partyIdsWithAnyTxRows = await db.rawQuery(
        'SELECT DISTINCT party_id FROM transactions WHERE party_id IS NOT NULL',
      );
      final Set<int> partyIdsWithTx = {
        for (final r in partyIdsWithAnyTxRows)
          if (r['party_id'] != null) (r['party_id'] as num).toInt(),
      };

      final batch = db.batch();
      int pendingUpdates = 0;
      for (final party in parties) {
        final id = party['id'] as int;
        if (!partyIdsWithTx.contains(id)) continue;
        final type = party['type'] as String?;
        final sales = salesByParty[id] ?? 0.0;
        final purchases = purchasesByParty[id] ?? 0.0;
        final cashIn = cashInByParty[id] ?? 0.0;
        final cashOut = cashOutByParty[id] ?? 0.0;

        final double balance = (type == 'customer')
            ? (sales - purchases - cashIn + cashOut)
            : (purchases - sales - cashOut + cashIn);

        final oldBal = (party['balance'] as num?)?.toDouble() ?? 0.0;
        if ((balance - oldBal).abs() > 0.0001) {
          batch.update('parties', {'balance': balance}, where: 'id = ?', whereArgs: [id]);
          pendingUpdates++;
        }
      }
      if (pendingUpdates > 0) {
        await batch.commit(noResult: true);
      }
    }



    // 🔥 Clean orphaned stock batches (batches created by deleted transactions, e.g. deleted returns or purchases)

    await db.execute('''

      UPDATE stock_batches 

      SET is_deleted = 1, is_synced = 0, updated_at = '${DateTime.now().toUtc().toIso8601String()}'

      WHERE source_transaction_id > 0 

        AND is_deleted = 0

        AND source_transaction_id NOT IN (SELECT id FROM transactions WHERE is_deleted = 0)

    ''');



    // 🔥 Sync cached product stock column with active stock batches (only touch rows with actual mismatch)

    await db.execute('''

      UPDATE products 

      SET stock = (SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) FROM stock_batches sb WHERE sb.product_id = products.id AND sb.is_deleted = 0)

      WHERE is_deleted = 0
        AND ABS(IFNULL(stock, 0) - IFNULL((SELECT ROUND(IFNULL(SUM(sb.remaining_qty), 0), 4) FROM stock_batches sb WHERE sb.product_id = products.id AND sb.is_deleted = 0), 0)) > 0.0001

    ''');

  }



  /* =========================================================

   * SYNC HELPERS

   * ========================================================= */



  Future<void> forceSyncAll() async {

    final db = await database;

    final tables = [

      'businesses', 'business_settings', 'business_features', 'users', 'parties',

      'products', 'product_custom_fields', 'product_custom_values', 'accounts',

      'transactions', 'stock_batches', 'transaction_items', 'stock_transactions',

      'payment_details', 'cash_entries', 'journal_entries', 'journal_lines',

      'expenses', 'direct_sales', 'transaction_charges', 'product_units', 'cash_ledger',

      'bank_accounts', 'bank_transactions', 'investors', 'investor_transactions'

    ];

    for (var table in tables) {

      await db.update(table, {'is_synced': 0});

    }

  }



  static double _roundValue(double value) =>

      double.parse(value.toStringAsFixed(4));





  Future<int> insertSync(

    String table,

    Map<String, dynamic> values, {

    DatabaseExecutor? executor,

    bool triggerSync = true,

  }) async {

    final db = executor ?? await database;

    final map = Map<String, dynamic>.from(values);



    // 🔢 ENFORCE 4-DECIMAL PRECISION

    map.forEach((key, value) {

      if (value is double) {

        map[key] = _roundValue(value);

      }

    });



    map['uuid'] ??= _uuid.v4();

    map['is_synced'] = 0;

    map['is_deleted'] ??= 0;

    map['updated_at'] = CloudSyncService().nowUtcIso();

    final result = await db.insert(

      table,

      map,

      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,

    );

    if (triggerSync) {

      CloudSyncService().triggerAutoSync(
        (executor != null && executor is! Database)
            ? const Duration(milliseconds: 3000)
            : const Duration(milliseconds: 1000),
      );

    }

    return result;

  }



  Future<int> updateSync(

    String table,

    Map<String, dynamic> values, {

    String? where,

    List<Object?>? whereArgs,

    DatabaseExecutor? executor,

    bool triggerSync = true,

  }) async {

    final db = executor ?? await database;

    final map = Map<String, dynamic>.from(values);



    // 🔢 ENFORCE 4-DECIMAL PRECISION

    map.forEach((key, value) {

      if (value is double) {

        map[key] = _roundValue(value);

      }

    });



    map['is_synced'] = 0;

    map['updated_at'] = CloudSyncService().nowUtcIso();

    final result = await db.update(

      table,

      map,

      where: where,

      whereArgs: whereArgs,

      conflictAlgorithm: sqflite.ConflictAlgorithm.replace,

    );

    if (triggerSync) {

      CloudSyncService().triggerAutoSync(
        (executor != null && executor is! Database)
            ? const Duration(milliseconds: 3000)
            : const Duration(milliseconds: 1000),
      );

    }

    return result;

  }



  Future<void> resetSyncStatus() async {

    final db = await database;

    final tables = [

      'users',

      'businesses',

      'parties',

      'products',

      'app_settings',

      'transactions',

      'transaction_items',

      'stock_batches',

      'payment_details',

      'expenses',

      'cash_ledger',

      'direct_sales',

      'transaction_charges',

      'business_settings',

      'business_features',

      'product_custom_fields',

      'product_custom_values',



      'cash_entries',

      'stock_transactions',

      'product_units',

      'devices',

      'accounts',

      'journal_entries',

      'journal_lines',

      'bank_accounts',

      'bank_transactions',

      'investors',

      'investor_transactions',

    ];



    for (final table in tables) {

      await db.update(table, {'is_synced': 0});

    }

    CloudSyncService().triggerAutoSync();

  }



  Future<int> deleteSync(

    String table, {

    String? where,

    List<Object?>? whereArgs,

    DatabaseExecutor? executor,

    bool triggerSync = true,

  }) async {

    final db = executor ?? await database;

    final result = await db.update(

      table,

      {

        'is_deleted': 1,

        'is_synced': 0,

        'updated_at': DateTime.now().toIso8601String(),

      },

      where: where,

      whereArgs: whereArgs,

    );

    if (triggerSync) {

      CloudSyncService().triggerAutoSync(
        (executor != null && executor is! Database)
            ? const Duration(milliseconds: 3000)
            : const Duration(milliseconds: 1000),
      );

    }

    return result;

  }



  /// Wipes all tables except app_settings for a clean restore

  Future<void> clearLocalDataExceptSettings() async {

    final db = await database;

    final tables = [

      'journal_lines',

      'journal_entries',

      'accounts',

      'stock_transactions',

      'cash_entries',

      'payment_details',

      'transaction_items',

      'transaction_charges',

      'transactions',

      'stock_batches',

      'products',

      'parties',

      'businesses',

      'users',

      'devices',

      'cash_ledger',

      'direct_sales',

      'product_units',

      'bank_transactions',

      'bank_accounts',

      'expenses',

      'business_settings',

      'business_features',

      'product_custom_fields',

      'product_custom_values',

      'investors',

      'investor_transactions',



    ];



    await db.transaction((txn) async {

      for (final table in tables) {

        await txn.delete(table);

      }



      // 🔥 RESET AUTOINCREMENT: Clear the sequence table so the business ID starts at 1 again.

      // This is crucial for UI screens that hardcode businessId: 1.

      try {

        await txn.delete('sqlite_sequence');

      } catch (e) {

        // Table might not exist yet

      }

    });

  }



  /* =========================================================

   * CREATE DATABASE (FRESH INSTALL)

   * ========================================================= */



  Future<void> _onCreate(Database db, int version) async {

    await _createCoreTables(db);

    await _insertDefaults(db);

  }



  /* =========================================================

   * ORIGINAL TABLES (UNCHANGED)

   * ========================================================= */



  static const String _syncColumns =

      'uuid TEXT UNIQUE, is_synced INTEGER DEFAULT 0, updated_at TEXT, is_deleted INTEGER DEFAULT 0';



  Future<void> _createCoreTables(Database db) async {

    await db.execute('''

      CREATE TABLE users (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        phone TEXT,

        email TEXT,

        name TEXT,

        created_at TEXT,

        role TEXT CHECK(role IN ('SUPER_ADMIN', 'BRANCH_ADMIN', 'SALESMAN')) DEFAULT 'SALESMAN',

        assigned_business_id INTEGER,

        assigned_business_uuid TEXT,

        is_blocked INTEGER DEFAULT 0,

        secret_password TEXT,

        $_syncColumns

      )

    ''');



    

    await db.execute('''

      CREATE TABLE business_settings (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          invoice_prefix TEXT,

          phone TEXT,

          address TEXT,

          invoice_footer TEXT,

          secret_password TEXT,

          invoice_template TEXT DEFAULT 'Standard',

          logo_path TEXT,

          currency TEXT DEFAULT 'PKR',

          tax_percentage REAL DEFAULT 0,

          tax_enabled INTEGER DEFAULT 0,

          show_custom_details INTEGER DEFAULT 1,

          date_format TEXT DEFAULT 'dd-MM-yyyy',

          salesmen_list TEXT,

          $_syncColumns

        )

    ''');



    await db.execute('''

      CREATE TABLE business_features (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        feature_name TEXT,

        enabled INTEGER DEFAULT 0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE product_custom_fields (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT,

        type TEXT,

        is_required INTEGER DEFAULT 0,

        sort_order INTEGER DEFAULT 0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE product_custom_values (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        product_id INTEGER,

        field_id INTEGER,

        value TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS product_materials (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER NOT NULL,

        parent_product_id INTEGER NOT NULL,

        material_product_id INTEGER NOT NULL,

        quantity_per_unit REAL NOT NULL DEFAULT 1.0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE businesses (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        user_id INTEGER,

        name TEXT NOT NULL,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE parties (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT NOT NULL,

        phone TEXT,

        address TEXT,

        father_name TEXT,

        cnic TEXT,

        type TEXT CHECK(type IN ('customer','supplier')),

        balance REAL NOT NULL DEFAULT 0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE products (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT NOT NULL,

        unit TEXT NOT NULL,

        sale_price REAL NOT NULL DEFAULT 0,

        cost_price REAL NOT NULL DEFAULT 0,

        retail_price REAL DEFAULT 0.0,

        barcode TEXT,

        wholesale_min_qty REAL DEFAULT 1.0,

        sub_unit TEXT,

        conversion_rate REAL DEFAULT 1.0,

        is_sub_unit_enabled INTEGER DEFAULT 0,

        is_manufactured INTEGER DEFAULT 0,

        stock REAL NOT NULL DEFAULT 0,

        reserved_qty REAL NOT NULL DEFAULT 0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        party_id INTEGER,

        type TEXT CHECK(type IN ('sale','purchase','cash')),

        total REAL NOT NULL,

        discount REAL DEFAULT 0,

        discount_percent REAL DEFAULT 0,

        bill_no TEXT,

        created_at TEXT NOT NULL,

        sale_mode TEXT CHECK(sale_mode IN ('DIRECT','RESERVED')) DEFAULT 'DIRECT',

        sale_status TEXT CHECK(sale_status IN ('RESERVED','COMPLETED')) DEFAULT 'COMPLETED',

        release_date TEXT,

        transaction_date TEXT,

        edit_locked INTEGER DEFAULT 0,

        salesman TEXT,

        sale_channel TEXT DEFAULT 'WHOLESALE',

        vehicle_no TEXT,

        is_return INTEGER DEFAULT 0,

        customer_details TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE transaction_items (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        transaction_id INTEGER NOT NULL,

        product_id INTEGER NOT NULL,

        batch_id INTEGER,

        quantity REAL NOT NULL,

        base_quantity REAL NOT NULL,

        sale_unit TEXT,

        base_unit TEXT,

        price REAL NOT NULL,

        cost_rate REAL DEFAULT 0,

        discount_type TEXT DEFAULT 'percent',

        discount_value REAL DEFAULT 0,

        unit_length REAL DEFAULT 1.0,

        weight_per_unit REAL DEFAULT 1.0,

        serial_no TEXT,

        $_syncColumns,

        FOREIGN KEY (transaction_id) REFERENCES transactions(id),

        FOREIGN KEY (product_id) REFERENCES products(id),

        FOREIGN KEY (batch_id) REFERENCES stock_batches(id)

      )

    ''');



    await db.execute('''

      CREATE TABLE stock_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        product_id INTEGER,

        transaction_id INTEGER,

        type TEXT CHECK(type IN ('in','out')),

        quantity REAL,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE cash_entries (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        transaction_id INTEGER,

        payment_detail_id INTEGER,

        type TEXT CHECK(type IN ('in','out')),

        amount REAL,

        created_at TEXT,

        source TEXT DEFAULT 'bill',

        voucher_id TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE payment_details (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        transaction_id INTEGER,

        payment_type TEXT CHECK(payment_type IN ('cash','bank')),

        bank_name TEXT,

        account TEXT,

        transaction_ref TEXT,

        payment_date TEXT,

        created_at TEXT,

        source TEXT DEFAULT 'bill',

        voucher_id TEXT,

        edit_locked INTEGER DEFAULT 0,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE expenses (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        title TEXT NOT NULL,

        category TEXT NOT NULL,

        amount REAL NOT NULL CHECK(amount > 0),

        expense_date TEXT NOT NULL,

        note TEXT,

        created_at TEXT NOT NULL,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE app_settings (

        id INTEGER PRIMARY KEY,

        password TEXT,

        created_at TEXT,

        last_sync_time TEXT,

        $_syncColumns

      )

    ''');



    /// 🔁 UNIT CONVERSION (OPTIONAL)

    await db.execute('''

      CREATE TABLE product_units (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        product_id INTEGER NOT NULL,

        base_unit TEXT NOT NULL,

        sale_unit TEXT NOT NULL,

        conversion_factor REAL NOT NULL,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    /// 🚢 SUPPLIER / CONTAINER STOCK

    await db.execute('''

      CREATE TABLE stock_batches (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        product_id INTEGER NOT NULL,

        supplier_id INTEGER,

        investor_id INTEGER,

        container_no TEXT,

        vehicle_no TEXT,

        received_qty REAL NOT NULL,

        remaining_qty REAL NOT NULL,

        purchase_rate REAL NOT NULL,

        source_transaction_id INTEGER,

        received_at TEXT,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    /// 📊 STOCK ADJUSTMENTS (ZERO OUT / RESTORE / AUDIT)

    await db.execute('''

      CREATE TABLE stock_adjustments (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        product_id INTEGER NOT NULL,

        action_type TEXT CHECK(action_type IN ('ZERO_OUT', 'RESTORE', 'ADJUST')) NOT NULL,

        previous_stock REAL NOT NULL,

        new_stock REAL NOT NULL,

        difference_qty REAL NOT NULL,

        reason TEXT,

        batches_snapshot TEXT,

        created_at TEXT NOT NULL,

        $_syncColumns,

        FOREIGN KEY (product_id) REFERENCES products(id)

      )

    ''');



    /// 📒 ACCOUNTING (TRIAL BALANCE)

    await db.execute('''

      CREATE TABLE accounts (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT NOT NULL,

        type TEXT CHECK(type IN ('asset','liability','income','expense','equity')),

        ref_type TEXT,

        ref_id INTEGER,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE journal_entries (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        date TEXT NOT NULL,

        description TEXT,

        source TEXT,

        source_id INTEGER,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE journal_lines (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        journal_entry_id INTEGER,

        account_id INTEGER,

        debit REAL DEFAULT 0,

        credit REAL DEFAULT 0,

        $_syncColumns

      )

    ''');



    /// ☁️ DEVICE / SYNC

    await db.execute('''

      CREATE TABLE devices (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        device_id TEXT,

        device_type TEXT,

        last_seen_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE cash_ledger (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        type TEXT CHECK(type IN ('IN','OUT')) NOT NULL,

        source TEXT NOT NULL,          -- EXPENSE / SALE / PURCHASE

        ref_id INTEGER,               -- expense_id / transaction_id

        amount REAL NOT NULL,

        date TEXT NOT NULL,

        note TEXT,

        created_at TEXT NOT NULL,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE IF NOT EXISTS direct_sales (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        supplier_id INTEGER NOT NULL,

        customer_id INTEGER NOT NULL,

        product_id INTEGER NOT NULL,

        quantity INTEGER NOT NULL,

        buy_price REAL NOT NULL,

        sale_price REAL NOT NULL,

        total_buy REAL NOT NULL,

        total_sale REAL NOT NULL,

        profit REAL NOT NULL,

        created_at TEXT NOT NULL,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE transaction_charges (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        transaction_id INTEGER NOT NULL,

        charge_type TEXT NOT NULL,

        amount REAL NOT NULL,

        borne_by TEXT DEFAULT 'company',

        created_at TEXT NOT NULL,

        $_syncColumns,

        FOREIGN KEY(transaction_id) REFERENCES transactions(id)

      )



    ''');



    await db.execute('''

      CREATE TABLE bank_accounts (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        bank_name TEXT NOT NULL,

        account_title TEXT NOT NULL,

        account_number TEXT NOT NULL,

        balance REAL NOT NULL DEFAULT 0.0,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE bank_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        account_id INTEGER NOT NULL,

        type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL')),

        amount REAL NOT NULL CHECK(amount > 0),

        transaction_date TEXT NOT NULL,

        description TEXT,

        created_at TEXT,

        $_syncColumns,

        FOREIGN KEY(account_id) REFERENCES bank_accounts(id)

      )

    ''');



    await db.execute('''

      CREATE TABLE investors (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT NOT NULL,

        phone TEXT,

        balance REAL NOT NULL DEFAULT 0.0,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE investor_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        investor_id INTEGER NOT NULL,

        type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL','PROFIT','LOSS')),

        amount REAL NOT NULL,

        transaction_date TEXT NOT NULL,

        note TEXT,

        created_at TEXT,

        $_syncColumns,

        FOREIGN KEY(investor_id) REFERENCES investors(id)

      )

    ''');



    await db.execute('''

      CREATE TABLE qarza_persons (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        name TEXT NOT NULL,

        phone TEXT,

        address TEXT,

        type TEXT CHECK(type IN ('TAKEN', 'GIVEN', 'BOTH')) DEFAULT 'BOTH',

        notes TEXT,

        created_at TEXT,

        $_syncColumns

      )

    ''');



    await db.execute('''

      CREATE TABLE qarza_transactions (

        id INTEGER PRIMARY KEY AUTOINCREMENT,

        business_id INTEGER,

        person_id INTEGER NOT NULL,

        type TEXT CHECK(type IN ('TAKEN', 'TAKEN_RETURN', 'GIVEN', 'GIVEN_RETURN')),

        amount REAL NOT NULL,

        date TEXT NOT NULL,

        payment_method TEXT DEFAULT 'CASH',

        note TEXT,

        created_at TEXT,

        $_syncColumns,

        FOREIGN KEY(person_id) REFERENCES qarza_persons(id)

      )

    ''');

  }



  /* =========================================================

   * DEFAULT DATA

   * ========================================================= */



  Future<void> _insertDefaults(Database db) async {

    final now = DateTime.now().toIso8601String();



    // 💿 ONLY insert the settings record with a NULL password initially.

    // Business and User will be created manually by the user during the setup flow.

    await db.insert('app_settings', {

      'id': 1,

      'password': null,

      'created_at': now,

      'uuid': _uuid.v4(),

      'updated_at': now,

      'is_synced': 0,

    });

  }



  /// 🏢 Checks if at least one business exists.

  /// Used to determine if the app needs to go into setup mode.

  Future<bool> hasBusiness() async {

    final db = await database;

    final res = await db.query('businesses', limit: 1);

    return res.isNotEmpty;

  }



  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {

    /// Client will upgrade from version 1 → 2

    if (oldVersion < 2) {

      await db.transaction((txn) async {

        /// 1️⃣ Add new column

        await txn.execute(

          'ALTER TABLE cash_entries ADD COLUMN payment_detail_id INTEGER',

        );



        /// 2️⃣ Build correct mapping between cash_entries and payment_details

        final cashRows = await txn.query(

          'cash_entries',

          orderBy: 'created_at ASC',

        );



        for (final cash in cashRows) {

          final transactionId = cash['transaction_id'];

          final createdAt = cash['created_at'];



          if (transactionId == null || createdAt == null) continue;



          final payment = await txn.rawQuery(

            '''

          SELECT id

          FROM payment_details

          WHERE transaction_id = ?

          AND id NOT IN (

            SELECT payment_detail_id

            FROM cash_entries

            WHERE payment_detail_id IS NOT NULL

          )

          ORDER BY ABS(

            strftime('%s', payment_date) -

            strftime('%s', ?)

          ) ASC

          LIMIT 1

          ''',

            [transactionId, createdAt],

          );



          if (payment.isNotEmpty) {

            await txn.update(

              'cash_entries',

              {'payment_detail_id': payment.first['id']},

              where: 'id = ?',

              whereArgs: [cash['id']],

            );

          }

        }



        /// 3️⃣ Indexes for faster joins

        await txn.execute(

          'CREATE INDEX IF NOT EXISTS idx_cash_payment_detail '

          'ON cash_entries(payment_detail_id)',

        );



        await txn.execute(

          'CREATE INDEX IF NOT EXISTS idx_payment_transaction '

          'ON payment_details(transaction_id)',

        );

      });

    }



    if (oldVersion < 3) {

      await db.execute('''

        CREATE TABLE IF NOT EXISTS transaction_charges (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          transaction_id INTEGER NOT NULL,

          charge_type TEXT NOT NULL,

          amount REAL NOT NULL,

          created_at TEXT NOT NULL,

          FOREIGN KEY(transaction_id) REFERENCES transactions(id)

        )

      ''');



      /// helpful index for reports

      await db.execute('''

        CREATE INDEX IF NOT EXISTS idx_transaction_charges_tx

        ON transaction_charges(transaction_id)

      ''');

    }



    if (oldVersion < 4) {

      final tables = [

        'users',

        'businesses',

        'parties',

        'products',

        'transactions',

        'transaction_items',

        'stock_transactions',

        'cash_entries',

        'payment_details',

        'expenses',

        'product_units',

        'stock_batches',

        'accounts',

        'journal_entries',

        'journal_lines',

        'cash_ledger',

        'direct_sales',

        'transaction_charges',

      'business_settings',

      'business_features',

      'product_custom_fields',

      'product_custom_values',



        'app_settings',

        'devices',

      ];



      for (final table in tables) {

        final columns = await _getTableColumns(db, table);



        if (!columns.contains('uuid')) {

          await db.execute('ALTER TABLE $table ADD COLUMN uuid TEXT');

        }

        if (!columns.contains('is_synced')) {

          await db.execute(

            'ALTER TABLE $table ADD COLUMN is_synced INTEGER DEFAULT 0',

          );

        }

        if (!columns.contains('updated_at')) {

          await db.execute('ALTER TABLE $table ADD COLUMN updated_at TEXT');

        }



        if (!columns.contains('is_deleted')) {

          await db.execute(

            'ALTER TABLE $table ADD COLUMN is_deleted INTEGER DEFAULT 0',

          );

        }



        if (table == 'app_settings' && !columns.contains('last_sync_time')) {

          await db.execute(

            'ALTER TABLE app_settings ADD COLUMN last_sync_time TEXT',

          );

        }



        // Setting updated_at and uuid to now for existing rows.

        final now = DateTime.now().toIso8601String();

        await db.execute(

          "UPDATE $table SET updated_at = '$now', is_synced = 0 WHERE updated_at IS NULL OR is_synced IS NULL",

        );



        // 🔥 CRITICAL: Generate/Fix UUIDs for existing rows

        final rows = await db.query(table);

        for (final row in rows) {

          final id = row['id'];

          final uuid = row['uuid'] as String?;



          // Check if UUID is missing or invalid (standard UUID length is 36)

          if (uuid == null || uuid.isEmpty || uuid.length < 32) {

            await db.update(

              table,

              {'uuid': _uuid.v4()},

              where: 'id = ?',

              whereArgs: [id],

            );

          }

        }

      }

    }



    if (oldVersion < 5) {

      await _addColumnIfMissing(

        db,

        'cash_entries',

        'source',

        'TEXT DEFAULT "bill"',

      );

      await _addColumnIfMissing(

        db,

        'payment_details',

        'source',

        'TEXT DEFAULT "bill"',

      );

    }



    if (oldVersion < 6) {

      await _healMissingUUIDs(db);

    }



    if (oldVersion < 7) {

      await _repairDataPrecision(db);

    }



    if (oldVersion < 8) {

      await _addColumnIfMissing(

        db,

        'transaction_items',

        'unit_length',

        'REAL DEFAULT 1.0',

      );

      await _addColumnIfMissing(

        db,

        'transaction_items',

        'weight_per_unit',

        'REAL DEFAULT 1.0',

      );

    }



    if (oldVersion < 9) {

      // 🚀 CRITICAL: Fix missing columns in transaction_items

      await _addColumnIfMissing(

        db,

        'transaction_items',

        'base_quantity',

        'REAL NOT NULL DEFAULT 0',

      );

      await _addColumnIfMissing(db, 'transaction_items', 'sale_unit', 'TEXT');

      await _addColumnIfMissing(db, 'transaction_items', 'base_unit', 'TEXT');



      // 🚀 Ensure missing tables exist for older installs

      await db.execute('''

        CREATE TABLE IF NOT EXISTS direct_sales (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          supplier_id INTEGER NOT NULL,

          customer_id INTEGER NOT NULL,

          product_id INTEGER NOT NULL,

          quantity INTEGER NOT NULL,

          buy_price REAL NOT NULL,

          sale_price REAL NOT NULL,

          total_buy REAL NOT NULL,

          total_sale REAL NOT NULL,

          profit REAL NOT NULL,

          created_at TEXT NOT NULL,

          $_syncColumns

        )

      ''');



      await db.execute('''

        CREATE TABLE IF NOT EXISTS product_units (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          product_id INTEGER NOT NULL,

          base_unit TEXT NOT NULL,

          sale_unit TEXT NOT NULL,

          conversion_factor REAL NOT NULL,

          created_at TEXT,

          $_syncColumns

        )

      ''');

    }



    if (oldVersion < 10) {

      await _repairDataPrecision(db);

    }



    

    if (oldVersion < 11) {

      // 🚀 Rename pin to password in app_settings

      await _addColumnIfMissing(db, 'app_settings', 'password', 'TEXT');

      final cols = await _getTableColumns(db, 'app_settings');

      if (cols.contains('pin')) {

        await db.execute(

          'UPDATE app_settings SET password = pin WHERE pin IS NOT NULL',

        );

      }

    }



    if (oldVersion < 12) {

      await _addColumnIfMissing(db, 'transactions', 'transaction_date', 'TEXT');

    }



    if (oldVersion < 14) {

      final tablesToAdd = [

        'expenses',

        'cash_ledger',

        'direct_sales',

        'stock_batches',

        'cash_entries',

        'payment_details',

        'transaction_charges',

        'stock_transactions',

      ];

      for (final table in tablesToAdd) {

        await _addColumnIfMissing(db, table, 'business_id', 'INTEGER');

      }



      // Default standalone tables to business 1

      await db.execute(

          'UPDATE expenses SET business_id = 1 WHERE business_id IS NULL');

      await db.execute(

          'UPDATE cash_ledger SET business_id = 1 WHERE business_id IS NULL');

      await db.execute(

          'UPDATE direct_sales SET business_id = 1 WHERE business_id IS NULL');



      // Link stock_batches to business via supplier

      await db.execute('''

        UPDATE stock_batches 

        SET business_id = (SELECT business_id FROM parties WHERE parties.id = stock_batches.supplier_id)

        WHERE business_id IS NULL

      ''');



      // Link transaction-related tables to business via transactions

      final txTables = [

        'cash_entries',

        'payment_details',

        'transaction_charges',

        'stock_transactions',

      ];

      for (final table in txTables) {

        await db.execute('''

          UPDATE $table 

          SET business_id = (SELECT business_id FROM transactions WHERE transactions.id = $table.transaction_id)

          WHERE business_id IS NULL AND transaction_id IS NOT NULL

        ''');

      }

    }



    if (oldVersion < 14) {

      await db.execute('''

        CREATE TABLE business_settings (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          invoice_prefix TEXT,

          invoice_footer TEXT,

          invoice_template TEXT DEFAULT 'classic',

          logo_path TEXT,

          currency TEXT DEFAULT 'PKR',

          tax_percentage REAL DEFAULT 0,

          tax_enabled INTEGER DEFAULT 0,

          date_format TEXT DEFAULT 'dd-MM-yyyy',

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT

        )

      ''');



      await db.execute('''

        CREATE TABLE business_features (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          feature_name TEXT,

          enabled INTEGER DEFAULT 0,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT

        )

      ''');



      await db.execute('''

        CREATE TABLE product_custom_fields (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          name TEXT,

          type TEXT,

          is_required INTEGER DEFAULT 0,

          sort_order INTEGER DEFAULT 0,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT

        )

      ''');



      await db.execute('''

        CREATE TABLE product_custom_values (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          product_id INTEGER,

          field_id INTEGER,

          value TEXT,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT

        )

      ''');

    }



    if (oldVersion < 15) {

      await _addColumnIfMissing(db, 'transactions', 'discount', 'REAL DEFAULT 0');

      await _addColumnIfMissing(db, 'transaction_items', 'discount', 'REAL DEFAULT 0');

    }

    

    if (oldVersion < 16) {

      await _addColumnIfMissing(db, 'business_settings', 'secret_password', 'TEXT');

    }

    

    if (oldVersion < 17) {

      await _addColumnIfMissing(db, 'business_settings', 'invoice_template', "TEXT DEFAULT 'Standard'");

      await _addColumnIfMissing(db, 'business_settings', 'currency', "TEXT DEFAULT 'PKR'");

      await _addColumnIfMissing(db, 'business_settings', 'tax_enabled', 'INTEGER DEFAULT 0');

      await _addColumnIfMissing(db, 'business_settings', 'tax_percentage', 'REAL DEFAULT 0.0');

    }



    if (oldVersion < 18) {

      await _addColumnIfMissing(db, 'parties', 'address', 'TEXT');

    }



    if (oldVersion < 19) {

      await _addColumnIfMissing(db, 'business_settings', 'show_custom_details', 'INTEGER DEFAULT 1');

    }



    if (oldVersion < 20) {

      await _addColumnIfMissing(db, 'users', 'role', "TEXT CHECK(role IN ('SUPER_ADMIN', 'BRANCH_ADMIN', 'SALESMAN')) DEFAULT 'SALESMAN'");

      await _addColumnIfMissing(db, 'users', 'assigned_business_id', 'INTEGER');

      await _addColumnIfMissing(db, 'users', 'email', 'TEXT');

      await _addColumnIfMissing(db, 'transactions', 'edit_locked', 'INTEGER DEFAULT 0');

      await _addColumnIfMissing(db, 'payment_details', 'edit_locked', 'INTEGER DEFAULT 0');

    }



    if (oldVersion < 21) {

      await _addColumnIfMissing(db, 'parties', 'address', 'TEXT');

    }



    if (oldVersion < 22) {

      await _addColumnIfMissing(db, 'business_settings', 'salesmen_list', 'TEXT');

      await _addColumnIfMissing(db, 'transactions', 'salesman', 'TEXT');

    }



    if (oldVersion < 23) {

      await _addColumnIfMissing(db, 'transaction_items', 'cost_rate', 'REAL DEFAULT 0');

      await db.execute('''

        UPDATE transaction_items

        SET cost_rate = COALESCE(

          (SELECT purchase_rate FROM stock_batches WHERE stock_batches.id = transaction_items.batch_id AND purchase_rate > 0),

          (SELECT cost_price FROM products WHERE products.id = transaction_items.product_id AND cost_price > 0),

          (SELECT purchase_rate FROM stock_batches WHERE product_id = transaction_items.product_id AND purchase_rate > 0 ORDER BY id DESC LIMIT 1),

          (SELECT price FROM transaction_items ti2 JOIN transactions t2 ON t2.id = ti2.transaction_id WHERE ti2.product_id = transaction_items.product_id AND t2.type = 'purchase' AND ti2.price > 0 ORDER BY ti2.id DESC LIMIT 1),

          0

        )

        WHERE (cost_rate = 0 OR cost_rate IS NULL)

        AND (SELECT type FROM transactions WHERE transactions.id = transaction_items.transaction_id) = 'sale'

      ''');

    }



    if (oldVersion < 24) {

      await _addColumnIfMissing(db, 'transaction_items', 'discount_type', "TEXT DEFAULT 'percent'");

      await _addColumnIfMissing(db, 'transaction_items', 'discount_value', "REAL DEFAULT 0");

    }



    if (oldVersion < 25) {

      await _addColumnIfMissing(db, 'transactions', 'discount', "REAL DEFAULT 0");

      await _addColumnIfMissing(db, 'transactions', 'discount_percent', "REAL DEFAULT 0");

    }



    if (oldVersion < 26) {

      await _addColumnIfMissing(db, 'products', 'sub_unit', "TEXT");

      await _addColumnIfMissing(db, 'products', 'conversion_rate', "REAL DEFAULT 1.0");

      await _addColumnIfMissing(db, 'products', 'is_sub_unit_enabled', "INTEGER DEFAULT 0");

    }



    if (oldVersion < 27) {

      await db.execute('''

        CREATE TABLE IF NOT EXISTS bank_accounts (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          bank_name TEXT NOT NULL,

          account_title TEXT NOT NULL,

          account_number TEXT NOT NULL,

          balance REAL NOT NULL DEFAULT 0.0,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT

        )

      ''');



      await db.execute('''

        CREATE TABLE IF NOT EXISTS bank_transactions (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          account_id INTEGER NOT NULL,

          type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL')),

          amount REAL NOT NULL CHECK(amount > 0),

          transaction_date TEXT NOT NULL,

          description TEXT,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0,

          uuid TEXT,

          created_at TEXT,

          updated_at TEXT,

          FOREIGN KEY(account_id) REFERENCES bank_accounts(id)

        )

      ''');

    }



    if (oldVersion < 28) {

      await _addColumnIfMissing(db, 'transactions', 'is_return', 'INTEGER DEFAULT 0');

    }



    if (oldVersion < 29) {

      await _addColumnIfMissing(db, 'stock_batches', 'investor_id', 'INTEGER');

      

      await db.execute('''

        CREATE TABLE IF NOT EXISTS investors (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          uuid TEXT UNIQUE,

          business_id INTEGER,

          name TEXT NOT NULL,

          phone TEXT,

          balance REAL NOT NULL DEFAULT 0.0,

          created_at TEXT,

          updated_at TEXT,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0

        )

      ''');



      await db.execute('''

        CREATE TABLE IF NOT EXISTS investor_transactions (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          uuid TEXT UNIQUE,

          investor_id INTEGER NOT NULL,

          type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL','PROFIT','LOSS')),

          amount REAL NOT NULL,

          transaction_date TEXT NOT NULL,

          note TEXT,

          created_at TEXT,

          updated_at TEXT,

          is_synced INTEGER DEFAULT 0,

          is_deleted INTEGER DEFAULT 0

        )

      ''');

    }



    if (oldVersion < 30) {

      await _addColumnIfMissing(db, 'stock_batches', 'business_id', 'INTEGER');

      await _addColumnIfMissing(db, 'stock_batches', 'investor_id', 'INTEGER');

      await _addColumnIfMissing(db, 'stock_batches', 'container_no', 'TEXT');

      await _addColumnIfMissing(db, 'stock_batches', 'vehicle_no', 'TEXT');

      await _addColumnIfMissing(db, 'stock_batches', 'uuid', 'TEXT');

      await _addColumnIfMissing(db, 'stock_batches', 'is_synced', 'INTEGER DEFAULT 0');

      await _addColumnIfMissing(db, 'stock_batches', 'updated_at', 'TEXT');

      await _addColumnIfMissing(db, 'stock_batches', 'is_deleted', 'INTEGER DEFAULT 0');



      await db.execute('DROP TABLE IF EXISTS stock_batches_new');

      await db.execute('''

        CREATE TABLE stock_batches_new (

          id INTEGER PRIMARY KEY AUTOINCREMENT,

          business_id INTEGER,

          product_id INTEGER NOT NULL,

          supplier_id INTEGER,

          investor_id INTEGER,

          container_no TEXT,

          received_qty REAL NOT NULL,

          remaining_qty REAL NOT NULL,

          purchase_rate REAL NOT NULL,

          source_transaction_id INTEGER,

          received_at TEXT,

          created_at TEXT,

          uuid TEXT UNIQUE, 

          is_synced INTEGER DEFAULT 0, 

          updated_at TEXT, 

          is_deleted INTEGER DEFAULT 0

        )

      ''');



      final existingCols = await _getTableColumns(db, 'stock_batches');

      final targetCols = [

        'id', 'business_id', 'product_id', 'supplier_id', 'investor_id',

        'container_no', 'received_qty', 'remaining_qty', 'purchase_rate',

        'source_transaction_id', 'received_at', 'created_at', 'uuid',

        'is_synced', 'updated_at', 'is_deleted'

      ];

      final selectCols = targetCols.map((c) => existingCols.contains(c) ? c : 'NULL AS $c').join(', ');



      await db.execute('''

        INSERT INTO stock_batches_new (${targetCols.join(', ')})

        SELECT $selectCols

        FROM stock_batches

      ''');

      await db.execute('DROP TABLE stock_batches');

      await db.execute('ALTER TABLE stock_batches_new RENAME TO stock_batches');

    }



    if (oldVersion < 32) {

      await _addColumnIfMissing(db, 'users', 'is_blocked', 'INTEGER DEFAULT 0');

    }



    if (oldVersion < 34) {

      await _addColumnIfMissing(db, 'users', 'secret_password', 'TEXT');

    }

    if (oldVersion < 35) {
      await _addColumnIfMissing(db, 'parties', 'father_name', 'TEXT');
      await _addColumnIfMissing(db, 'parties', 'cnic', 'TEXT');
      await _addColumnIfMissing(db, 'transaction_items', 'serial_no', 'TEXT');
    await _addColumnIfMissing(db, 'transaction_items', 'custom_attributes', 'TEXT');
      await _addColumnIfMissing(db, 'transactions', 'customer_details', 'TEXT');
      await _addColumnIfMissing(db, 'business_settings', 'business_type', "TEXT DEFAULT 'GENERAL'");
      await _addColumnIfMissing(db, 'business_settings', 'ask_customer_father_name', 'INTEGER DEFAULT 0');
      await _addColumnIfMissing(db, 'business_settings', 'ask_customer_cnic', 'INTEGER DEFAULT 0');
      await _addColumnIfMissing(db, 'business_settings', 'enable_imei_serial', 'INTEGER DEFAULT 0');
      await _addColumnIfMissing(db, 'business_settings', 'print_imei_on_invoice', 'INTEGER DEFAULT 1');
    }

  }



  Future<void> _addColumnIfMissing(

    Database db,

    String table,

    String column,

    String type,

  ) async {

    final tableCheck = await db.rawQuery(

      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",

      [table],

    );

    if (tableCheck.isEmpty) return;



    final cols = await _getTableColumns(db, table);

    if (!cols.contains(column)) {

      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');

    }

  }



  Future<void> _healMissingUUIDs(Database db) async {

    final tables = [

      'users',

      'businesses',

      'parties',

      'products',

      'transactions',

      'transaction_items',

      'stock_transactions',

      'cash_entries',

      'payment_details',

      'expenses',

      'app_settings',

      'product_units',

      'stock_batches',

      'accounts',

      'journal_entries',

      'journal_lines',

      'devices',

      'cash_ledger',

      'direct_sales',

      'transaction_charges',

      'business_settings',

      'business_features',

      'product_custom_fields',

      'product_custom_values',

      'investors',

      'investor_transactions',



    ];



    for (final table in tables) {

      try {

        final rows = await db.query(table, columns: ['id', 'uuid']);



        for (final row in rows) {

          final id = row['id'];

          final uuid = row['uuid'] as String?;



          if (uuid == null || uuid.trim().isEmpty || uuid.length < 32) {

            await db.update(

              table,

              {

                'uuid': _uuid.v4(),

                'is_synced': 0, // Mark for sync so Supabase gets the fixed UUID

                'updated_at': DateTime.now().toIso8601String(),

              },

              where: 'id = ?',

              whereArgs: [id],

            );

          }

        }

      } catch (e) {

        // Table might not exist yet if it was added in a later version

      }

    }

  }



  Future<void> _repairDataPrecision(Database db) async {

    final now = DateTime.now().toIso8601String();



    final tablesAndCols = {

      'parties': ['balance'],

      'products': ['stock', 'reserved_qty', 'sale_price', 'cost_price'],

      'transactions': ['total'],

      'transaction_items': [

        'quantity',

        'base_quantity',

        'price',

        'unit_length',

        'weight_per_unit',

      ],

      'cash_entries': ['amount'],

      'stock_batches': ['received_qty', 'remaining_qty', 'purchase_rate'],

      'journal_lines': ['debit', 'credit'],

      'cash_ledger': ['amount'],

      'direct_sales': [

        'buy_price',

        'sale_price',

        'total_buy',

        'total_sale',

        'profit',

      ],

      'transaction_charges': ['amount'],

      'expenses': ['amount'],

      'product_units': ['conversion_factor'],

      'stock_transactions': ['quantity'],

    };



    for (final entry in tablesAndCols.entries) {

      final table = entry.key;

      final columns = entry.value;



      for (final col in columns) {

        try {

          // Only update if rounding actually changes the value (beyond float noise)

          await db.rawUpdate(

            '''

            UPDATE $table 

            SET $col = ROUND($col, 4),

                is_synced = 0,

                updated_at = ?

            WHERE ABS($col - ROUND($col, 4)) > 0.000001

          ''',

            [now],

          );

        } catch (e) {

          // Ignore errors

        }

      }

    }

  }



  Future<List<String>> _getTableColumns(Database db, String table) async {

    final List<Map<String, dynamic>> result = await db.rawQuery(

      'PRAGMA table_info($table)',

    );

    return result.map((row) => row['name'] as String).toList();

  }

}

