import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
conn.row_factory = sqlite3.Row
cur = conn.cursor()

cur.execute("SELECT id, uuid, bill_no, type, total, is_return, is_deleted, is_synced FROM transactions WHERE party_id = 45")
for r in cur.fetchall():
    print(dict(r))

print("\n--- UNSYNCED TRANSACTIONS IN LOCAL DB ---")
cur.execute("SELECT count(*) as unsynced_count FROM transactions WHERE is_synced = 0")
print("Unsynced transactions:", cur.fetchone()['unsynced_count'])

print("\n--- UNSYNCED ROWS ACROSS ALL TABLES ---")
cur.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [r[0] for r in cur.fetchall()]
for t in tables:
    cur.execute(f"PRAGMA table_info({t})")
    cols = [col[1] for col in cur.fetchall()]
    if 'is_synced' in cols:
        cur.execute(f"SELECT count(*) as cnt FROM {t} WHERE is_synced = 0")
        cnt = cur.fetchone()['cnt']
        if cnt > 0:
            print(f"Table '{t}': {cnt} unsynced rows")

conn.close()
