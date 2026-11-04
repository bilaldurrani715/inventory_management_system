import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

cur.execute('''
    SELECT 
        ti.id, t.bill_no, p.name, ti.sale_unit, ti.base_unit,
        ti.quantity, ti.base_quantity, ti.price, p.cost_price, p.sale_price,
        (ti.quantity * ti.price) as revenue,
        (COALESCE(NULLIF(ti.base_quantity, 0), ti.quantity) * p.cost_price) as correct_cogs
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    JOIN products p ON p.id = ti.product_id
    WHERE t.type = 'sale' AND t.is_deleted = 0 AND t.business_id = 2
    AND COALESCE(t.transaction_date, t.created_at) >= '2026-10-01'
''')
rows = cur.fetchall()
suspicious = []
for r in rows:
    cogs = r['correct_cogs']
    rev = r['revenue']
    if rev < cogs:
        suspicious.append(r)

print(f"Total sale items in Oct: {len(rows)}")
print(f"Items with revenue < correct_cogs: {len(suspicious)}")
for s in suspicious:
    loss = s['revenue'] - s['correct_cogs']
    print(f"Item #{s['id']} in Bill {s['bill_no']} | Prod: {s['name']} | Qty: {s['quantity']} {s['sale_unit']} | BaseQty: {s['base_quantity']} {s['base_unit']} | Price: {s['price']} | ProdCost: {s['cost_price']} | Rev: {s['revenue']} | COGS: {s['correct_cogs']} | Loss: {loss}")

conn.close()
