import sqlite3
import json

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"

def query_reserved():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    # Check if 'transactions' table exists
    cursor.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='transactions';")
    if not cursor.fetchone():
        print("Table 'transactions' not found.")
        # Let's list all tables again just in case
        cursor.execute("SELECT name FROM sqlite_master WHERE type='table';")
        tables = [row[0] for row in cursor.fetchall()]
        print(f"Available tables: {tables}")
        return

    # Find reserved transactions
    # I'll check common column names for status: 'status', 'type', 'sale_status'
    cursor.execute("PRAGMA table_info(transactions)")
    cols = [col[1] for col in cursor.fetchall()]
    
    status_col = None
    for c in ['status', 'sale_status', 'type', 'transaction_status']:
        if c in cols:
            status_col = c
            break
    
    if not status_col:
        print(f"Could not find a status column in 'transactions'. Columns: {cols}")
        return

    print(f"Using column '{status_col}' to filter for 'RESERVED'")
    
    # Query transactions
    query = f"SELECT * FROM transactions WHERE {status_col} = 'RESERVED'"
    cursor.execute(query)
    reserved_txs = [dict(row) for row in cursor.fetchall()]
    
    if not reserved_txs:
        print("No RESERVED transactions found.")
        return

    print(f"Found {len(reserved_txs)} RESERVED transactions.")
    
    # Get items for each transaction
    # Check for items table: 'transaction_items', 'sale_items', etc.
    cursor.execute("SELECT name FROM sqlite_master WHERE type='table' AND (name LIKE '%item%' OR name LIKE '%detail%');")
    item_tables = [row[0] for row in cursor.fetchall()]
    print(f"Potential item tables: {item_tables}")
    
    item_table = None
    if 'transaction_items' in item_tables:
        item_table = 'transaction_items'
    elif 'sale_items' in item_tables:
        item_table = 'sale_items'
    
    if not item_table:
        print("Could not find items table.")
        for tx in reserved_txs:
            print(f"\nTransaction ID: {tx.get('id') or tx.get('uuid')}")
            print(json.dumps(tx, indent=2, default=str))
        return

    for tx in reserved_txs:
        tx_id = tx.get('id')
        print(f"\n--- Transaction ID: {tx_id} ---")
        print("Transaction Detail:")
        print(json.dumps(tx, indent=2, default=str))
        
        # Query items
        # Common FK: 'transaction_id', 'sale_id'
        cursor.execute(f"PRAGMA table_info({item_table})")
        item_cols = [col[1] for col in cursor.fetchall()]
        fk_col = 'transaction_id' if 'transaction_id' in item_cols else ('sale_id' if 'sale_id' in item_cols else None)
        
        if fk_col:
            cursor.execute(f"SELECT * FROM {item_table} WHERE {fk_col} = ?", (tx_id,))
            items = [dict(row) for row in cursor.fetchall()]
            print(f"Items ({len(items)}):")
            print(json.dumps(items, indent=2, default=str))
        else:
            print(f"Could not find FK column in {item_table}. Columns: {item_cols}")

    conn.close()

if __name__ == "__main__":
    query_reserved()
