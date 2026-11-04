import sqlite3
import datetime

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

now_str = datetime.datetime.now().isoformat()

print("Applying fix to JJ SWEETS BRANCH 2 (Party ID 45)...")

# 1. Update Tx 322 (RET-OLD-44581) to is_return = 1
cur.execute("""
    UPDATE transactions 
    SET is_return = 1, is_deleted = 0, is_synced = 0, updated_at = ? 
    WHERE id = 322
""", (now_str,))
print(f"1. Tx 322 (RET-OLD-44581) set to is_return = 1. Rows affected: {cur.rowcount}")

# 2. Update Tx 351 (RET-OLD-15056) to is_deleted = 1
cur.execute("""
    UPDATE transactions 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE id = 351
""", (now_str,))
print(f"2. Tx 351 (RET-OLD-15056) set to is_deleted = 1. Rows affected: {cur.rowcount}")

# 3. Mark items of Tx 351 as deleted
cur.execute("""
    UPDATE transaction_items 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE transaction_id = 351
""", (now_str,))
print(f"3. Transaction items for Tx 351 deleted. Rows affected: {cur.rowcount}")

# 4. Mark payment details & cash entries of Tx 351 as deleted
cur.execute("""
    UPDATE payment_details 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE transaction_id = 351
""", (now_str,))
print(f"4. Payment details for Tx 351 deleted. Rows affected: {cur.rowcount}")

cur.execute("""
    UPDATE cash_entries 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE transaction_id = 351
""", (now_str,))
print(f"5. Cash entries for Tx 351 deleted. Rows affected: {cur.rowcount}")

# 5. Mark journal entries for Tx 351 as deleted
cur.execute("""
    UPDATE journal_entries 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE source = 'transaction' AND source_id = 351
""", (now_str,))
print(f"6. Journal entries for Tx 351 deleted. Rows affected: {cur.rowcount}")

cur.execute("""
    UPDATE journal_lines 
    SET is_deleted = 1, is_synced = 0, updated_at = ? 
    WHERE journal_entry_id IN (SELECT id FROM journal_entries WHERE source = 'transaction' AND source_id = 351)
""", (now_str,))
print(f"7. Journal lines for Tx 351 deleted. Rows affected: {cur.rowcount}")

# 6. Recalculate and update party balance
cur.execute("""
    SELECT 
      IFNULL((
        SELECT ROUND(SUM(CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END), 4)
        FROM transactions t
        WHERE t.party_id = 45
          AND t.is_deleted = 0
          AND t.type = 'sale'
      ), 0) AS new_balance
""")
new_bal = cur.fetchone()['new_balance']
print(f"\nCalculated New Balance for Party 45: Rs {new_bal:,.2f}")

cur.execute("""
    UPDATE parties 
    SET balance = ?, is_synced = 0, updated_at = ? 
    WHERE id = 45
""", (new_bal, now_str))
print(f"8. Parties row 45 balance updated to {new_bal}. Rows affected: {cur.rowcount}")

# Commit transaction
conn.commit()

# Verify final query
print("\n=== VERIFYING FINAL RESULTS ===")
cur.execute("""
    SELECT 
      p.id,
      p.name,
      p.balance,
      IFNULL((
        SELECT ROUND(SUM(CASE WHEN t.is_return = 1 THEN -t.total ELSE t.total END), 4)
        FROM transactions t
        WHERE t.party_id = p.id
          AND t.is_deleted = 0
          AND t.type = 'sale'
      ), 0) AS total_amount,

      IFNULL((
        SELECT ROUND(SUM(
          CASE 
            WHEN c.type = 'in' THEN c.amount 
            ELSE -c.amount 
          END
        ), 4)
        FROM cash_entries c
        JOIN transactions t ON t.id = c.transaction_id
        WHERE t.party_id = p.id
        AND t.is_deleted = 0
        AND c.is_deleted = 0
      ), 0) AS direct_cash_settled
    FROM parties p
    WHERE p.id = 45
""")
res = dict(cur.fetchone())
print(f"Party Name:     {res['name']}")
print(f"Total Amount:   Rs {res['total_amount']:,.2f}")
print(f"Paid/Received:  Rs {res['direct_cash_settled']:,.2f}")
pending = res['total_amount'] - res['direct_cash_settled']
print(f"Pending:        Rs {pending:,.2f} (To Receive)")
print(f"Stored Balance: Rs {res['balance']:,.2f}")

conn.close()
