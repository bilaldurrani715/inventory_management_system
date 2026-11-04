import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()
c.execute("SELECT name FROM sqlite_master WHERE type='table'")
tables = [r[0] for r in c.fetchall()]
print(f'Total tables in client DB: {len(tables)}')
print('Tables:', sorted(tables))

c.execute('PRAGMA user_version')
print('Database user_version:', c.fetchone())

# Check businesses and products in client db
if 'businesses' in tables:
    c.execute('SELECT id, name FROM businesses')
    print('Businesses:', c.fetchall())

if 'products' in tables:
    c.execute('SELECT count(*) FROM products')
    print('Products count:', c.fetchone())

if 'transactions' in tables:
    c.execute('SELECT count(*) FROM transactions')
    print('Transactions count:', c.fetchone())

if 'parties' in tables:
    c.execute('SELECT count(*) FROM parties')
    print('Parties count:', c.fetchone())

conn.close()
