import sqlite3
import json
import os

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"
output_path = r"d:\RND projects\StudioProjects\inventory_management_system\scratch\reserved_data.json"

def get_reserved_data():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    # 1. Get Reserved Transactions
    cursor.execute("SELECT * FROM transactions WHERE sale_status = 'RESERVED'")
    transactions = [dict(row) for row in cursor.fetchall()]
    
    results = []
    
    for tx in transactions:
        tx_id = tx['id']
        # 2. Get items for this transaction
        cursor.execute("SELECT * FROM transaction_items WHERE transaction_id = ?", (tx_id,))
        items = [dict(row) for row in cursor.fetchall()]
        
        results.append({
            "transaction": tx,
            "items": items
        })
        
    with open(output_path, 'w', encoding='utf-8') as f:
        json.dump(results, f, indent=2, default=str)
        
    print(f"Successfully wrote {len(results)} transactions to {output_path}")
    conn.close()

if __name__ == "__main__":
    get_reserved_data()
