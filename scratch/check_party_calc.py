import sqlite3

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

party_id = 45

print("=== TRANSACTIONS BREAKDOWN FOR PARTY 45 ===")
cur.execute("""
    SELECT id, bill_no, type, is_return, total, discount, created_at, is_deleted
    FROM transactions 
    WHERE party_id = ?
    ORDER BY created_at ASC
""", (party_id,))
rows = cur.fetchall()

sales_sum = 0
returns_sum = 0

for r in rows:
    t = dict(r)
    is_ret = t['is_return'] == 1 or t['type'] == 'return'
    signed_amt = -t['total'] if is_ret else t['total']
    if t['is_deleted'] == 0:
        if is_ret:
            returns_sum += t['total']
        else:
            sales_sum += t['total']
    print(f"ID {t['id']:3d} | Bill: {t['bill_no']:<15} | Type: {t['type']:<8} | is_return: {t['is_return']} | total: {t['total']:10.2f} | signed: {signed_amt:10.2f} | del: {t['is_deleted']} | date: {t['created_at']}")

print("-" * 80)
print(f"Total Sales (is_return=0):   Rs {sales_sum:,.2f}")
print(f"Total Returns (is_return=1): Rs {returns_sum:,.2f}")
print(f"Net Total Amount (Sales - Returns): Rs {(sales_sum - returns_sum):,.2f}")

print("\n=== CASH ENTRIES LINKED TO TRANSACTIONS ===")
cur.execute("""
    SELECT c.*, t.bill_no 
    FROM cash_entries c
    JOIN transactions t ON t.id = c.transaction_id
    WHERE t.party_id = ?
""", (party_id,))
cash_rows = cur.fetchall()
for c in cash_rows:
    print(dict(c))

print("\n=== RUNNING THE EXACT QUERY FROM PARTY_DAO ===")
cur.execute("""
    SELECT 
      p.id,
      p.name,
      p.balance,
      IFNULL((
        SELECT ROUND(SUM(CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END), 4)
        FROM transactions t
        WHERE t.party_id = p.id
          AND t.is_deleted = 0
          AND t.type = 'sale'
      ), 0) AS total_amount,

      IFNULL((
        SELECT ROUND(SUM(
          CASE 
            WHEN c.type = 'in' THEN c.amount 
            ELSE -c.amount 
          END
        ), 4)
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.party_id = p.id
        AND t.is_deleted = 0
        AND c.is_deleted = 0
      ), 0) AS direct_cash_settled
    FROM parties p
    WHERE p.id = ?
""", (party_id,))
res = dict(cur.fetchone())
print(res)

conn.close()
