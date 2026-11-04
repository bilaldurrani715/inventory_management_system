import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()

cur.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name")
tables = [r[0] for r in cur.fetchall() if r[0] != 'sqlite_sequence']

print('--- TABLE ROW COUNTS ---')
for t in tables:
    try:
        cur.execute(f'SELECT count(*) FROM "{t}"')
        count = cur.fetchone()[0]
        if count > 0:
            print(f'{t}: {count}')
    except Exception as e:
        print(f'{t}: ERROR {e}')

print('\n--- BUSINESSES ---')
try:
    cur.execute('SELECT id, name, uuid, is_deleted, created_at FROM businesses')
    for r in cur.fetchall():
        print(r)
except Exception as e:
    print('businesses err:', e)

print('\n--- APP SETTINGS ---')
try:
    cur.execute('SELECT * FROM app_settings')
    cols = [d[0] for d in cur.description]
    for r in cur.fetchall():
        print(dict(zip(cols, r)))
except Exception as e:
    print('app_settings err:', e)

print('\n--- USERS ---')
try:
    cur.execute('SELECT id, name, email, role, assigned_business_id, assigned_business_uuid, uuid FROM users')
    for r in cur.fetchall():
        print(r)
except Exception as e:
    print('users err:', e)

print('\n--- PRODUCTS PER BUSINESS ---')
try:
    cur.execute('SELECT business_id, count(*), is_deleted FROM products GROUP BY business_id, is_deleted')
    for r in cur.fetchall():
        print(r)
except Exception as e:
    print('products err:', e)

print('\n--- TRANSACTIONS PER BUSINESS ---')
try:
    cur.execute('SELECT business_id, count(*), type, is_deleted FROM transactions GROUP BY business_id, type, is_deleted')
    for r in cur.fetchall():
        print(r)
except Exception as e:
    print('tx err:', e)

print('\n--- PARTIES PER BUSINESS ---')
try:
    cur.execute('SELECT business_id, count(*), type, is_deleted FROM parties GROUP BY business_id, type, is_deleted')
    for r in cur.fetchall():
        print(r)
except Exception as e:
    print('parties err:', e)

conn.close()
