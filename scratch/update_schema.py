import os

content = """-- ==========================================
-- FINAL SUPABASE SCHEMA (CORRESPONDING TO APP VERSION 17)
-- Use this in your Supabase SQL Editor to sync everything.
-- Note: product_custom_fields and product_custom_values are excluded for now.
-- ==========================================

-- 1. USERS
CREATE TABLE IF NOT EXISTS users (
    uuid TEXT PRIMARY KEY,
    phone TEXT,
    name TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 2. BUSINESSES
CREATE TABLE IF NOT EXISTS businesses (
    uuid TEXT PRIMARY KEY,
    user_id TEXT,
    name TEXT NOT NULL,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 3. PARTIES
CREATE TABLE IF NOT EXISTS parties (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    name TEXT NOT NULL,
    phone TEXT,
    type TEXT CHECK(type IN ('customer','supplier')),
    balance REAL NOT NULL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 4. PRODUCTS
CREATE TABLE IF NOT EXISTS products (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    name TEXT NOT NULL,
    unit TEXT NOT NULL,
    sale_price REAL NOT NULL DEFAULT 0,
    cost_price REAL NOT NULL DEFAULT 0,
    stock REAL NOT NULL DEFAULT 0,
    reserved_qty REAL NOT NULL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 5. TRANSACTIONS
CREATE TABLE IF NOT EXISTS transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    party_id INTEGER,
    party_uuid TEXT,         -- For Sync Resolution
    type TEXT CHECK(type IN ('sale','purchase','cash')),
    total REAL NOT NULL,
    bill_no TEXT,
    created_at TEXT NOT NULL,
    sale_mode TEXT CHECK(sale_mode IN ('DIRECT','RESERVED')) DEFAULT 'DIRECT',
    sale_status TEXT CHECK(sale_status IN ('RESERVED','COMPLETED')) DEFAULT 'COMPLETED',
    release_date TEXT,
    transaction_date TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 6. TRANSACTION_ITEMS
CREATE TABLE IF NOT EXISTS transaction_items (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT, -- For Sync Resolution
    product_id INTEGER,
    product_uuid TEXT,     -- For Sync Resolution
    batch_id INTEGER,
    batch_uuid TEXT,       -- For Sync Resolution
    quantity REAL NOT NULL,
    base_quantity REAL NOT NULL DEFAULT 0,
    sale_unit TEXT,
    base_unit TEXT,
    price REAL NOT NULL,
    discount REAL DEFAULT 0, -- Added in v14
    unit_length REAL DEFAULT 1.0,
    weight_per_unit REAL DEFAULT 1.0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 7. STOCK_TRANSACTIONS
CREATE TABLE IF NOT EXISTS stock_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    product_id INTEGER,
    product_uuid TEXT,       -- For Sync Resolution
    transaction_id INTEGER,
    transaction_uuid TEXT,   -- For Sync Resolution
    type TEXT CHECK(type IN ('in','out')),
    quantity REAL,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 8. CASH_ENTRIES
CREATE TABLE IF NOT EXISTS cash_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    transaction_id INTEGER,
    transaction_uuid TEXT, -- For Sync Resolution
    payment_detail_id INTEGER,
    payment_detail_uuid TEXT, -- For Sync Resolution
    type TEXT CHECK(type IN ('in','out')),
    amount REAL,
    created_at TEXT,
    source TEXT DEFAULT 'bill',
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 9. PAYMENT_DETAILS
CREATE TABLE IF NOT EXISTS payment_details (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    transaction_id INTEGER,
    transaction_uuid TEXT, -- For Sync Resolution
    payment_type TEXT CHECK(payment_type IN ('cash','bank')),
    bank_name TEXT,
    account TEXT,
    transaction_ref TEXT,
    payment_date TEXT,
    created_at TEXT,
    source TEXT DEFAULT 'bill',
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 10. EXPENSES
CREATE TABLE IF NOT EXISTS expenses (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    title TEXT NOT NULL,
    category TEXT NOT NULL,
    amount REAL NOT NULL CHECK(amount > 0),
    expense_date TEXT NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 11. APP_SETTINGS
CREATE TABLE IF NOT EXISTS app_settings (
    id INTEGER PRIMARY KEY,
    uuid TEXT UNIQUE,
    user_id uuid, -- For Row Level Security
    password TEXT,
    created_at TEXT,
    last_sync_time TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 12. PRODUCT_UNITS
CREATE TABLE IF NOT EXISTS product_units (
    uuid TEXT PRIMARY KEY,
    product_id INTEGER,
    product_uuid TEXT,       -- For Sync Resolution
    base_unit TEXT NOT NULL,
    sale_unit TEXT NOT NULL,
    conversion_factor REAL NOT NULL,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 13. STOCK_BATCHES
CREATE TABLE IF NOT EXISTS stock_batches (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    product_id INTEGER,
    product_uuid TEXT,       -- For Sync Resolution
    supplier_id INTEGER,
    supplier_uuid TEXT,      -- For Sync Resolution
    container_no TEXT,
    received_qty REAL NOT NULL,
    remaining_qty REAL NOT NULL,
    purchase_rate REAL NOT NULL,
    source_transaction_id INTEGER,
    source_transaction_uuid TEXT, -- For Sync Resolution
    received_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 14. ACCOUNTS
CREATE TABLE IF NOT EXISTS accounts (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    name TEXT NOT NULL,
    type TEXT CHECK(type IN ('asset','liability','income','expense','equity')),
    ref_type TEXT,
    ref_id INTEGER,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 15. JOURNAL_ENTRIES
CREATE TABLE IF NOT EXISTS journal_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    date TEXT NOT NULL,
    description TEXT,
    source TEXT,
    source_id INTEGER,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 16. JOURNAL_LINES
CREATE TABLE IF NOT EXISTS journal_lines (
    uuid TEXT PRIMARY KEY,
    journal_entry_id INTEGER,
    journal_entry_uuid TEXT, -- For Sync Resolution
    account_id INTEGER,
    account_uuid TEXT,       -- For Sync Resolution
    debit REAL DEFAULT 0,
    credit REAL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 17. DEVICES
CREATE TABLE IF NOT EXISTS devices (
    uuid TEXT PRIMARY KEY,
    device_id TEXT,
    device_type TEXT,
    last_seen_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 18. CASH_LEDGER
CREATE TABLE IF NOT EXISTS cash_ledger (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    type TEXT CHECK(type IN ('IN','OUT')) NOT NULL,
    source TEXT NOT NULL,
    ref_id INTEGER,
    ref_uuid TEXT,           -- For Sync Resolution
    amount REAL NOT NULL,
    date TEXT NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 19. DIRECT_SALES
CREATE TABLE IF NOT EXISTS direct_sales (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    supplier_id INTEGER,
    supplier_uuid TEXT,      -- For Sync Resolution
    customer_id INTEGER,
    customer_uuid TEXT,      -- For Sync Resolution
    product_id INTEGER,
    product_uuid TEXT,       -- For Sync Resolution
    quantity INTEGER NOT NULL,
    buy_price REAL NOT NULL,
    sale_price REAL NOT NULL,
    total_buy REAL NOT NULL,
    total_sale REAL NOT NULL,
    profit REAL NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 20. TRANSACTION_CHARGES
CREATE TABLE IF NOT EXISTS transaction_charges (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,     -- Added in v13
    business_uuid TEXT,      -- Added in v13
    transaction_id INTEGER,
    transaction_uuid TEXT,   -- For Sync Resolution
    charge_type TEXT NOT NULL,
    amount REAL NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 21. BUSINESS_SETTINGS (New Table)
CREATE TABLE IF NOT EXISTS business_settings (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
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
    date_format TEXT DEFAULT 'dd-MM-yyyy',
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 22. BUSINESS_FEATURES (New Table)
CREATE TABLE IF NOT EXISTS business_features (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    feature_name TEXT,
    enabled INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- ==========================================
-- END OF SCHEMA
-- ==========================================
"""

with open('final_supabase_schema.sql', 'w', encoding='utf-8') as f:
    f.write(content)
