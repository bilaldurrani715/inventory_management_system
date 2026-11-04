import sqlite3
from datetime import datetime

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

business_id = 2
now = datetime.now()
start = datetime(now.year, now.month, 1).isoformat()
end = datetime(now.year, now.month, now.day, 23, 59, 59).isoformat()

print(f"=== AUDIT FOR BUSINESS_ID = {business_id} ===")
print(f"Date filter: {start} to {end}\n")

# 1. Transactions overview
cur.execute('''
    SELECT type, count(*) as cnt, SUM(total) as sum_total
    FROM transactions
    WHERE business_id = ? AND is_deleted = 0
    AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'
    AND COALESCE(transaction_date, created_at) >= ? AND COALESCE(transaction_date, created_at) <= ?
    GROUP BY type
''', (business_id, start, end))
print("Transactions in this period:")
for r in cur.fetchall():
    print(f"  Type: {r['type']} | Count: {r['cnt']} | Sum Total: {r['sum_total']}")

# 2. Sales details
cur.execute('''
    SELECT id, bill_no, total, discount, transaction_date, created_at
    FROM transactions
    WHERE business_id = ? AND type = 'sale' AND is_deleted = 0
    AND LOWER(COALESCE(bill_no, '')) NOT LIKE '%opening%'
    AND COALESCE(transaction_date, created_at) >= ? AND COALESCE(transaction_date, created_at) <= ?
    ORDER BY id
''', (business_id, start, end))
sales = cur.fetchall()
print(f"\nTotal Sales Bills: {len(sales)}")

# 3. Sale Items & COGS Breakdown
cur.execute('''
    SELECT 
        ti.id as item_id,
        t.id as tx_id,
        t.bill_no,
        t.transaction_date,
        p.id as product_id,
        p.name as product_name,
        p.cost_price as p_cost_price,
        p.sale_price as p_sale_price,
        p.unit,
        p.sub_unit,
        p.conversion_rate,
        ti.quantity,
        ti.base_quantity,
        ti.sale_unit,
        ti.base_unit,
        ti.price,
        ti.cost_rate,
        ti.batch_id,
        sb.purchase_rate as sb_purchase_rate,
        COALESCE(
          NULLIF(ti.cost_rate, 0),
          NULLIF(sb.purchase_rate, 0),
          NULLIF(p.cost_price, 0),
          (SELECT purchase_rate FROM stock_batches WHERE product_id = ti.product_id AND purchase_rate > 0 ORDER BY id DESC LIMIT 1),
          (SELECT price FROM transaction_items ti2 JOIN transactions t2 ON t2.id = ti2.transaction_id WHERE ti2.product_id = ti.product_id AND t2.type = 'purchase' AND ti2.price > 0 ORDER BY ti2.id DESC LIMIT 1),
          0
        ) as resolved_cost_rate,
        ti.quantity * COALESCE(
          NULLIF(ti.cost_rate, 0),
          NULLIF(sb.purchase_rate, 0),
          NULLIF(p.cost_price, 0),
          (SELECT purchase_rate FROM stock_batches WHERE product_id = ti.product_id AND purchase_rate > 0 ORDER BY id DESC LIMIT 1),
          (SELECT price FROM transaction_items ti2 JOIN transactions t2 ON t2.id = ti2.transaction_id WHERE ti2.product_id = ti.product_id AND t2.type = 'purchase' AND ti2.price > 0 ORDER BY ti2.id DESC LIMIT 1),
          0
        ) as item_cogs,
        (ti.quantity * ti.price) as item_sale_total
    FROM transaction_items ti
    JOIN transactions t ON t.id = ti.transaction_id
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE t.type = 'sale' AND t.is_deleted = 0 AND ti.is_deleted = 0 AND t.business_id = ?
    AND COALESCE(t.transaction_date, t.created_at) >= ? AND COALESCE(t.transaction_date, t.created_at) <= ?
    ORDER BY ti.id
''', (business_id, start, end))
items = cur.fetchall()

total_sales_val = sum(s['total'] for s in sales)
total_items_val = sum(it['item_sale_total'] for it in items)
total_cogs_val = sum(it['item_cogs'] for it in items)

print(f"\nItem Count: {len(items)}")
print(f"Total Sales from Transactions table: {total_sales_val}")
print(f"Total Sales from Items (qty*price):  {total_items_val}")
print(f"Total COGS calculated:               {total_cogs_val}")
print(f"Gross Profit = Sales - COGS:         {total_sales_val - total_cogs_val}")

negative_items = []
for it in items:
    profit = it['item_sale_total'] - it['item_cogs']
    if profit < 0:
        negative_items.append(it)

print(f"\n=== NEGATIVE PROFIT ITEMS ({len(negative_items)} out of {len(items)}) ===")
for it in negative_items:
    profit = it['item_sale_total'] - it['item_cogs']
    print(f"Tx #{it['tx_id']} (Bill {it['bill_no']}) | Item #{it['item_id']}: {it['product_name']}")
    print(f"   Qty: {it['quantity']} ({it['sale_unit']}) | BaseQty: {it['base_quantity']} ({it['base_unit']}) | ConvRate: {it['conversion_rate']}")
    print(f"   Sale Price: {it['price']} | Total Sale: {it['item_sale_total']}")
    print(f"   Resolved Cost: {it['resolved_cost_rate']} | Total COGS: {it['item_cogs']} | Loss: {profit}")
    print(f"   Details: ti.cost_rate={it['cost_rate']}, sb.purchase_rate={it['sb_purchase_rate']}, p.cost_price={it['p_cost_price']}")
    print("-" * 60)

# Check all products for this business
print("\n=== ALL PRODUCTS IN BUSINESS 2 ===")
cur.execute('''
    SELECT id, name, unit, sub_unit, conversion_rate, cost_price, sale_price, stock
    FROM products
    WHERE business_id = ? AND is_deleted = 0
''', (business_id,))
for p in cur.fetchall():
    print(f"P#{p['id']} {p['name']} | Unit: {p['unit']} | Sub: {p['sub_unit']} | Conv: {p['conversion_rate']} | Cost: {p['cost_price']} | Sale: {p['sale_price']} | Stock: {p['stock']}")

conn.close()
