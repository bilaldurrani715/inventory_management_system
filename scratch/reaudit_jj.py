import sqlite3

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

print("=========================================================")
print("RE-AUDIT REPORT FOR JJ SWEETS BRANCH 2 (PARTY ID 45)")
print("=========================================================")

# 1. Transactions status
cur.execute("""
    SELECT id, bill_no, type, is_return, total, created_at, updated_at, is_deleted 
    FROM transactions 
    WHERE party_id = 45 
    ORDER BY id ASC
""")
rows = cur.fetchall()

print("\nCurrent Transactions in DB:")
total_calc = 0.0
for r in rows:
    t = dict(r)
    is_ret = t['is_return']
    signed_amt = -t['total'] if is_ret == 1 else t['total']
    if t['is_deleted'] == 0:
        total_calc += signed_amt
    print(f"  ID: {t['id']:3d} | Bill: {t['bill_no']:<16} | Type: {t['type']} | is_return: {is_ret} | Total: Rs {t['total']:>9,.2f} | Signed: Rs {signed_amt:>10,.2f} | Deleted: {t['is_deleted']} | Updated: {t['updated_at']}")

print("-" * 75)
print(f"Total calculated with current database state: Rs {total_calc:,.2f}")

# 2. What it SHOULD be:
# If RET-OLD-44581 (ID 322) is marked is_return = 1
# And RET-OLD-15056 (ID 351) is marked is_deleted = 1
sales_only = 14580.0 + 3000.0 + 5940.0 + 5400.0 + 8160.0 + 4320.0
single_return = 27006.0
correct_balance = sales_only - single_return

print(f"\nTarget Correct Calculation:")
print(f"  Sales Total (6 Invoices):     Rs {sales_only:,.2f}")
print(f"  1 Real Return (RET-44581):   -Rs {single_return:,.2f}")
print(f"  Correct Customer Balance:     Rs {correct_balance:,.2f} (To Receive / Pending)")

conn.close()
