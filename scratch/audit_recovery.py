import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

print("=== CHECKING ALL CASH ENTRIES BETWEEN 2026-10-19 and 2026-10-21 ===")
cur.execute('''
    SELECT ce.id, ce.transaction_id, ce.amount, ce.type, ce.source, ce.created_at, ce.is_deleted,
           t.bill_no, t.business_id, t.type as tx_type, t.party_id, t.transaction_date, t.created_at as tx_created,
           p.name as party_name, p.type as party_type
    FROM cash_entries ce
    LEFT JOIN transactions t ON ce.transaction_id = t.id
    LEFT JOIN parties p ON t.party_id = p.id
    WHERE ce.is_deleted = 0
    AND (
        ce.created_at LIKE '2026-10-19%' OR ce.created_at LIKE '2026-10-20%' OR ce.created_at LIKE '2026-10-21%'
        OR t.transaction_date LIKE '2026-10-19%' OR t.transaction_date LIKE '2026-10-20%' OR t.transaction_date LIKE '2026-10-21%'
        OR t.created_at LIKE '2026-10-19%' OR t.created_at LIKE '2026-10-20%' OR t.created_at LIKE '2026-10-21%'
    )
    ORDER BY ce.created_at
''')
for r in cur.fetchall():
    print(f"CE #{r['id']} | Amt: {r['amount']} | Type: {r['type']} | Source: {r['source']} | Party: {r['party_name']} | Bill: {r['bill_no']} | CE_Created: {r['created_at']} | Tx_Date: {r['transaction_date']} | Tx_Created: {r['tx_created']}")

print("\n=== SEARCHING FOR AMOUNT 13600 ANYWHERE IN DB ===")
cur.execute("SELECT * FROM cash_entries WHERE amount = 13600")
print("cash_entries with 13600:", [dict(r) for r in cur.fetchall()])

cur.execute("SELECT * FROM transactions WHERE total = 13600")
print("transactions with total 13600:", [dict(r) for r in cur.fetchall()])

cur.execute("SELECT * FROM cash_ledger WHERE amount = 13600")
print("cash_ledger with 13600:", [dict(r) for r in cur.fetchall()])

print("\n=== SEARCHING FOR AMOUNTS THAT SUM TO 13600 ON 2026-10-19, 20, 21 ===")
cur.execute('''
    SELECT ce.*, t.bill_no, p.name as party_name, t.transaction_date
    FROM cash_entries ce
    LEFT JOIN transactions t ON ce.transaction_id = t.id
    LEFT JOIN parties p ON t.party_id = p.id
    WHERE ce.created_at >= '2026-10-19' AND ce.created_at <= '2026-10-22'
    ORDER BY ce.id
''')
for r in cur.fetchall():
    print(f"CE #{r['id']} | Amt: {r['amount']} | Party: {r['party_name']} | Date: {r['created_at']} | TxDate: {r['transaction_date']}")

print("\n=== ALL TRANSACTIONS CREATED ON 2026-10-20 ===")
cur.execute('''
    SELECT t.id, t.bill_no, t.type, t.total, t.transaction_date, t.created_at, t.salesman, p.name as party_name
    FROM transactions t
    LEFT JOIN parties p ON t.party_id = p.id
    WHERE t.is_deleted = 0
    AND (t.transaction_date LIKE '2026-10-20%' OR t.created_at LIKE '2026-10-20%')
    ORDER BY t.id
''')
for r in cur.fetchall():
    print(f"Tx #{r['id']} | Bill: {r['bill_no']} | Type: {r['type']} | Total: {r['total']} | Party: {r['party_name']} | Tx_Date: {r['transaction_date']} | Created: {r['created_at']} | Salesman: {r['salesman']}")

conn.close()
