import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

print("=== PARTIES LIKE SHAFQAT OR TAPPI ===")
c.execute("SELECT id, business_id, name, balance FROM parties WHERE name LIKE '%SHAFQAT%' OR name LIKE '%TAPPI%'")
print(c.fetchall())

print("=== TRANSACTIONS WITH BILL NO 13 ===")
c.execute("SELECT id, business_id, party_id, bill_no, type, total, transaction_date FROM transactions WHERE bill_no = '13'")
print(c.fetchall())

print("=== TRANSACTIONS TOTAL = 12700 ===")
c.execute("SELECT id, business_id, party_id, bill_no, type, total, transaction_date FROM transactions WHERE total = 12700")
print(c.fetchall())

print("=== TRANSACTIONS FOR BUSINESS 2 AROUND 2026-10-14 ===")
c.execute("SELECT id, bill_no, type, total, party_id, transaction_date FROM transactions WHERE business_id = 2 AND transaction_date LIKE '%2026-10-14%'")
print(c.fetchall())

print("=== ALL SALES BILL NUMBERS FOR BUSINESS 2 ===")
c.execute("SELECT id, bill_no, total, party_id, transaction_date FROM transactions WHERE business_id = 2 AND type = 'sale' ORDER BY id")
sales = c.fetchall()
print(f"Total sales in business 2: {len(sales)}")
print("Sample sales bill_nos:", [s[1] for s in sales[:25]])
print("Last sales bill_nos:", [s[1] for s in sales[-25:]])

conn.close()
