import json
import sqlite3
import re

# 1. Load parties
with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\cdc786be-2503-4d51-ae3e-7927e7e4f95d\.system_generated\steps\611\output.txt', 'r', encoding='utf-8') as f:
    raw = json.load(f)
parties_data = json.loads(re.search(r'\[\s*\{.*\}\s*\]', raw['result'], re.DOTALL).group(0))

# 2. Load stock_batches
with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\cdc786be-2503-4d51-ae3e-7927e7e4f95d\.system_generated\steps\613\output.txt', 'r', encoding='utf-8') as f:
    raw = json.load(f)
batches_data = json.loads(re.search(r'\[\s*\{.*\}\s*\]', raw['result'], re.DOTALL).group(0))

# 3. Products
products_data = [
    {"uuid":"703c507f-2c2c-4bc5-98e1-2b3415f83a13","stock":0},
    {"uuid":"cd19bf0c-8d68-4c7f-a32c-8770db662e0e","stock":-1},
    {"uuid":"6576443a-15e7-405e-8533-162417d38dd1","stock":33},
    {"uuid":"b39e850c-d8df-499d-8b93-e856661e0e3c","stock":20},
    {"uuid":"71639a3f-0ea7-4578-bdf0-eb7859edd17d","stock":13},
    {"uuid":"8b035ade-94d4-48a3-b20c-90c41b61b1cc","stock":15},
    {"uuid":"994f9fe1-0721-4423-85c4-a9c66573b86a","stock":17},
    {"uuid":"4bd85f1d-0daf-48fa-a605-e0cbd6b60cd3","stock":3},
    {"uuid":"fa795f18-80bc-4e81-ae88-80f611e4ebbd","stock":13},
    {"uuid":"57add0ea-955d-4d98-be58-f33bd86a8114","stock":6},
    {"uuid":"4a0a9b4b-4d27-4ad7-9556-32107a24111c","stock":9},
    {"uuid":"e2897faa-8b1e-4eb6-91e6-5da21da9b091","stock":0},
    {"uuid":"20f2feef-a2a0-4057-86dd-edd08849c630","stock":0},
    {"uuid":"effc8705-2469-4217-aa99-ccc31067f076","stock":15}
]

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()

# Update parties
updated_parties = 0
for p in parties_data:
    uuid = p['uuid']
    balance = p['balance']
    cur.execute("UPDATE parties SET balance = ?, is_synced = 1 WHERE uuid = ?", (balance, uuid))
    if cur.rowcount > 0:
        updated_parties += 1

print(f"Updated {updated_parties} parties with their Supabase balances.")

# Update stock_batches
updated_batches = 0
for b in batches_data:
    uuid = b['uuid']
    rqty = b['remaining_qty']
    prate = b['purchase_rate']
    cur.execute("UPDATE stock_batches SET remaining_qty = ?, purchase_rate = ?, is_synced = 1 WHERE uuid = ?", (rqty, prate, uuid))
    if cur.rowcount > 0:
        updated_batches += 1

print(f"Updated {updated_batches} stock batches with their Supabase quantities.")

# Update products
updated_products = 0
for p in products_data:
    uuid = p['uuid']
    stock = p['stock']
    cur.execute("UPDATE products SET stock = ?, is_synced = 1 WHERE uuid = ?", (stock, uuid))
    if cur.rowcount > 0:
        updated_products += 1

print(f"Updated {updated_products} products with their Supabase stock levels.")

conn.commit()

# Verify the dashboard values
cur.execute('''
    SELECT 
        b.name,
        b.id,
        COALESCE(SUM(CASE WHEN p.balance > 0 THEN p.balance ELSE 0 END), 0) AS receivable,
        COALESCE(SUM(CASE WHEN p.balance < 0 THEN ABS(p.balance) ELSE 0 END), 0) AS payable
    FROM businesses b
    LEFT JOIN parties p ON p.business_id = b.id AND p.is_deleted = 0
    GROUP BY b.id, b.name
''')
for r in cur.fetchall():
    print(f"Business: {r[0]} (ID: {r[1]}) -> Receivable: Rs {r[2]:,.2f}, Payable: Rs {r[3]:,.2f}")

cur.execute('''
    SELECT 
        b.name,
        b.id,
        COALESCE(SUM(sb.remaining_qty * sb.purchase_rate), 0) AS stock_val,
        COUNT(DISTINCT pr.id) as product_count
    FROM businesses b
    LEFT JOIN stock_batches sb ON sb.business_id = b.id AND sb.is_deleted = 0
    LEFT JOIN products pr ON pr.business_id = b.id AND pr.is_deleted = 0
    GROUP BY b.id, b.name
''')
for r in cur.fetchall():
    print(f"Business: {r[0]} (ID: {r[1]}) -> Stock Value: Rs {r[2]:,.2f}, Products: {r[3]}")

conn.close()
