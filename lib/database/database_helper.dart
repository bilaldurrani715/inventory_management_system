import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _db;

  DatabaseHelper._internal();

  /// 🔢 VERSION BUMP (ADD-ONLY CHANGE)
  static const int _dbVersion = 1;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'inventory.db');

    return databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onCreate: _onCreate, // fresh install
      ),
    );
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

  Future<void> _createCoreTables(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phone TEXT,
        name TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE businesses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        name TEXT NOT NULL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        name TEXT NOT NULL,
        phone TEXT,
        type TEXT CHECK(type IN ('customer','supplier')),
        balance REAL NOT NULL DEFAULT 0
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
        stock REAL NOT NULL DEFAULT 0,
        reserved_qty REAL NOT NULL DEFAULT 0

      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        party_id INTEGER,
        type TEXT CHECK(type IN ('sale','purchase','cash')),
        total REAL NOT NULL,
        bill_no TEXT,
        created_at TEXT NOT NULL,
        sale_mode TEXT CHECK(sale_mode IN ('DIRECT','RESERVED')) DEFAULT 'DIRECT',
        sale_status TEXT CHECK(sale_status IN ('RESERVED','COMPLETED')) DEFAULT 'COMPLETED',
        release_date TEXT

        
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

  FOREIGN KEY (transaction_id) REFERENCES transactions(id),
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (batch_id) REFERENCES stock_batches(id)
)

    ''');

    await db.execute('''
      CREATE TABLE stock_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        transaction_id INTEGER,
        type TEXT CHECK(type IN ('in','out')),
        quantity REAL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE cash_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER,
        type TEXT CHECK(type IN ('in','out')),
        amount REAL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE payment_details (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER,
        payment_type TEXT CHECK(payment_type IN ('cash','bank')),
        bank_name TEXT,
        account TEXT,
        transaction_ref TEXT,
        payment_date TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        amount REAL NOT NULL CHECK(amount > 0),
        expense_date TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        id INTEGER PRIMARY KEY,
        pin TEXT,
        created_at TEXT,
        updated_at TEXT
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
        created_at TEXT
      )
    ''');

    /// 🚢 SUPPLIER / CONTAINER STOCK
    await db.execute('''
      CREATE TABLE stock_batches (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER NOT NULL,
        supplier_id INTEGER NOT NULL,
        container_no TEXT,
        received_qty REAL NOT NULL,
        remaining_qty REAL NOT NULL,
        purchase_rate REAL NOT NULL,
        source_transaction_id INTEGER,
        received_at TEXT,
        created_at TEXT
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
        created_at TEXT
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
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE journal_lines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        journal_entry_id INTEGER,
        account_id INTEGER,
        debit REAL DEFAULT 0,
        credit REAL DEFAULT 0
      )
    ''');

    /// ☁️ DEVICE / SYNC
    await db.execute('''
      CREATE TABLE devices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        device_id TEXT,
        device_type TEXT,
        last_seen_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE cash_ledger (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  type TEXT CHECK(type IN ('IN','OUT')) NOT NULL,
  source TEXT NOT NULL,          -- EXPENSE / SALE / PURCHASE
  ref_id INTEGER,               -- expense_id / transaction_id
  amount REAL NOT NULL,
  date TEXT NOT NULL,
  note TEXT,
  created_at TEXT NOT NULL
);

      ''');

    await db.execute('''
  CREATE TABLE IF NOT EXISTS direct_sales (
    id INTEGER PRIMARY KEY AUTOINCREMENT,

    -- 🔗 Relations (IDs, not names)
    supplier_id INTEGER NOT NULL,
    customer_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,

    -- 📦 Sale data
    quantity INTEGER NOT NULL,
    buy_price REAL NOT NULL,
    sale_price REAL NOT NULL,

    -- 💰 Calculated values (stored for performance)
    total_buy REAL NOT NULL,
    total_sale REAL NOT NULL,
    profit REAL NOT NULL,

    created_at TEXT NOT NULL
  )
''');

  }

  /* =========================================================
   * DEFAULT DATA
   * ========================================================= */

  Future<void> _insertDefaults(Database db) async {
    final now = DateTime.now().toIso8601String();

    await db.insert('users', {
      'phone': '0000000000',
      'name': 'Admin',
      'created_at': now,
    });

    await db.insert('businesses', {
      'user_id': 1,
      'name': 'My Business',
      'created_at': now,
    });

    await db.insert('app_settings', {'id': 1, 'pin': null, 'created_at': now});
  }
}
