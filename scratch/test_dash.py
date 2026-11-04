import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

c.execute("SELECT count(*), sum(balance) FROM parties WHERE business_id = 1 AND type = 'customer' AND balance != 0")
print('Customer balance business 1 from parties table:', c.fetchone())

c.execute("SELECT count(*), sum(balance) FROM parties WHERE business_id = 2 AND type = 'customer' AND balance != 0")
print('Customer balance business 2 from parties table:', c.fetchone())

c.execute('''
SELECT p.id, p.name, p.balance,
  IFNULL((SELECT ROUND(SUM(CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END), 4)
   FROM transactions t WHERE t.party_id = p.id AND t.is_deleted = 0 AND t.type = 'sale'), 0) AS total_amount
FROM parties p
WHERE p.type = 'customer' AND p.is_deleted = 0 AND p.business_id = 2 AND p.balance != 0 LIMIT 5
''')
print('Sample parties business 2 with sales:', c.fetchall())

c.execute('SELECT COUNT(*) FROM transactions')
print('Total transactions in local db:', c.fetchone())

conn.close()
