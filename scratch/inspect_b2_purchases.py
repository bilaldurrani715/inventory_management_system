import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

c.execute("SELECT id, bill_no, total, party_id, is_deleted, created_at, transaction_date FROM transactions WHERE business_id = 2 AND type = 'purchase'")
purchases = c.fetchall()
print(f"Total purchases for business 2: {len(purchases)}")
for p in purchases:
    print('Purchase:', p)
    c.execute('SELECT id, product_id, is_deleted FROM transaction_items WHERE transaction_id = ?', (p[0],))
    items = c.fetchall()
    print(f"  Items count: {len(items)}")
    for item in items[:2]:
        print(f"    item: {item}")

conn.close()
