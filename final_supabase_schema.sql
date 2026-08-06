-- ==========================================
-- FINAL SUPABASE SCHEMA
-- Use this in your Supabase SQL Editor to sync everything.
-- ==========================================

-- 1. USERS
CREATE TABLE IF NOT EXISTS users (
    uuid TEXT PRIMARY KEY,
    phone TEXT,
    email TEXT,
    name TEXT,
    created_at TEXT,
    role TEXT CHECK(role IN ('SUPER_ADMIN', 'BRANCH_ADMIN', 'SALESMAN', 'RECOVERY_MAN', 'CUSTOMER')) DEFAULT 'SALESMAN',
    assigned_business_uuid TEXT,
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

-- 3. BUSINESS SETTINGS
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
    show_custom_details INTEGER DEFAULT 1,
    date_format TEXT DEFAULT 'dd-MM-yyyy',
    salesmen_list TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 4. BUSINESS FEATURES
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

-- 5. PARTIES (Customers / Suppliers)
CREATE TABLE IF NOT EXISTS parties (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    type TEXT CHECK(type IN ('customer','supplier')),
    unique_khata_id TEXT,
    balance REAL NOT NULL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 6. PRODUCTS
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

-- 7. PRODUCT CUSTOM FIELDS
CREATE TABLE IF NOT EXISTS product_custom_fields (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,      -- For Sync Resolution
    name TEXT,
    type TEXT,
    is_required INTEGER DEFAULT 0,
    sort_order INTEGER DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 8. PRODUCT CUSTOM VALUES
CREATE TABLE IF NOT EXISTS product_custom_values (
    uuid TEXT PRIMARY KEY,
    product_id INTEGER,
    product_uuid TEXT,       -- For Sync Resolution
    field_id INTEGER,
    field_uuid TEXT,         -- For Sync Resolution
    value TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 9. PRODUCT UNITS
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

-- 10. STOCK BATCHES
CREATE TABLE IF NOT EXISTS stock_batches (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 11. TRANSACTIONS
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
    edit_locked INTEGER DEFAULT 0,
    edit_count INTEGER DEFAULT 0,
    salesman TEXT,
    discount REAL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 12. TRANSACTION ITEMS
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
    cost_rate REAL DEFAULT 0,
    unit_length REAL DEFAULT 1.0,
    weight_per_unit REAL DEFAULT 1.0,
    discount REAL DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 13. STOCK TRANSACTIONS
CREATE TABLE IF NOT EXISTS stock_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 14. CASH ENTRIES
CREATE TABLE IF NOT EXISTS cash_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 15. PAYMENT DETAILS
CREATE TABLE IF NOT EXISTS payment_details (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT, -- For Sync Resolution
    payment_type TEXT CHECK(payment_type IN ('cash','bank')),
    bank_name TEXT,
    account TEXT,
    transaction_ref TEXT,
    payment_date TEXT,
    created_at TEXT,
    source TEXT DEFAULT 'bill',
    edit_locked INTEGER DEFAULT 0,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 16. EXPENSES
CREATE TABLE IF NOT EXISTS expenses (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 17. APP SETTINGS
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

-- 18. CASH LEDGER
CREATE TABLE IF NOT EXISTS cash_ledger (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 19. DIRECT SALES
CREATE TABLE IF NOT EXISTS direct_sales (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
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

-- 20. ACCOUNTS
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

-- 21. JOURNAL ENTRIES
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

-- 22. JOURNAL LINES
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

-- 23. DEVICES
CREATE TABLE IF NOT EXISTS devices (
    uuid TEXT PRIMARY KEY,
    device_id TEXT,
    device_type TEXT,
    last_seen_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 24. TRANSACTION CHARGES
CREATE TABLE IF NOT EXISTS transaction_charges (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT,   -- For Sync Resolution
    charge_type TEXT CHECK(charge_type IN ('labour','transport')),
    amount REAL DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- ==========================================
-- ROW-LEVEL SECURITY (RLS) FIXES
-- ==========================================
-- Run these commands to fix the "new row violates row-level security policy" errors
ALTER TABLE users DISABLE ROW LEVEL SECURITY;
ALTER TABLE businesses DISABLE ROW LEVEL SECURITY;
ALTER TABLE business_settings DISABLE ROW LEVEL SECURITY;
ALTER TABLE business_features DISABLE ROW LEVEL SECURITY;
ALTER TABLE parties DISABLE ROW LEVEL SECURITY;
ALTER TABLE products DISABLE ROW LEVEL SECURITY;
ALTER TABLE product_custom_fields DISABLE ROW LEVEL SECURITY;
ALTER TABLE product_custom_values DISABLE ROW LEVEL SECURITY;
ALTER TABLE product_units DISABLE ROW LEVEL SECURITY;
ALTER TABLE stock_batches DISABLE ROW LEVEL SECURITY;
ALTER TABLE transactions DISABLE ROW LEVEL SECURITY;
ALTER TABLE transaction_items DISABLE ROW LEVEL SECURITY;
ALTER TABLE stock_transactions DISABLE ROW LEVEL SECURITY;
ALTER TABLE cash_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE payment_details DISABLE ROW LEVEL SECURITY;
ALTER TABLE expenses DISABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings DISABLE ROW LEVEL SECURITY;
ALTER TABLE cash_ledger DISABLE ROW LEVEL SECURITY;
ALTER TABLE direct_sales DISABLE ROW LEVEL SECURITY;
ALTER TABLE accounts DISABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entries DISABLE ROW LEVEL SECURITY;
ALTER TABLE journal_lines DISABLE ROW LEVEL SECURITY;
ALTER TABLE devices DISABLE ROW LEVEL SECURITY;
ALTER TABLE transaction_charges DISABLE ROW LEVEL SECURITY;

-- ==========================================
-- COLUMN ADDITIONS FOR EXISTING TABLES (MIGRATIONS)
-- ==========================================
ALTER TABLE business_settings ADD COLUMN IF NOT EXISTS salesmen_list TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS salesman TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS discount REAL DEFAULT 0;
ALTER TABLE transaction_items ADD COLUMN IF NOT EXISTS discount REAL DEFAULT 0;
ALTER TABLE transaction_items ADD COLUMN IF NOT EXISTS cost_rate REAL DEFAULT 0;
