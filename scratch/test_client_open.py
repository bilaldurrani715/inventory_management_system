import sqlite3

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
c = conn.cursor()

print("Testing database opening migrations...")

# 1. Create tables if not exists
c.execute('''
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
''')

c.execute('''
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
''')

c.execute('''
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
''')

c.execute('''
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
''')

c.execute('''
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
''')

def add_col_if_missing(table, col, col_type):
    c.execute(f"PRAGMA table_info({table})")
    cols = [r[1] for r in c.fetchall()]
    if col not in cols:
        print(f"Adding {col} to {table}")
        c.execute(f"ALTER TABLE {table} ADD COLUMN {col} {col_type}")

add_col_if_missing('users', 'is_blocked', 'INTEGER DEFAULT 0')
add_col_if_missing('users', 'secret_password', 'TEXT')
add_col_if_missing('users', 'assigned_business_uuid', 'TEXT')
add_col_if_missing('products', 'is_manufactured', 'INTEGER DEFAULT 0')
add_col_if_missing('cash_entries', 'voucher_id', 'TEXT')
add_col_if_missing('payment_details', 'voucher_id', 'TEXT')
add_col_if_missing('stock_batches', 'investor_id', 'INTEGER')
add_col_if_missing('transactions', 'vehicle_no', 'TEXT')
add_col_if_missing('stock_batches', 'vehicle_no', 'TEXT')
add_col_if_missing('bank_accounts', 'created_at', 'TEXT')
add_col_if_missing('bank_transactions', 'created_at', 'TEXT')
add_col_if_missing('accounts', 'created_at', 'TEXT')
add_col_if_missing('journal_entries', 'created_at', 'TEXT')
add_col_if_missing('journal_lines', 'created_at', 'TEXT')
add_col_if_missing('transaction_charges', 'borne_by', "TEXT DEFAULT 'company'")
add_col_if_missing('payment_details', 'note', 'TEXT')
add_col_if_missing('cash_entries', 'note', 'TEXT')
add_col_if_missing('bank_transactions', 'note', 'TEXT')
add_col_if_missing('qarza_transactions', 'payment_type', "TEXT DEFAULT 'cash'")
add_col_if_missing('qarza_transactions', 'bank_account_id', 'INTEGER')
add_col_if_missing('qarza_transactions', 'bank_name', 'TEXT')
add_col_if_missing('qarza_transactions', 'account_number', 'TEXT')
add_col_if_missing('qarza_transactions', 'transaction_ref', 'TEXT')
add_col_if_missing('direct_sales', 'payment_type', "TEXT DEFAULT 'cash'")
add_col_if_missing('direct_sales', 'bank_account_id', 'INTEGER')
add_col_if_missing('direct_sales', 'bank_name', 'TEXT')
add_col_if_missing('direct_sales', 'account_number', 'TEXT')
add_col_if_missing('direct_sales', 'transaction_ref', 'TEXT')
add_col_if_missing('direct_sales', 'note', 'TEXT')

conn.commit()

c.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [r[0] for r in c.fetchall() if r[0] != 'sqlite_sequence']
print(f"Total tables now: {len(tables)}")
print("All tables:", sorted(tables))

conn.close()
print("Success!")
