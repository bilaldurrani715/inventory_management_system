import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

# Find all cash entries linked to vouchers where payment_date is 2026-10-20
cur.execute('''
    SELECT 
        ce.id as ce_id,
        ce.amount,
        ce.created_at as ce_created_at,
        pd.payment_date,
        pd.voucher_id,
        pd.created_at as pd_created_at,
        p.id as party_id,
        p.name as party_name,
        t.bill_no,
        t.salesman,
        t.business_id
    FROM cash_entries ce
    JOIN payment_details pd ON pd.voucher_id = ce.voucher_id
    JOIN transactions t ON t.id = ce.transaction_id
    JOIN parties p ON p.id = t.party_id
    WHERE pd.payment_date LIKE '2026-10-20%'
    ORDER BY ce.id
''')
vouchers = cur.fetchall()
print(f"Total voucher entries with payment_date 2026-10-20: {len(vouchers)}")
total_vouchers = 0
for v in vouchers:
    total_vouchers += v['amount']
    print(f"  CE #{v['ce_id']} | Party: {v['party_name']} | Amt: {v['amount']} | Biz: {v['business_id']} | Salesman: {v['salesman']} | PayDate: {v['payment_date']} | Created: {v['ce_created_at']} | VouchCreated: {v['pd_created_at']}")
print(f"Total Voucher Amount: {total_vouchers}")

# Group by salesman / business_id / party / creation time
print("\n--- GROUPED BY BUSINESS ---")
cur.execute('''
    SELECT t.business_id, SUM(ce.amount) as total
    FROM cash_entries ce
    JOIN payment_details pd ON pd.voucher_id = ce.voucher_id
    JOIN transactions t ON t.id = ce.transaction_id
    WHERE pd.payment_date LIKE '2026-10-20%'
    GROUP BY t.business_id
''')
for r in cur.fetchall():
    print(f"  Business {r['business_id']}: {r['total']}")

# Check pd_created_at dates
print("\n--- GROUPED BY WHEN THE VOUCHER WAS ENTERED (pd_created_at) ---")
cur.execute('''
    SELECT pd.created_at, pd.voucher_id, SUM(ce.amount) as total, p.name
    FROM cash_entries ce
    JOIN payment_details pd ON pd.voucher_id = ce.voucher_id
    JOIN transactions t ON t.id = ce.transaction_id
    JOIN parties p ON p.id = t.party_id
    WHERE pd.payment_date LIKE '2026-10-20%'
    GROUP BY pd.voucher_id
    ORDER BY pd.created_at
''')
vouch_groups = cur.fetchall()
for vg in vouch_groups:
    print(f"  Voucher {vg['voucher_id']} | Entered At: {vg['created_at']} | Total: {vg['total']} | Party: {vg['name']}")

conn.close()
