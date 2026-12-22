-- =======================================================================================
-- PRODUCTION SUPABASE DATABASE SCHEMA SCRIPT
-- Compatible with: Inventory Management System (Cross-Device Offline Sync)
-- Run this complete script in the Supabase SQL Editor for any new/client Supabase project.
-- =======================================================================================

-- ENABLE EXTENSIONS
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. USERS
CREATE TABLE IF NOT EXISTS users (
    uuid TEXT PRIMARY KEY,
    name TEXT,
    phone TEXT,
    email TEXT,
    role TEXT CHECK(role IN ('SUPER_ADMIN', 'BRANCH_ADMIN', 'SALESMAN')) DEFAULT 'SALESMAN',
    assigned_business_id INTEGER,
    assigned_business_uuid TEXT,
    is_blocked INTEGER DEFAULT 0,
    secret_password TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 2. BUSINESSES
CREATE TABLE IF NOT EXISTS businesses (
    uuid TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    user_id UUID,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 3. BUSINESS SETTINGS
CREATE TABLE IF NOT EXISTS business_settings (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    invoice_prefix TEXT,
    phone TEXT,
    address TEXT,
    invoice_footer TEXT,
    secret_password TEXT,
    invoice_template TEXT DEFAULT 'Standard',
    logo_path TEXT,
    currency TEXT DEFAULT 'PKR',
    tax_percentage REAL DEFAULT 0.0,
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
    business_uuid TEXT,
    feature_name TEXT,
    enabled INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 5. APP SETTINGS (SINGLETON CONFIG)
CREATE TABLE IF NOT EXISTS app_settings (
    uuid TEXT PRIMARY KEY,
    id INTEGER,
    password TEXT,
    user_id UUID,
    last_sync_time TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 6. PARTIES (CUSTOMERS & SUPPLIERS)
CREATE TABLE IF NOT EXISTS parties (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    type TEXT CHECK(type IN ('customer','supplier')),
    balance REAL NOT NULL DEFAULT 0.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 7. PRODUCTS
CREATE TABLE IF NOT EXISTS products (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    unit TEXT NOT NULL,
    sale_price REAL NOT NULL DEFAULT 0.0,
    cost_price REAL NOT NULL DEFAULT 0.0,
    stock REAL NOT NULL DEFAULT 0.0,
    reserved_qty REAL NOT NULL DEFAULT 0.0,
    sub_unit TEXT,
    conversion_rate REAL DEFAULT 1.0,
    is_sub_unit_enabled INTEGER DEFAULT 0,
    is_manufactured INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 8. PRODUCT CUSTOM FIELDS
CREATE TABLE IF NOT EXISTS product_custom_fields (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT,
    type TEXT,
    is_required INTEGER DEFAULT 0,
    sort_order INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 9. PRODUCT CUSTOM VALUES
CREATE TABLE IF NOT EXISTS product_custom_values (
    uuid TEXT PRIMARY KEY,
    product_id INTEGER,
    product_uuid TEXT,
    field_id INTEGER,
    field_uuid TEXT,
    value TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 10. PRODUCT UNITS
CREATE TABLE IF NOT EXISTS product_units (
    uuid TEXT PRIMARY KEY,
    product_id INTEGER,
    product_uuid TEXT,
    unit_name TEXT NOT NULL,
    conversion_factor REAL NOT NULL,
    is_base_unit INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 11. INVESTORS
CREATE TABLE IF NOT EXISTS investors (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    phone TEXT,
    balance REAL NOT NULL DEFAULT 0.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 12. INVESTOR TRANSACTIONS
CREATE TABLE IF NOT EXISTS investor_transactions (
    uuid TEXT PRIMARY KEY,
    investor_id INTEGER,
    investor_uuid TEXT,
    type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL','PROFIT','LOSS')),
    amount REAL NOT NULL,
    transaction_date TEXT NOT NULL,
    note TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 13. STOCK BATCHES
CREATE TABLE IF NOT EXISTS stock_batches (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
    supplier_id INTEGER,
    supplier_uuid TEXT,
    investor_id BIGINT,
    investor_uuid TEXT,
    container_no TEXT,
    vehicle_no TEXT,
    received_qty REAL NOT NULL,
    remaining_qty REAL NOT NULL,
    purchase_rate REAL NOT NULL,
    source_transaction_id INTEGER,
    source_transaction_uuid TEXT,
    received_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 14. TRANSACTIONS (SALES, PURCHASES, RETURNS)
CREATE TABLE IF NOT EXISTS transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    party_id INTEGER,
    party_uuid TEXT,
    type TEXT CHECK(type IN ('sale','purchase','cash','sale_return','purchase_return')),
    total REAL NOT NULL,
    discount REAL DEFAULT 0.0,
    discount_percent REAL DEFAULT 0.0,
    bill_no TEXT,
    salesman TEXT,
    sale_mode TEXT CHECK(sale_mode IN ('DIRECT','RESERVED')) DEFAULT 'DIRECT',
    sale_status TEXT CHECK(sale_status IN ('RESERVED','COMPLETED')) DEFAULT 'COMPLETED',
    release_date TEXT,
    transaction_date TEXT,
    due_date TEXT,
    invoice_discount REAL DEFAULT 0.0,
    edit_locked INTEGER DEFAULT 0,
    is_return INTEGER DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 15. TRANSACTION ITEMS
CREATE TABLE IF NOT EXISTS transaction_items (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
    batch_id INTEGER,
    batch_uuid TEXT,
    quantity REAL NOT NULL,
    base_quantity REAL NOT NULL,
    sale_unit TEXT,
    base_unit TEXT,
    price REAL NOT NULL,
    cost_rate REAL DEFAULT 0.0,
    unit_length REAL DEFAULT 1.0,
    weight_per_unit REAL DEFAULT 1.0,
    is_return INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 16. TRANSACTION CHARGES
CREATE TABLE IF NOT EXISTS transaction_charges (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    business_id INTEGER,
    business_uuid TEXT,
    charge_type TEXT NOT NULL,
    amount REAL NOT NULL,
    borne_by TEXT DEFAULT 'company',
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 17. STOCK TRANSACTIONS (AUDIT TRAIL)
CREATE TABLE IF NOT EXISTS stock_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    quantity REAL NOT NULL,
    type TEXT CHECK(type IN ('IN','OUT','RESERVE','RELEASE','CANCEL_RESERVE')) NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 18. PAYMENT DETAILS
CREATE TABLE IF NOT EXISTS payment_details (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    payment_type TEXT,
    bank_name TEXT,
    account TEXT,
    transaction_ref TEXT,
    payment_date TEXT,
    paid_amount REAL DEFAULT 0.0,
    payment_method TEXT,
    source TEXT DEFAULT 'bill',
    voucher_id TEXT,
    edit_locked INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 19. CASH ENTRIES
CREATE TABLE IF NOT EXISTS cash_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    payment_detail_id INTEGER,
    payment_detail_uuid TEXT,
    type TEXT CHECK(type IN ('in','out')) NOT NULL,
    amount REAL NOT NULL,
    source TEXT DEFAULT 'bill',
    voucher_id TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 20. CASH LEDGER
CREATE TABLE IF NOT EXISTS cash_ledger (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    type TEXT CHECK(type IN ('IN','OUT')) NOT NULL,
    source TEXT NOT NULL,
    ref_id INTEGER,
    ref_uuid TEXT,
    amount REAL NOT NULL,
    date TEXT NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 21. ACCOUNTS (CHART OF ACCOUNTS)
CREATE TABLE IF NOT EXISTS accounts (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    type TEXT CHECK(type IN ('asset','liability','income','expense','equity')),
    ref_type TEXT,
    ref_id INTEGER,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 22. JOURNAL ENTRIES
CREATE TABLE IF NOT EXISTS journal_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    date TEXT NOT NULL,
    description TEXT,
    source TEXT,
    source_id INTEGER,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 23. JOURNAL LINES
CREATE TABLE IF NOT EXISTS journal_lines (
    uuid TEXT PRIMARY KEY,
    journal_entry_id INTEGER,
    journal_entry_uuid TEXT,
    account_id INTEGER,
    account_uuid TEXT,
    debit REAL DEFAULT 0.0,
    credit REAL DEFAULT 0.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 24. EXPENSES
CREATE TABLE IF NOT EXISTS expenses (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    title TEXT NOT NULL,
    category TEXT NOT NULL,
    amount REAL NOT NULL,
    expense_date TEXT NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 25. DIRECT SALES
CREATE TABLE IF NOT EXISTS direct_sales (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    supplier_id INTEGER,
    supplier_uuid TEXT,
    customer_id INTEGER,
    customer_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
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

-- 26. BANK ACCOUNTS
CREATE TABLE IF NOT EXISTS bank_accounts (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    bank_name TEXT NOT NULL,
    account_title TEXT NOT NULL,
    account_number TEXT NOT NULL,
    balance REAL NOT NULL DEFAULT 0.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 27. BANK TRANSACTIONS
CREATE TABLE IF NOT EXISTS bank_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    account_id INTEGER,
    account_uuid TEXT,
    type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL')),
    amount REAL NOT NULL,
    transaction_date TEXT NOT NULL,
    description TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 28. DEVICES
CREATE TABLE IF NOT EXISTS devices (
    uuid TEXT PRIMARY KEY,
    device_id TEXT,
    device_type TEXT,
    last_seen_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 29. QARZA PERSONS (LOAN ACCOUNTS)
CREATE TABLE IF NOT EXISTS qarza_persons (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    type TEXT CHECK(type IN ('TAKEN', 'GIVEN', 'BOTH')) DEFAULT 'BOTH',
    notes TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 30. QARZA TRANSACTIONS (LOAN LEDGER ENTRIES)
CREATE TABLE IF NOT EXISTS qarza_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    person_id INTEGER,
    person_uuid TEXT,
    type TEXT CHECK(type IN ('TAKEN', 'TAKEN_RETURN', 'GIVEN', 'GIVEN_RETURN')),
    amount REAL NOT NULL,
    date TEXT NOT NULL,
    payment_method TEXT DEFAULT 'CASH',
    note TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 1B. ADD MISSING COLUMNS TO EXISTING TABLES
-- Upgrade columns for users
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS role TEXT CHECK(role IN ('SUPER_ADMIN', 'BRANCH_ADMIN', 'SALESMAN')) DEFAULT 'SALESMAN';
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS assigned_business_id INTEGER;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS assigned_business_uuid TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS is_blocked INTEGER DEFAULT 0;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS secret_password TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for businesses
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS user_id UUID;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.businesses ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for business_settings
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_prefix TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_footer TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS secret_password TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_template TEXT DEFAULT 'Standard';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS logo_path TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'PKR';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS tax_percentage REAL DEFAULT 0.0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS tax_enabled INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS show_custom_details INTEGER DEFAULT 1;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS date_format TEXT DEFAULT 'dd-MM-yyyy';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS salesmen_list TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for business_features
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS feature_name TEXT;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS enabled INTEGER DEFAULT 0;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.business_features ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for app_settings
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS id INTEGER;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS password TEXT;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS user_id UUID;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS last_sync_time TEXT;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for parties
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('customer','supplier'));
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS balance REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for products
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS unit TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS sale_price REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS cost_price REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS stock REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS reserved_qty REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS sub_unit TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS conversion_rate REAL DEFAULT 1.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_sub_unit_enabled INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_manufactured INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for product_custom_fields
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS type TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS is_required INTEGER DEFAULT 0;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS sort_order INTEGER DEFAULT 0;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.product_custom_fields ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for product_custom_values
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS field_id INTEGER;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS field_uuid TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS value TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.product_custom_values ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for product_units
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS unit_name TEXT;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS conversion_factor REAL;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS is_base_unit INTEGER DEFAULT 0;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for investors
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS balance REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.investors ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for investor_transactions
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS investor_id INTEGER;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS investor_uuid TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL','PROFIT','LOSS'));
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS transaction_date TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.investor_transactions ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for stock_batches
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS supplier_id INTEGER;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS supplier_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS investor_id BIGINT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS investor_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS container_no TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS vehicle_no TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS received_qty REAL;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS remaining_qty REAL;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS purchase_rate REAL;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS source_transaction_id INTEGER;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS source_transaction_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS received_at TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for transactions
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS party_id INTEGER;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS party_uuid TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('sale','purchase','cash','sale_return','purchase_return'));
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS total REAL;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS discount REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS discount_percent REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS bill_no TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS salesman TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS sale_mode TEXT CHECK(sale_mode IN ('DIRECT','RESERVED')) DEFAULT 'DIRECT';
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS sale_status TEXT CHECK(sale_status IN ('RESERVED','COMPLETED')) DEFAULT 'COMPLETED';
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS release_date TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS transaction_date TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS due_date TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS invoice_discount REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS edit_locked INTEGER DEFAULT 0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS is_return INTEGER DEFAULT 0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for transaction_items
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS transaction_id INTEGER;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS transaction_uuid TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS batch_id INTEGER;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS batch_uuid TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS quantity REAL;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS base_quantity REAL;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS sale_unit TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS base_unit TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS price REAL;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS cost_rate REAL DEFAULT 0.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS unit_length REAL DEFAULT 1.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS weight_per_unit REAL DEFAULT 1.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS is_return INTEGER DEFAULT 0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for transaction_charges
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS transaction_id INTEGER;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS transaction_uuid TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS charge_type TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS borne_by TEXT DEFAULT 'company';
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for stock_transactions
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS transaction_id INTEGER;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS transaction_uuid TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS quantity REAL;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('IN','OUT','RESERVE','RELEASE','CANCEL_RESERVE'));
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for payment_details
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS transaction_id INTEGER;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS transaction_uuid TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS payment_type TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS bank_name TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS account TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS transaction_ref TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS payment_date TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS paid_amount REAL DEFAULT 0.0;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS payment_method TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS source TEXT DEFAULT 'bill';
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS voucher_id TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS edit_locked INTEGER DEFAULT 0;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for cash_entries
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS transaction_id INTEGER;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS transaction_uuid TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS payment_detail_id INTEGER;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS payment_detail_uuid TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('in','out'));
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS source TEXT DEFAULT 'bill';
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS voucher_id TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for cash_ledger
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('IN','OUT'));
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS source TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS ref_id INTEGER;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS ref_uuid TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS date TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for accounts
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('asset','liability','income','expense','equity'));
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS ref_type TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS ref_id INTEGER;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.accounts ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for journal_entries
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS date TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS source TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS source_id INTEGER;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.journal_entries ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for journal_lines
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS journal_entry_id INTEGER;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS journal_entry_uuid TEXT;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS account_id INTEGER;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS account_uuid TEXT;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS debit REAL DEFAULT 0.0;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS credit REAL DEFAULT 0.0;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for expenses
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS title TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS category TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS expense_date TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for direct_sales
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS supplier_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS supplier_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS customer_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS customer_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS product_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS product_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS quantity INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS buy_price REAL;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS sale_price REAL;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS total_buy REAL;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS total_sale REAL;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS profit REAL;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for bank_accounts
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS bank_name TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS account_title TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS account_number TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS balance REAL NOT NULL DEFAULT 0.0;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.bank_accounts ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for bank_transactions
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS account_id INTEGER;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS account_uuid TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('DEPOSIT','WITHDRAWAL'));
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS transaction_date TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.bank_transactions ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for devices
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS device_id TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS device_type TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS last_seen_at TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for qarza_persons
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('TAKEN', 'GIVEN', 'BOTH')) DEFAULT 'BOTH';
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.qarza_persons ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- Upgrade columns for qarza_transactions
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS uuid TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS person_id INTEGER;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS person_uuid TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS type TEXT CHECK(type IN ('TAKEN', 'TAKEN_RETURN', 'GIVEN', 'GIVEN_RETURN'));
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS amount REAL;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS date TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS payment_method TEXT DEFAULT 'CASH';
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS updated_at TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS is_synced INTEGER DEFAULT 0;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS is_deleted INTEGER DEFAULT 0;

-- =======================================================================================
-- INDEXES FOR FAST PERFORMANCE & SYNC
-- =======================================================================================
CREATE INDEX IF NOT EXISTS idx_parties_business_uuid ON parties(business_uuid);
CREATE INDEX IF NOT EXISTS idx_products_business_uuid ON products(business_uuid);
CREATE INDEX IF NOT EXISTS idx_transactions_business_uuid ON transactions(business_uuid);
CREATE INDEX IF NOT EXISTS idx_transactions_party_uuid ON transactions(party_uuid);
CREATE INDEX IF NOT EXISTS idx_transaction_items_tx_uuid ON transaction_items(transaction_uuid);
CREATE INDEX IF NOT EXISTS idx_payment_details_tx_uuid ON payment_details(transaction_uuid);
CREATE INDEX IF NOT EXISTS idx_cash_entries_tx_uuid ON cash_entries(transaction_uuid);
CREATE INDEX IF NOT EXISTS idx_stock_batches_business_uuid ON stock_batches(business_uuid);
CREATE INDEX IF NOT EXISTS idx_journal_lines_entry_uuid ON journal_lines(journal_entry_uuid);
CREATE INDEX IF NOT EXISTS idx_expenses_business_uuid ON expenses(business_uuid);
CREATE INDEX IF NOT EXISTS idx_qarza_persons_business_uuid ON qarza_persons(business_uuid);
CREATE INDEX IF NOT EXISTS idx_qarza_transactions_business_uuid ON qarza_transactions(business_uuid);
CREATE INDEX IF NOT EXISTS idx_qarza_transactions_person_uuid ON qarza_transactions(person_uuid);

-- =======================================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- =======================================================================================
DO $$
DECLARE
    t text;
    tables text[] := ARRAY[
        'users', 'businesses', 'business_settings', 'business_features', 'app_settings',
        'parties', 'products', 'product_custom_fields', 'product_custom_values', 'product_units',
        'investors', 'investor_transactions', 'stock_batches', 'transactions', 'transaction_items',
        'transaction_charges', 'stock_transactions', 'payment_details', 'cash_entries', 'cash_ledger',
        'accounts', 'journal_entries', 'journal_lines', 'expenses', 'direct_sales',
        'bank_accounts', 'bank_transactions', 'devices', 'qarza_persons', 'qarza_transactions'
    ];
BEGIN
    FOREACH t IN ARRAY tables LOOP
        EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS "Auth access %I" ON %I;', t, t);
        EXECUTE format('CREATE POLICY "Auth access %I" ON %I FOR ALL USING (auth.role() = ''authenticated'');', t, t);
    END LOOP;
END $$;

-- =======================================================================================
-- RPC FUNCTIONS
-- =======================================================================================

-- 1. admin_create_staff_user
CREATE OR REPLACE FUNCTION public.admin_create_staff_user(
  p_email text,
  p_password text,
  p_name text,
  p_phone text,
  p_role text
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_user_id uuid;
  v_encrypted_pw text;
BEGIN
  p_email := LOWER(TRIM(p_email));
  v_encrypted_pw := extensions.crypt(p_password, extensions.gen_salt('bf', 10));

  SELECT id INTO v_user_id FROM auth.users WHERE LOWER(email) = p_email;
  
  IF v_user_id IS NOT NULL THEN
    UPDATE auth.users
    SET encrypted_password = v_encrypted_pw,
        raw_user_meta_data = jsonb_build_object('sub', v_user_id::text, 'name', p_name, 'phone', p_phone, 'role', p_role, 'email', p_email, 'email_verified', true),
        email_confirmed_at = COALESCE(email_confirmed_at, now()),
        phone = NULL,
        confirmation_token = '',
        recovery_token = '',
        email_change_token_new = '',
        email_change = '',
        phone_change = '',
        phone_change_token = '',
        reauthentication_token = '',
        updated_at = now()
    WHERE id = v_user_id;

    IF NOT EXISTS (SELECT 1 FROM auth.identities WHERE user_id = v_user_id) THEN
      INSERT INTO auth.identities (
        id,
        user_id,
        identity_data,
        provider,
        provider_id,
        last_sign_in_at,
        created_at,
        updated_at
      ) VALUES (
        gen_random_uuid(),
        v_user_id,
        jsonb_build_object('sub', v_user_id::text, 'email', p_email, 'email_verified', true, 'phone_verified', false),
        'email',
        v_user_id::text,
        now(),
        now(),
        now()
      );
    END IF;

    RETURN v_user_id::text;
  END IF;

  v_user_id := gen_random_uuid();

  INSERT INTO auth.users (
    id,
    instance_id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at,
    phone,
    confirmation_token,
    recovery_token,
    email_change_token_new,
    email_change,
    phone_change,
    phone_change_token,
    reauthentication_token,
    email_change_token_current,
    email_change_confirm_status,
    is_super_admin,
    is_sso_user,
    is_anonymous
  ) VALUES (
    v_user_id,
    '00000000-0000-0000-0000-000000000000'::uuid,
    'authenticated',
    'authenticated',
    p_email,
    v_encrypted_pw,
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object('sub', v_user_id::text, 'name', p_name, 'phone', p_phone, 'role', p_role, 'email', p_email, 'email_verified', true),
    now(),
    now(),
    NULL,
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    0,
    NULL,
    false,
    false
  );

  INSERT INTO auth.identities (
    id,
    user_id,
    identity_data,
    provider,
    provider_id,
    last_sign_in_at,
    created_at,
    updated_at
  ) VALUES (
    gen_random_uuid(),
    v_user_id,
    jsonb_build_object('sub', v_user_id::text, 'email', p_email, 'email_verified', false, 'phone_verified', false),
    'email',
    v_user_id::text,
    now(),
    now(),
    now()
  );

  RETURN v_user_id::text;
END;
$$;

-- 2. admin_update_user_password
CREATE OR REPLACE FUNCTION public.admin_update_user_password(target_user_uuid text, new_password text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_email text;
  v_name text;
  v_phone text;
  v_role text;
BEGIN
  BEGIN
    UPDATE auth.users
    SET encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf', 10)),
        email_confirmed_at = COALESCE(email_confirmed_at, now()),
        updated_at = now()
    WHERE id = target_user_uuid::uuid;

    IF FOUND THEN
      RETURN true;
    END IF;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;

  SELECT email, name, phone, role INTO v_email, v_name, v_phone, v_role 
  FROM public.users 
  WHERE uuid = target_user_uuid OR id::text = target_user_uuid;

  IF v_email IS NOT NULL AND v_email <> '' THEN
    PERFORM public.admin_create_staff_user(
      v_email, 
      new_password, 
      COALESCE(v_name, 'Staff'), 
      COALESCE(v_phone, ''), 
      COALESCE(v_role, 'SALESMAN')
    );
    RETURN true;
  END IF;

  RETURN false;
END;
$$;

-- 3. admin_delete_staff_user
CREATE OR REPLACE FUNCTION public.admin_delete_staff_user(target_user_uuid text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Delete from auth identities and users
  BEGIN
    DELETE FROM auth.identities WHERE user_id = target_user_uuid::uuid;
    DELETE FROM auth.users WHERE id = target_user_uuid::uuid;
  EXCEPTION WHEN OTHERS THEN
    NULL;
  END;

  -- Delete from public.users
  DELETE FROM public.users WHERE uuid = target_user_uuid;
  RETURN true;
END;
$$;

-- 4. check_has_super_admin
CREATE OR REPLACE FUNCTION public.check_has_super_admin()
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM public.users WHERE role = 'SUPER_ADMIN' AND is_deleted = 0
  );
END;
$$;

GRANT EXECUTE ON FUNCTION public.check_has_super_admin() TO anon, authenticated, service_role;
