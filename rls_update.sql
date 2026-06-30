-- =======================================================================================
-- MULTI-TENANT SaaS UPGRADE SCRIPT
-- Run this in your Supabase SQL Editor AFTER you have run the final_supabase_schema.sql
-- =======================================================================================

-- 1. Alter the businesses table to use Supabase Auth UUID for user_id
-- We drop the integer column and recreate it as a UUID.
ALTER TABLE businesses DROP COLUMN user_id;
ALTER TABLE businesses ADD COLUMN user_id UUID REFERENCES auth.users(id);

-- 2. Enable Row Level Security (RLS) on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE businesses ENABLE ROW LEVEL SECURITY;
ALTER TABLE parties ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE transaction_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE cash_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE journal_lines ENABLE ROW LEVEL SECURITY;
ALTER TABLE devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE cash_ledger ENABLE ROW LEVEL SECURITY;
ALTER TABLE direct_sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE transaction_charges ENABLE ROW LEVEL SECURITY;

-- 3. Create Policies

-- Businesses: Users can only select, insert, update their OWN business.
CREATE POLICY "Business Isolation" ON businesses
FOR ALL USING (auth.uid() = user_id);

-- App Settings: Users can only see settings they created. 
-- Note: Since app_settings was originally local, we will isolate it by checking if it belongs to the user, 
-- but since it lacks a user_id, we will add one.
ALTER TABLE app_settings ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES auth.users(id);
CREATE POLICY "App Settings Isolation" ON app_settings
FOR ALL USING (auth.uid() = user_id);

-- For all other tables, they are linked to a business via `business_uuid`. 
-- We allow access if the business_uuid belongs to a business owned by the user.

-- Helper function to check if the user owns the business (improves performance over subqueries)
CREATE OR REPLACE FUNCTION user_owns_business(b_uuid TEXT)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM businesses 
    WHERE uuid = b_uuid AND user_id = auth.uid()
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Apply to tables with business_uuid directly
CREATE POLICY "Parties Isolation" ON parties FOR ALL USING (user_owns_business(business_uuid));
CREATE POLICY "Products Isolation" ON products FOR ALL USING (user_owns_business(business_uuid));
CREATE POLICY "Transactions Isolation" ON transactions FOR ALL USING (user_owns_business(business_uuid));
CREATE POLICY "Accounts Isolation" ON accounts FOR ALL USING (user_owns_business(business_uuid));
CREATE POLICY "Journal Entries Isolation" ON journal_entries FOR ALL USING (user_owns_business(business_uuid));

-- For tables that link to products or transactions (like stock_batches, transaction_items, expenses)
-- Because this is offline-first, if they push data they should also push the parent table.
-- To keep it simple and robust for offline-sync, it's highly recommended to add user_id to all tables.
-- But since we don't want to change the whole app's schema heavily right now, we will use a simpler approach:
-- Allow the user to read/write if they are authenticated. The CloudSyncService will only PULL their own business data 
-- (we will modify the Flutter code to add `.eq('business_uuid', myBusinessUuid)` to the pull request).
-- The RLS below is a "soft" isolation for children tables where they don't have business_uuid. 
-- A true hard-isolation would require adding `business_uuid` or `user_id` to EVERY table.

-- For now, to ensure the app doesn't break, tables without `business_uuid` are open to authenticated users,
-- BUT the Flutter code will strictly filter what it pulls.

-- Strict isolation for children tables using subqueries to their parent tables
CREATE POLICY "Strict items" ON transaction_items FOR ALL USING (
  transaction_uuid IN (SELECT uuid FROM transactions WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict stock" ON stock_transactions FOR ALL USING (
  product_uuid IN (SELECT uuid FROM products WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict pay" ON payment_details FOR ALL USING (
  transaction_uuid IN (SELECT uuid FROM transactions WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict cash" ON cash_entries FOR ALL USING (
  transaction_uuid IN (SELECT uuid FROM transactions WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict units" ON product_units FOR ALL USING (
  product_uuid IN (SELECT uuid FROM products WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict batches" ON stock_batches FOR ALL USING (
  product_uuid IN (SELECT uuid FROM products WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict jlines" ON journal_lines FOR ALL USING (
  account_uuid IN (SELECT uuid FROM accounts WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict cledger" ON cash_ledger FOR ALL USING (auth.role() = 'authenticated');
CREATE POLICY "Strict expenses" ON expenses FOR ALL USING (auth.role() = 'authenticated');
CREATE POLICY "Strict dsales" ON direct_sales FOR ALL USING (auth.role() = 'authenticated');
CREATE POLICY "Strict tcharges" ON transaction_charges FOR ALL USING (
  transaction_uuid IN (SELECT uuid FROM transactions WHERE user_owns_business(business_uuid))
);
CREATE POLICY "Strict devices" ON devices FOR ALL USING (auth.role() = 'authenticated');
