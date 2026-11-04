import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

# Check all sale items in Oct 2026 for business 2
cur.execute('''
    SELECT 
        ti.id, t.bill_no, t.transaction_date, p.name, 
        ti.quantity, ti.base_quantity, ti.sale_unit, ti.base_unit,
        p.unit as prod_unit, p.sub_unit as prod_sub_unit, p.conversion_rate,
        ti.price, ti.cost_rate, p.cost_price, sb.purchase_rate
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE t.business_id = 2 AND t.type = 'sale' AND t.is_deleted = 0
    AND COALESCE(t.transaction_date, t.created_at) >= '2026-10-01'
    ORDER BY ti.id
''')
rows = cur.fetchall()
print(f"Total sale items: {len(rows)}")

problematic = []
for r in rows:
    # If sale_unit != base_unit (e.g. PCS vs CTN)
    cost = r['cost_rate'] or r['purchase_rate'] or r['cost_price'] or 0
    sale_amt = r['quantity'] * r['price']
    cogs_current = r['quantity'] * cost
    cogs_base = (r['base_quantity'] if r['base_quantity'] is not None else r['quantity']) * cost
    
    # Is cost per base unit or per sale unit?
    print(f"Bill {r['bill_no']} | {r['name']} | Qty: {r['quantity']} {r['sale_unit']} | BaseQty: {r['base_quantity']} {r['base_unit']} | Conv: {r['conversion_rate']} | Price: {r['price']} | StoredCost: {cost} | SaleVal: {sale_amt} | COGS(qty*cost): {cogs_current} | COGS(base_qty*cost): {cogs_base}")

conn.close()
