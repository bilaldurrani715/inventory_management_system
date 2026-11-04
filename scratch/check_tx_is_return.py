import sqlite3
import json

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

print("--- TRANSACTIONS FOR JJ SWEETS BRANCH 2 ---")
cur.execute("SELECT id, bill_no, type, is_return, total, created_at, updated_at, is_deleted, edit_locked FROM transactions WHERE party_id = 45")
for r in cur.fetchall():
    print(dict(r))

print("\n--- PARTIES ROW ---")
cur.execute("SELECT * FROM parties WHERE id = 45")
print(dict(cur.fetchone()))

conn.close()
