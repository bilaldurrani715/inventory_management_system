import sqlite3
import json

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

print("=== DETAILED COMPARISON OF BOTH RETURN TRANSACTIONS ===")
for tx_id in [322, 351]:
    cur.execute("SELECT * FROM transactions WHERE id = ?", (tx_id,))
    t = dict(cur.fetchone())
    print(f"\n--- Transaction ID {tx_id} ---")
    print(json.dumps(t, indent=2, default=str))
    
    cur.execute("SELECT * FROM transaction_items WHERE transaction_id = ?", (tx_id,))
    items = [dict(r) for r in cur.fetchall()]
    print("Items:", json.dumps(items, indent=2, default=str))

    cur.execute("SELECT * FROM journal_entries WHERE source = 'transaction' AND source_id = ?", (tx_id,))
    jes = [dict(r) for r in cur.fetchall()]
    print("Journal Entries:", json.dumps(jes, indent=2, default=str))
    for je in jes:
        cur.execute("SELECT * FROM journal_lines WHERE journal_entry_id = ?", (je['id'],))
        jls = [dict(r) for r in cur.fetchall()]
        print(" Journal Lines:", json.dumps(jls, indent=2, default=str))

conn.close()
