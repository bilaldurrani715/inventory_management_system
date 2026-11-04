import sqlite3
import json

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

party_id = 45
account_id = 24

def get_columns(table):
    cur.execute(f"PRAGMA table_info({table})")
    return [col[1] for col in cur.fetchall()]

tables_to_check = ['parties', 'transactions', 'transaction_items', 'payment_details', 'cash_entries', 'journal_entries', 'journal_lines', 'direct_sales', 'cash_ledger']

for t in tables_to_check:
    print(f"Table {t} cols:", get_columns(t))

conn.close()
