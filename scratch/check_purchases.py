import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

print('=== BUSINESSES ===')
c.execute('SELECT id, name FROM businesses')
print(c.fetchall())

for b_id, name in [(1, 'KHANBAZ TRADERS'), (2, 'KHANBAZ TRADERS MAAGY')]:
    print(f'\n*** BUSINESS {b_id}: {name} ***')
    c.execute('SELECT count(*) FROM transactions WHERE business_id = ? AND type = "sale" AND is_deleted = 0', (b_id,))
    sales_cnt = c.fetchone()[0]
    c.execute('SELECT count(*) FROM transactions WHERE business_id = ? AND type = "purchase" AND is_deleted = 0', (b_id,))
    pur_cnt = c.fetchone()[0]
    print(f'Sales transactions: {sales_cnt}, Purchase transactions: {pur_cnt}')

    # Check purchases in transactions table
    c.execute('SELECT id, bill_no, total, party_id, transaction_date FROM transactions WHERE business_id = ? AND type = "purchase" AND is_deleted = 0 LIMIT 10', (b_id,))
    purchases = c.fetchall()
    print(f'Sample purchases ({len(purchases)}):', purchases)

    # Check transaction_items for purchases
    c.execute('''
        SELECT t.id, t.bill_no, count(ti.id)
        FROM transactions t
        LEFT JOIN transaction_items ti ON ti.transaction_id = t.id AND ti.is_deleted = 0
        WHERE t.business_id = ? AND t.type = "purchase" AND t.is_deleted = 0
        GROUP BY t.id
        LIMIT 10
    ''', (b_id,))
    print('Purchase items per transaction:', c.fetchall())

    # Check stock_batches
    c.execute('SELECT count(*), sum(received_qty), sum(remaining_qty) FROM stock_batches WHERE business_id = ? AND is_deleted = 0', (b_id,))
    print('Stock batches:', c.fetchone())

conn.close()
