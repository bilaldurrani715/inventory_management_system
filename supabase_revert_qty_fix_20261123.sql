-- ==============================================================================
-- ROLLBACK / REVERSAL SCRIPT FOR PRODUCT QUANTITY FIX (2026-11-23)
-- Project: Sufyan and Brothers (llhptiiijqvhusyjdvms)
-- ==============================================================================
-- 
-- HOW TO USE:
-- Option 1 (One-click function execution):
--   SELECT public.revert_qty_fix_20261123();
--
-- Option 2 (Run this SQL script directly in Supabase SQL Editor):
--   Executes below statements in an atomic transaction.
-- ==============================================================================

BEGIN;

-- 1. Remove the 3 return batches added for RET-374 during the fix
DELETE FROM public.stock_batches
WHERE uuid IN (
    'b1a0e101-729c-4901-b74a-738910100001',
    'b1a0e102-729c-4901-b74a-738910100002',
    'b1a0e103-729c-4901-b74a-738910100003'
);

-- 2. Restore products stock and timestamps from the backup snapshot table
UPDATE public.products p
SET 
    stock = b.stock,
    updated_at = NOW(),
    is_synced = 0
FROM public.qty_fix_backup_products_20261123 b
WHERE p.uuid = b.uuid
  AND (p.stock != b.stock OR p.uuid IN (
      '25fe2428-24cf-4444-b028-7d0fdfa1598f', -- COCOTEA POPCORN SALTED RS50
      '8c8abee7-f75e-472b-b07c-39563538d797', -- COCOTEA RING POPS RS50
      '910fc44c-2c21-4413-9db5-3316e21eb978'  -- COCOTEA SALTED PEANUTS RS100
  ));

-- 3. Restore any stock_batches from the backup snapshot table
UPDATE public.stock_batches sb
SET 
    remaining_qty = b.remaining_qty,
    received_qty = b.received_qty,
    updated_at = NOW(),
    is_synced = 0
FROM public.qty_fix_backup_batches_20261123 b
WHERE sb.uuid = b.uuid
  AND (sb.remaining_qty != b.remaining_qty OR sb.received_qty != b.received_qty);

COMMIT;

-- Verify rollback results
SELECT 
    p.uuid, 
    p.name, 
    p.stock as product_stock, 
    COALESCE(SUM(sb.remaining_qty), 0) as batch_sum
FROM public.products p
LEFT JOIN public.stock_batches sb ON sb.product_uuid = p.uuid AND (sb.is_deleted = 0 OR sb.is_deleted IS NULL)
WHERE p.uuid IN (
    '25fe2428-24cf-4444-b028-7d0fdfa1598f',
    '8c8abee7-f75e-472b-b07c-39563538d797',
    '910fc44c-2c21-4413-9db5-3316e21eb978'
)
GROUP BY p.uuid, p.name, p.stock
ORDER BY p.name;
