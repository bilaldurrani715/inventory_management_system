-- =======================================================================================
-- FIX MISSING SUPABASE COLUMNS & TABLES (SCHEMA REPAIR SCRIPT)
-- Run this in your Supabase SQL Editor:
-- https://supabase.com/dashboard/project/mjcgynxflwesvqnadgwq/sql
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

-- 5. PRODUCTS
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS conversion_rate REAL DEFAULT 1.0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS created_at TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_manufactured INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_sub_unit_enabled INTEGER DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS sub_unit TEXT;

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

-- 16. DEVICES
ALTER TABLE public.devices ADD COLUMN IF NOT EXISTS created_at TEXT;

-- 17. APP_SETTINGS
ALTER TABLE public.app_settings ADD COLUMN IF NOT EXISTS user_id UUID;

-- 18. APP_CONTROL (REMOTE KILL SWITCH TABLE)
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
CREATE POLICY "Allow public read app_control" ON public.app_control FOR SELECT USING (true);

DROP POLICY IF EXISTS "Allow admin manage app_control" ON public.app_control;
CREATE POLICY "Allow admin manage app_control" ON public.app_control FOR ALL USING (true) WITH CHECK (true);

-- 19. SALE CUSTOM FIELDS & TRANSACTION ITEM CUSTOM VALUES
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

ALTER TABLE public.sale_custom_fields ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Auth access sale_custom_fields" ON public.sale_custom_fields;
CREATE POLICY "Auth access sale_custom_fields" ON public.sale_custom_fields FOR ALL USING (auth.role() = 'authenticated');

ALTER TABLE public.transaction_item_custom_values ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Auth access transaction_item_custom_values" ON public.transaction_item_custom_values;
CREATE POLICY "Auth access transaction_item_custom_values" ON public.transaction_item_custom_values FOR ALL USING (auth.role() = 'authenticated');

-- 20. REFRESH SCHEMA CACHE
NOTIFY pgrst, 'reload schema';

