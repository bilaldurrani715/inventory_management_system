import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

def test_recent(b_id, tx_type):
    txSubQuery = f'''
        SELECT * FROM transactions 
        WHERE type = '{tx_type}' AND is_deleted = 0 AND business_id = ?
        ORDER BY id DESC LIMIT 50
    '''
    query = f'''
        SELECT
          t.id AS transaction_id,
          t.bill_no AS bill_no,
          t.total AS total,
          pr.name AS party_name,
          p.name AS product_name
        FROM ({txSubQuery}) t
        LEFT JOIN parties pr ON pr.id = t.party_id
        JOIN transaction_items ti ON ti.transaction_id = t.id AND ti.is_deleted = 0
        JOIN products p ON p.id = ti.product_id
        ORDER BY t.id DESC
    '''
    c.execute(query, [b_id])
    rows = c.fetchall()
    return rows

sales_b2 = test_recent(2, 'sale')
purchases_b2 = test_recent(2, 'purchase')

print(f"Business 2 Recent Sales rows: {len(sales_b2)}")
# Print unique bills in recent sales
unique_sale_bills = list(dict.fromkeys([(r[0], r[1], r[2], r[3]) for r in sales_b2]))
print(f"Unique recent sale bills ({len(unique_sale_bills)}):")
for b in unique_sale_bills[:15]:
    print(" ", b)

# Check if bill 13 (Shafqat) is in recent sales
found_13 = [b for b in unique_sale_bills if b[1] == '13']
print("Is bill 13 in recent sales of business 2?", found_13)

print(f"\nBusiness 2 Recent Purchases rows: {len(purchases_b2)}")
unique_pur_bills = list(dict.fromkeys([(r[0], r[1], r[2], r[3]) for r in purchases_b2]))
print(f"Unique recent purchase bills ({len(unique_pur_bills)}):")
for b in unique_pur_bills:
    print(" ", b)

conn.close()
