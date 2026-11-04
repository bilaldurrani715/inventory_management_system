import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

# Find all subsets of the 13 cash entries that sum to 13600!
cur.execute('''
    SELECT ce.id, ce.amount, p.name as party_name, ce.created_at, t.bill_no, t.salesman
    FROM cash_entries ce
    LEFT JOIN transactions t ON ce.transaction_id = t.id
    LEFT JOIN parties p ON t.party_id = p.id
    WHERE ce.created_at = '2026-10-19T19:00:00.000Z'
''')
entries = cur.fetchall()

print(f"Total entries with 2026-10-19T19:00:00.000Z: {len(entries)}")
for e in entries:
    print(f"  CE #{e['id']}: Amt={e['amount']}, Party={e['party_name']}, Salesman={e['salesman']}, Bill={e['bill_no']}")

# Subset sum to find exact combinations matching 13600:
import itertools
amounts = [(e['id'], e['amount'], e['party_name']) for e in entries]

print("\n--- COMBINATIONS SUMMING TO 13600 ---")
found = False
for r in range(1, len(amounts) + 1):
    for combo in itertools.combinations(amounts, r):
        if sum(x[1] for x in combo) == 13600:
            print("MATCH FOUND:")
            for x in combo:
                print(f"   CE #{x[0]} - {x[2]}: {x[1]}")
            found = True

# What about all entries on 2026-10-20 in cash_entries, transactions, payment_details?
# Let's check payment_details columns:
cur.execute("PRAGMA table_info(payment_details)")
print("\npayment_details columns:", [r['name'] for r in cur.fetchall()])

cur.execute("SELECT * FROM payment_details WHERE payment_date LIKE '2026-10-20%' OR created_at LIKE '2026-10-20%'")
print("\npayment_details around 2026-10-20:")
for r in cur.fetchall():
    print(dict(r))

# Check cash_ledger on 2026-10-20
cur.execute("SELECT * FROM cash_ledger WHERE created_at LIKE '2026-10-20%' OR date LIKE '2026-10-20%'")
print("\ncash_ledger around 2026-10-20:")
for r in cur.fetchall():
    print(dict(r))

conn.close()
