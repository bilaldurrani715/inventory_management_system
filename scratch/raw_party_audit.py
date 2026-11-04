import sqlite3
import json

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

party_id = 45

print("--- ALL TRANSACTIONS FOR PARTY 45 ---")
cur.execute("SELECT * FROM transactions WHERE party_id = ?", (party_id,))
txs = [dict(r) for r in cur.fetchall()]
for t in txs:
    print(t)

print("\n--- ALL PAYMENT DETAILS FOR PARTY 45 TRANSACTIONS ---")
cur.execute("""
    SELECT pd.*, t.bill_no, t.type as tx_type, t.total, t.is_return 
    FROM payment_details pd
    JOIN transactions t ON pd.transaction_id = t.id
    WHERE t.party_id = ?
""", (party_id,))
for p in cur.fetchall():
    print(dict(p))

print("\n--- ALL CASH ENTRIES ---")
cur.execute("""
    SELECT ce.*, pd.transaction_id, pd.payment_type 
    FROM cash_entries ce
    LEFT JOIN payment_details pd ON ce.payment_detail_id = pd.id
    WHERE pd.transaction_id IN (SELECT id FROM transactions WHERE party_id = ?)
       OR ce.voucher_id LIKE '%-45%'
""", (party_id,))
for ce in cur.fetchall():
    print(dict(ce))

print("\n--- ALL JOURNAL ENTRIES LINKED TO PARTY 45 / ACCOUNT 24 ---")
cur.execute("""
    SELECT je.*, jl.account_id, jl.debit, jl.credit, jl.is_deleted as jl_deleted
    FROM journal_entries je
    JOIN journal_lines jl ON je.id = jl.journal_entry_id
    WHERE jl.account_id = 24 OR je.description LIKE '%JJ SWEETS%' OR je.description LIKE '%45%'
""")
for je in cur.fetchall():
    print(dict(je))

conn.close()
