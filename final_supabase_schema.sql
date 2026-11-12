-- =======================================================================================
-- FINAL COMPLETE SUPABASE SCHEMA (33 TABLES)
-- Perfectly aligned with local SQLite database schema and CloudSyncService.
-- =======================================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. USERS
CREATE TABLE IF NOT EXISTS public.users (
    uuid TEXT PRIMARY KEY,
    name TEXT,
    phone TEXT,
    email TEXT,
    role TEXT DEFAULT 'SALESMAN'::text,
    assigned_business_id INTEGER,
    assigned_business_uuid TEXT,
    is_blocked INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    secret_password TEXT
);

-- 2. BUSINESSES
CREATE TABLE IF NOT EXISTS public.businesses (
    uuid TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    user_id UUID,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 3. BUSINESS_SETTINGS
CREATE TABLE IF NOT EXISTS public.business_settings (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    invoice_prefix TEXT,
    phone TEXT,
    address TEXT,
    invoice_footer TEXT,
    secret_password TEXT,
    invoice_template TEXT DEFAULT 'Standard'::text,
    logo_path TEXT,
    currency TEXT DEFAULT 'PKR'::text,
    tax_percentage REAL DEFAULT 0.0,
    tax_enabled INTEGER DEFAULT 0,
    show_custom_details INTEGER DEFAULT 1,
    date_format TEXT DEFAULT 'dd-MM-yyyy'::text,
    salesmen_list TEXT,
    business_type TEXT DEFAULT 'GENERAL'::text,
    ask_customer_father_name INTEGER DEFAULT 0,
    ask_customer_cnic INTEGER DEFAULT 0,
    enable_imei_serial INTEGER DEFAULT 0,
    print_imei_on_invoice INTEGER DEFAULT 1,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 4. BUSINESS_FEATURES
CREATE TABLE IF NOT EXISTS public.business_features (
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

-- 5. APP_SETTINGS
CREATE TABLE IF NOT EXISTS public.app_settings (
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

-- 6. PARTIES
CREATE TABLE IF NOT EXISTS public.parties (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    type TEXT,
    balance REAL NOT NULL DEFAULT 0.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 7. INVESTORS
CREATE TABLE IF NOT EXISTS public.investors (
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

-- 8. PRODUCTS
CREATE TABLE IF NOT EXISTS public.products (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    unit TEXT NOT NULL,
    sale_price REAL NOT NULL DEFAULT 0.0,
    cost_price REAL NOT NULL DEFAULT 0.0,
    retail_price REAL DEFAULT 0.0,
    barcode TEXT,
    wholesale_min_qty REAL DEFAULT 1.0,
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

-- 9. PRODUCT_CUSTOM_FIELDS
CREATE TABLE IF NOT EXISTS public.product_custom_fields (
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

-- 10. PRODUCT_CUSTOM_VALUES
CREATE TABLE IF NOT EXISTS public.product_custom_values (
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

-- 11. PRODUCT_UNITS
CREATE TABLE IF NOT EXISTS public.product_units (
    uuid TEXT PRIMARY KEY,
    product_id INTEGER,
    product_uuid TEXT,
    unit_name TEXT,
    conversion_factor REAL NOT NULL,
    is_base_unit INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    base_unit TEXT,
    sale_unit TEXT
);

-- 12. PRODUCT_MATERIALS
CREATE TABLE IF NOT EXISTS public.product_materials (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    parent_product_id INTEGER,
    parent_product_uuid TEXT,
    material_product_id INTEGER,
    material_product_uuid TEXT,
    quantity_per_unit REAL DEFAULT 1.0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 13. ACCOUNTS
CREATE TABLE IF NOT EXISTS public.accounts (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    type TEXT,
    ref_type TEXT,
    ref_id INTEGER,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 14. TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    party_id INTEGER,
    party_uuid TEXT,
    type TEXT,
    total REAL NOT NULL,
    bill_no TEXT,
    sale_mode TEXT DEFAULT 'DIRECT'::text,
    sale_status TEXT DEFAULT 'COMPLETED'::text,
    release_date TEXT,
    transaction_date TEXT,
    due_date TEXT,
    invoice_discount REAL DEFAULT 0.0,
    is_return INTEGER DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    discount REAL DEFAULT 0.0,
    discount_percent REAL DEFAULT 0.0,
    edit_locked INTEGER DEFAULT 0,
    salesman TEXT,
    sale_channel TEXT DEFAULT 'WHOLESALE'::text,
    vehicle_no TEXT
);

-- 15. STOCK_BATCHES
CREATE TABLE IF NOT EXISTS public.stock_batches (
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
    received_qty REAL NOT NULL,
    remaining_qty REAL NOT NULL,
    purchase_rate REAL NOT NULL,
    source_transaction_id INTEGER,
    source_transaction_uuid TEXT,
    received_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    vehicle_no TEXT
);

-- 16. STOCK_ADJUSTMENTS
CREATE TABLE IF NOT EXISTS public.stock_adjustments (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
    action_type TEXT NOT NULL,
    previous_stock REAL NOT NULL,
    new_stock REAL NOT NULL,
    difference_qty REAL NOT NULL,
    reason TEXT,
    batches_snapshot TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 17. TRANSACTION_ITEMS
CREATE TABLE IF NOT EXISTS public.transaction_items (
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
    is_deleted INTEGER DEFAULT 0,
    discount_type TEXT,
    discount_value REAL DEFAULT 0.0,
    discount REAL DEFAULT 0.0
);

-- 18. STOCK_TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.stock_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    product_id INTEGER,
    product_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    quantity REAL NOT NULL,
    type TEXT NOT NULL,
    note TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 19. PAYMENT_DETAILS
CREATE TABLE IF NOT EXISTS public.payment_details (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    paid_amount REAL,
    payment_method TEXT,
    transaction_ref TEXT,
    payment_date TEXT,
    source TEXT DEFAULT 'bill'::text,
    voucher_id TEXT,
    edit_locked INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    account TEXT,
    bank_name TEXT,
    note TEXT,
    payment_type TEXT
);

-- 20. CASH_ENTRIES
CREATE TABLE IF NOT EXISTS public.cash_entries (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    payment_detail_id INTEGER,
    payment_detail_uuid TEXT,
    type TEXT NOT NULL,
    amount REAL NOT NULL,
    source TEXT DEFAULT 'bill'::text,
    voucher_id TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    note TEXT
);

-- 21. CASH_LEDGER
CREATE TABLE IF NOT EXISTS public.cash_ledger (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    type TEXT NOT NULL,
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

-- 22. JOURNAL_ENTRIES
CREATE TABLE IF NOT EXISTS public.journal_entries (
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

-- 23. JOURNAL_LINES
CREATE TABLE IF NOT EXISTS public.journal_lines (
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
CREATE TABLE IF NOT EXISTS public.expenses (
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

-- 25. INVESTOR_TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.investor_transactions (
    uuid TEXT PRIMARY KEY,
    investor_id INTEGER,
    investor_uuid TEXT,
    type TEXT,
    amount REAL NOT NULL,
    transaction_date TEXT NOT NULL,
    note TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 26. BANK_ACCOUNTS
CREATE TABLE IF NOT EXISTS public.bank_accounts (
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

-- 27. BANK_TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.bank_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    account_id INTEGER,
    account_uuid TEXT,
    type TEXT,
    amount REAL NOT NULL,
    transaction_date TEXT NOT NULL,
    description TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    note TEXT
);

-- 28. DIRECT_SALES
CREATE TABLE IF NOT EXISTS public.direct_sales (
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
    is_deleted INTEGER DEFAULT 0,
    account_number TEXT,
    bank_account_id INTEGER,
    bank_account_uuid TEXT,
    bank_name TEXT,
    note TEXT,
    payment_type TEXT,
    transaction_ref TEXT
);

-- 29. TRANSACTION_CHARGES
CREATE TABLE IF NOT EXISTS public.transaction_charges (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    business_id INTEGER,
    business_uuid TEXT,
    charge_type TEXT NOT NULL,
    amount REAL NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    borne_by TEXT DEFAULT 'company'::text
);

-- 30. QARZA_PERSONS
CREATE TABLE IF NOT EXISTS public.qarza_persons (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    phone TEXT,
    address TEXT,
    type TEXT DEFAULT 'BOTH'::text,
    notes TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 31. QARZA_TRANSACTIONS
CREATE TABLE IF NOT EXISTS public.qarza_transactions (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    person_id INTEGER,
    person_uuid TEXT,
    type TEXT,
    amount REAL NOT NULL,
    date TEXT NOT NULL,
    payment_method TEXT DEFAULT 'CASH'::text,
    note TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0,
    payment_type TEXT DEFAULT 'cash'::text,
    bank_account_id INTEGER,
    bank_account_uuid TEXT,
    bank_name TEXT,
    account_number TEXT,
    transaction_ref TEXT
);

-- 32. DEVICES
CREATE TABLE IF NOT EXISTS public.devices (
    uuid TEXT PRIMARY KEY,
    device_id TEXT,
    device_type TEXT,
    last_seen_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- =======================================================================================
-- ROW LEVEL SECURITY & POLICIES
-- =======================================================================================
DO $$
DECLARE
    t text;
    tables text[] := ARRAY[
        'users',
        'businesses',
        'business_settings',
        'business_features',
        'app_settings',
        'parties',
        'investors',
        'products',
        'product_custom_fields',
        'product_custom_values',
        'product_units',
        'product_materials',
        'accounts',
        'transactions',
        'stock_batches',
        'stock_adjustments',
        'transaction_items',
        'stock_transactions',
        'payment_details',
        'cash_entries',
        'cash_ledger',
        'journal_entries',
        'journal_lines',
        'expenses',
        'investor_transactions',
        'bank_accounts',
        'bank_transactions',
        'direct_sales',
        'transaction_charges',
        'qarza_persons',
        'qarza_transactions',
        'devices'
    ];
BEGIN
    FOREACH t IN ARRAY tables LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY;', t);
        EXECUTE format('DROP POLICY IF EXISTS "Auth access %I" ON public.%I;', t, t);
        EXECUTE format('CREATE POLICY "Auth access %I" ON public.%I FOR ALL USING (auth.role() = ''authenticated'');', t, t);
    END LOOP;
END $$;

-- =======================================================================================
-- RPC FUNCTIONS
-- =======================================================================================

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

CREATE OR REPLACE FUNCTION public.delete_staff_account(target_user_uuid text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_role text;
BEGIN
  -- Verify caller is SUPER_ADMIN
  SELECT role INTO v_role FROM public.users WHERE uuid = auth.uid()::text AND is_deleted = 0;
  IF v_role != 'SUPER_ADMIN' THEN
    RAISE EXCEPTION 'Only SUPER_ADMIN can delete accounts';
  END IF;

  -- Delete from auth.users (if exists)
  BEGIN
    DELETE FROM auth.users WHERE id = target_user_uuid::uuid;
  EXCEPTION WHEN OTHERS THEN
    -- auth user might already be removed
  END;

  -- Delete from public.users
  DELETE FROM public.users WHERE uuid = target_user_uuid;
  RETURN true;
END;
$$;

GRANT EXECUTE ON FUNCTION public.delete_staff_account(text) TO authenticated, service_role;


-- =======================================================================================
-- 33. APP_CONTROL (REMOTE KILL SWITCH / CLIENT TEST ACCESS CONTROL)
-- =======================================================================================
CREATE TABLE IF NOT EXISTS public.app_control (
    id INTEGER PRIMARY KEY DEFAULT 1,
    is_active BOOLEAN NOT NULL DEFAULT true,
    message TEXT DEFAULT 'This application has been suspended. Please contact the administrator to restore access.',
    contact_number TEXT DEFAULT '+92 300 0000000',
    contact_name TEXT DEFAULT 'Administrator',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

INSERT INTO public.app_control (id, is_active, message, contact_number, contact_name)
VALUES (1, true, 'This application has been suspended. Please contact the administrator to restore access.', '+92 300 0000000', 'Administrator')
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.app_control ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read app_control" ON public.app_control;
CREATE POLICY "Allow public read app_control" ON public.app_control
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Allow admin manage app_control" ON public.app_control;
CREATE POLICY "Allow admin manage app_control" ON public.app_control
    FOR ALL USING (true) WITH CHECK (true);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
        AND schemaname = 'public' 
        AND tablename = 'app_control'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.app_control;
    END IF;
END $$;


-- =======================================================================================
-- COLUMN ADDITIONS / REPAIRS FOR EXISTING TABLES (MIGRATIONS)
-- =======================================================================================
-- =======================================================================================
-- FIX MISSING SUPABASE COLUMNS & TABLES (SCHEMA REPAIR SCRIPT)
-- Run this in your Supabase SQL Editor:
-- https://supabase.com/dashboard/project/hhmjgeckkcsqqmyudryq/sql
-- =======================================================================================
-- 1. TRANSACTIONS (Fixes PGRST204 'is_return' and other missing columns)
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS is_return INTEGER DEFAULT 0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS invoice_discount REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS discount REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS discount_percent REAL DEFAULT 0.0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS due_date TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS edit_locked INTEGER DEFAULT 0;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS salesman TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS vehicle_no TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS sale_channel TEXT DEFAULT 'WHOLESALE';

-- 2. TRANSACTION_ITEMS
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS is_return INTEGER DEFAULT 0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS cost_rate REAL DEFAULT 0.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS unit_length REAL DEFAULT 1.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS weight_per_unit REAL DEFAULT 1.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS discount_type TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS discount_value REAL DEFAULT 0.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS discount REAL DEFAULT 0.0;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS created_at TEXT;

-- 3. USERS
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS assigned_business_id INTEGER;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS assigned_business_uuid TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS email TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS is_blocked INTEGER DEFAULT 0;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS role TEXT DEFAULT 'SALESMAN';
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS secret_password TEXT;

-- 4. PARTIES
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS father_name TEXT;
ALTER TABLE public.parties ADD COLUMN IF NOT EXISTS cnic TEXT;

-- 5. PRODUCTS
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS conversion_rate REAL DEFAULT 1.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_manufactured INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_sub_unit_enabled INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS sub_unit TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS retail_price REAL DEFAULT 0.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS barcode TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS wholesale_min_qty REAL DEFAULT 1.0;

-- 6. PRODUCT_UNITS
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS is_base_unit INTEGER DEFAULT 0;
ALTER TABLE public.product_units ADD COLUMN IF NOT EXISTS unit_name TEXT;

-- 7. STOCK_BATCHES
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS investor_id BIGINT;
ALTER TABLE public.stock_batches ADD COLUMN IF NOT EXISTS vehicle_no TEXT;

-- 8. STOCK_TRANSACTIONS
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.stock_transactions ADD COLUMN IF NOT EXISTS note TEXT;

-- 9. PAYMENT_DETAILS
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS edit_locked INTEGER DEFAULT 0;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS paid_amount REAL;
ALTER TABLE public.payment_details ADD COLUMN IF NOT EXISTS payment_method TEXT;

-- 10. CASH_ENTRIES
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.cash_entries ADD COLUMN IF NOT EXISTS note TEXT;

-- 11. CASH_LEDGER
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.cash_ledger ADD COLUMN IF NOT EXISTS business_uuid TEXT;

-- 12. JOURNAL_LINES
ALTER TABLE public.journal_lines ADD COLUMN IF NOT EXISTS created_at TEXT;

-- 13. EXPENSES
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.expenses ADD COLUMN IF NOT EXISTS business_uuid TEXT;

-- 14. DIRECT_SALES
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS account_number TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS bank_account_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS bank_account_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS bank_name TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS business_uuid TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS note TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS payment_type TEXT;
ALTER TABLE public.direct_sales ADD COLUMN IF NOT EXISTS transaction_ref TEXT;

-- 15. TRANSACTION_CHARGES
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS borne_by TEXT DEFAULT 'company';
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS business_id INTEGER;
ALTER TABLE public.transaction_charges ADD COLUMN IF NOT EXISTS business_uuid TEXT;

-- 16. QARZA_TRANSACTIONS
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS account_number TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS bank_name TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS payment_type TEXT DEFAULT 'cash';
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS transaction_ref TEXT;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS bank_account_id INTEGER;
ALTER TABLE public.qarza_transactions ADD COLUMN IF NOT EXISTS bank_account_uuid TEXT;

-- 17. BUSINESS_SETTINGS
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_prefix TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS phone TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS address TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_footer TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS salesmen_list TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS secret_password TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS currency TEXT DEFAULT 'PKR';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS invoice_template TEXT DEFAULT 'Standard';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS tax_enabled INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS tax_percentage REAL DEFAULT 0.0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS show_custom_details INTEGER DEFAULT 1;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS business_type TEXT DEFAULT 'GENERAL';
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS ask_customer_father_name INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS ask_customer_cnic INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS enable_imei_serial INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS print_imei_on_invoice INTEGER DEFAULT 1;

-- 17b. TRANSACTION_ITEMS
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS serial_no TEXT;
ALTER TABLE public.transaction_items ADD COLUMN IF NOT EXISTS custom_attributes TEXT;

-- 17c. SALE_CUSTOM_FIELDS & VALUES
CREATE TABLE IF NOT EXISTS public.sale_custom_fields (
    uuid TEXT PRIMARY KEY,
    business_id INTEGER,
    business_uuid TEXT,
    name TEXT NOT NULL,
    type TEXT DEFAULT 'text',
    is_required INTEGER DEFAULT 0,
    sort_order INTEGER DEFAULT 0,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS public.transaction_item_custom_values (
    uuid TEXT PRIMARY KEY,
    transaction_id INTEGER,
    transaction_uuid TEXT,
    transaction_item_id INTEGER,
    transaction_item_uuid TEXT,
    field_id INTEGER,
    field_uuid TEXT,
    field_name TEXT,
    value TEXT,
    created_at TEXT,
    updated_at TEXT,
    is_synced INTEGER DEFAULT 0,
    is_deleted INTEGER DEFAULT 0
);

-- 18. DEVICES
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.transactions ADD COLUMN IF NOT EXISTS customer_details TEXT;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS business_type TEXT DEFAULT 'GENERAL'::text;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS ask_customer_father_name INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS ask_customer_cnic INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS enable_imei_serial INTEGER DEFAULT 0;
ALTER TABLE public.business_settings ADD COLUMN IF NOT EXISTS print_imei_on_invoice INTEGER DEFAULT 1;

-- 19. APP_SETTINGS
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS user_id UUID;

-- 20. APP_CONTROL (REMOTE KILL SWITCH TABLE)
ALTER TABLE public.app_control ENABLE ROW LEVEL SECURITY;

-- 21. REFRESH SCHEMA CACHE
NOTIFY pgrst, 'reload schema';
