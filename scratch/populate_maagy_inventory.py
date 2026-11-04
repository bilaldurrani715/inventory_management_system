import json
import sqlite3
import re

# Load MAAGY batches from step 637
with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\cdc786be-2503-4d51-ae3e-7927e7e4f95d\.system_generated\steps\637\output.txt', 'r', encoding='utf-8') as f:
    raw = json.load(f)

maagy_batches = json.loads(re.search(r'\[\s*\{.*\}\s*\]', raw['result'], re.DOTALL).group(0))

# Group batches by product_uuid
products_map = {}
for b in maagy_batches:
    p_uuid = b['product_uuid']
    if p_uuid not in products_map:
        products_map[p_uuid] = {
            'product_uuid': p_uuid,
            'container_no': b['container_no'],
            'purchase_rate': b['purchase_rate'],
            'total_stock': 0.0,
            'batches': []
        }
    products_map[p_uuid]['total_stock'] += b['remaining_qty']
    products_map[p_uuid]['batches'].append(b)

print(f"Total unique products needed for MAAGY: {len(products_map)}")

# Connect to local SQLite
conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()

# Get supplier mapping in local sqlite
cur.execute("SELECT id, uuid FROM parties WHERE business_id = 1")
supplier_id_by_uuid = {r[1]: r[0] for r in cur.fetchall()}

# Create products in local SQLite
product_id_by_uuid = {}
idx = 1
for p_uuid, p_info in products_map.items():
    name = f"Container {p_info['container_no']} - Product {idx}"
    cur.execute("SELECT id FROM products WHERE uuid = ?", (p_uuid,))
    existing = cur.fetchone()
    if existing:
        prod_id = existing[0]
        cur.execute("UPDATE products SET stock = ?, is_synced = 1 WHERE id = ?", (p_info['total_stock'], prod_id))
    else:
        cur.execute("""
            INSERT INTO products (
                business_id, name, unit, sale_price, cost_price, stock, reserved_qty,
                conversion_rate, is_sub_unit_enabled, is_manufactured,
                updated_at, uuid, is_synced, is_deleted
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            1, name, 'CTN', p_info['purchase_rate'] * 1.05, p_info['purchase_rate'],
            p_info['total_stock'], 0.0, 1.0, 0, 0,
            '2026-10-15T11:30:01.730361',
            p_uuid, 1, 0
        ))
        prod_id = cur.lastrowid
    product_id_by_uuid[p_uuid] = prod_id
    idx += 1

print(f"Created/updated {len(product_id_by_uuid)} products in local SQLite.")

# Now insert the 35 stock_batches for MAAGY into local SQLite
inserted_batches = 0
for b in maagy_batches:
    p_uuid = b['product_uuid']
    b_uuid = b['uuid']
    prod_id = product_id_by_uuid[p_uuid]
    supp_id = supplier_id_by_uuid.get(b['supplier_uuid'], None)
    
    cur.execute("SELECT id FROM stock_batches WHERE uuid = ?", (b_uuid,))
    if not cur.fetchone():
        cur.execute("""
            INSERT INTO stock_batches (
                business_id, product_id, supplier_id, container_no, vehicle_no,
                received_qty, remaining_qty, purchase_rate, received_at, created_at,
                updated_at, uuid, is_synced, is_deleted
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            1, prod_id, supp_id, b['container_no'], b['vehicle_no'],
            b['received_qty'], b['remaining_qty'], b['purchase_rate'],
            b['received_at'], b['created_at'], b['updated_at'],
            b_uuid, 1, 0
        ))
        inserted_batches += 1
    else:
        cur.execute("""
            UPDATE stock_batches 
            SET remaining_qty = ?, purchase_rate = ?, product_id = ?, is_synced = 1
            WHERE uuid = ?
        """, (b['remaining_qty'], b['purchase_rate'], prod_id, b_uuid))

print(f"Inserted/updated {inserted_batches} stock batches for MAAGY in local SQLite.")
conn.commit()

# Print dashboard summary
cur.execute('''
    SELECT 
        b.name,
        b.id,
        COUNT(DISTINCT p.id) as party_count,
        COALESCE(SUM(CASE WHEN p.balance > 0 THEN p.balance ELSE 0 END), 0) AS receivable,
        COUNT(DISTINCT pr.id) as product_count,
        COALESCE(SUM(sb.remaining_qty * sb.purchase_rate), 0) AS stock_value
    FROM businesses b
    LEFT JOIN parties p ON p.business_id = b.id AND p.is_deleted = 0
    LEFT JOIN products pr ON pr.business_id = b.id AND pr.is_deleted = 0
    LEFT JOIN stock_batches sb ON sb.business_id = b.id AND sb.is_deleted = 0
    GROUP BY b.id, b.name
''')
for r in cur.fetchall():
    print(f"\nBusiness: {r[0]} (ID: {r[1]})")
    print(f"  Parties:     {r[2]}")
    print(f"  Receivable:  Rs {r[3]:,.2f}")
    print(f"  Products:    {r[4]}")
    print(f"  Stock Value: Rs {r[5]:,.2f}")

conn.close()
