import sqlite3
from datetime import datetime

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()

now_iso = datetime.now().isoformat()

# 1. Update transaction_items row 224
cur.execute('''
    UPDATE transaction_items
    SET sale_unit = 'PCS',
        base_quantity = 0.5,
        is_synced = 0,
        updated_at = ?
    WHERE id = 224
''', (now_iso,))
print(f"Updated transaction_items 224: {cur.rowcount} row(s)")

# 2. Restore 4.5 cartons to stock_batch 88
cur.execute('''
    UPDATE stock_batches
    SET remaining_qty = ROUND(remaining_qty + 4.5, 4),
        is_synced = 0,
        updated_at = ?
    WHERE id = 88
''', (now_iso,))
print(f"Updated stock_batches 88: {cur.rowcount} row(s)")

# 3. Restore 4.5 cartons to product 28
cur.execute('''
    UPDATE products
    SET stock = ROUND(stock + 4.5, 4),
        is_synced = 0,
        updated_at = ?
    WHERE id = 28
''', (now_iso,))
print(f"Updated products 28: {cur.rowcount} row(s)")

conn.commit()

# Verify new dashboard stats
cur.execute('''
    SELECT ROUND(IFNULL(SUM(
        COALESCE(NULLIF(ti.base_quantity, 0), ti.quantity) * COALESCE(
          NULLIF(ti.cost_rate, 0),
          NULLIF(sb.purchase_rate, 0),
          NULLIF(p.cost_price, 0),
          (SELECT purchase_rate FROM stock_batches WHERE product_id = ti.product_id AND purchase_rate > 0 ORDER BY id DESC LIMIT 1),
          (SELECT price FROM transaction_items ti2 JOIN transactions t2 ON t2.id = ti2.transaction_id WHERE ti2.product_id = ti.product_id AND t2.type = 'purchase' AND ti2.price > 0 ORDER BY ti2.id DESC LIMIT 1),
          0
        )
      ), 0), 4) as cogs
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE t.type = 'sale' AND t.is_deleted = 0 AND ti.is_deleted = 0 AND t.business_id = 2
    AND LOWER(COALESCE(t.bill_no, '')) NOT LIKE '%opening%'
    AND COALESCE(t.transaction_date, t.created_at) >= '2026-10-01'
''')
cogs = cur.fetchone()[0]

cur.execute('''
    SELECT ROUND(IFNULL(SUM(total), 0), 4) as total 
    FROM transactions 
    WHERE type = 'sale' AND is_deleted = 0 AND business_id = 2 
    AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'
    AND COALESCE(transaction_date, created_at) >= '2026-10-01'
''')
sales = cur.fetchone()[0]

gross_profit = sales - cogs
print("\n=== RECALCULATED DASHBOARD VALUES ===")
print(f"Total Sales:  Rs {sales:,.2f}")
print(f"Total COGS:   Rs {cogs:,.2f}")
print(f"Gross Profit: Rs {gross_profit:,.2f}")

conn.close()
