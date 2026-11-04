import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()

cur.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [r[0] for r in cur.fetchall()]

print('Searching for 41100 and 13600 in all tables...')
for t in tables:
    cur.execute(f'PRAGMA table_info("{t}")')
    cols = [c[1] for c in cur.fetchall()]
    for col in cols:
        try:
            cur.execute(f'SELECT count(*) FROM "{t}" WHERE "{col}" = 41100 OR "{col}" = 13600 OR "{col}" = 41100.0 OR "{col}" = 13600.0 OR "{col}" LIKE "%41100%" OR "{col}" LIKE "%13600%"')
            cnt = cur.fetchone()[0]
            if cnt > 0:
                print(f'Found match in {t}.{col}: {cnt} rows')
                cur.execute(f'SELECT * FROM "{t}" WHERE "{col}" = 41100 OR "{col}" = 13600 OR "{col}" = 41100.0 OR "{col}" = 13600.0 OR "{col}" LIKE "%41100%" OR "{col}" LIKE "%13600%"')
                for r in cur.fetchall():
                    print('  ', dict(zip(cols, r)))
        except Exception:
            pass

conn.close()
