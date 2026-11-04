import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

cur.execute('''
    SELECT 
        ce.id as ce_id,
        ce.amount,
        ce.created_at as ce_created_at,
        pd.payment_date,
        pd.created_at as pd_created_at,
        p.id as party_id,
        p.name as party_name,
        p.address,
        t.salesman
    FROM cash_entries ce
    LEFT JOIN payment_details pd ON pd.voucher_id = ce.voucher_id
    LEFT JOIN transactions t ON t.id = ce.transaction_id
    LEFT JOIN parties p ON p.id = t.party_id
    WHERE pd.payment_date LIKE '2026-10-20%' OR ce.created_at LIKE '2026-10-20%'
    ORDER BY ce.id
''')
rows = cur.fetchall()
print(f"Total entries: {len(rows)}")
for r in rows:
    print(f"CE #{r['ce_id']} | Party: {r['party_name']} | Address: {r['address']} | Salesman: {r['salesman']} | Amt: {r['amount']} | PayDate: {r['payment_date']} | Created: {r['ce_created_at']} | VouchCreated: {r['pd_created_at']}")

import itertools
amounts = [(r['ce_id'], r['party_name'], r['amount']) for r in rows if r['amount'] != 27500]
print("\n--- FIND COMBINATIONS OF NON-27500 ENTRIES EQUALING 13600 ---")
found_13600 = False
for k in range(1, len(amounts) + 1):
    for c in itertools.combinations(amounts, k):
        if sum(x[2] for x in c) == 13600:
            print("MATCH FOUND:")
            for x in c:
                print(f"   {x[1]}: Rs {x[2]}")
            found_13600 = True
if not found_13600:
    print("No exact subset of these vouchers equals 13,600.")

# What about any combination of any entries in the DB?
print("\n--- CHECK ALL CASH ENTRIES IN DB AROUND 2026-10-18 to 2026-10-21 ---")
cur.execute('''
    SELECT ce.id, ce.amount, ce.type, ce.source, ce.created_at, p.name as party_name, t.bill_no, pd.payment_date
    FROM cash_entries ce
    LEFT JOIN transactions t ON t.id = ce.transaction_id
    LEFT JOIN parties p ON p.id = t.party_id
    LEFT JOIN payment_details pd ON pd.voucher_id = ce.voucher_id
    WHERE ce.is_deleted = 0
    AND ce.created_at >= '2026-10-18' AND ce.created_at <= '2026-10-22'
    ORDER BY ce.id
''')
recent_ces = cur.fetchall()
print(f"Recent cash entries count: {len(recent_ces)}")
for r in recent_ces:
    print(f"  CE #{r['id']} | Amt: {r['amount']} | Type: {r['type']} | Src: {r['source']} | Party: {r['party_name']} | Date: {r['created_at']} | PayDate: {r['payment_date']}")

# Check cash paid on spot on sales on 2026-10-20
print("\n--- CASH ON SALES ON 2026-10-20 ---")
cur.execute('''
    SELECT t.id, t.bill_no, t.total, t.transaction_date, p.name, ce.amount
    FROM transactions t
    JOIN parties p ON p.id = t.party_id
    LEFT JOIN cash_entries ce ON ce.transaction_id = t.id AND ce.is_deleted = 0
    WHERE t.type = 'sale' AND t.is_deleted = 0
    AND t.transaction_date LIKE '2026-10-20%'
''')
for r in cur.fetchall():
    print(dict(r))

conn.close()
