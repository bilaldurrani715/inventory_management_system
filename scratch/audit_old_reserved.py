import sqlite3
import json

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"

def audit_reserved_batches():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    # Find all RESERVED transactions
    cursor.execute("SELECT id, bill_no, sale_status FROM transactions WHERE sale_status = 'RESERVED'")
    transactions = [dict(row) for row in cursor.fetchall()]
    
    print(f"Total RESERVED transactions found: {len(transactions)}")
    
    audit_results = []
    
    for tx in transactions:
        tx_id = tx['id']
        # Find items for this transaction
        cursor.execute("SELECT id, product_id, batch_id, quantity FROM transaction_items WHERE transaction_id = ?", (tx_id,))
        items = [dict(row) for row in cursor.fetchall()]
        
        items_with_batch = [i for i in items if i['batch_id'] is not None]
        items_without_batch = [i for i in items if i['batch_id'] is None]
        
        if items_with_batch:
            audit_results.append({
                "transaction": tx,
                "total_items": len(items),
                "items_with_batch": len(items_with_batch),
                "items_without_batch": len(items_without_batch),
                "sample_items_with_batch": items_with_batch[:3]
            })
            
    print(f"\nTransactions with at least one item having a batch_id (Old Flow candidates): {len(audit_results)}")
    for res in audit_results:
        print(f"\nTransaction ID: {res['transaction']['id']} (Bill: {res['transaction']['bill_no']})")
        print(f"  Items with Batch: {res['items_with_batch']}")
        print(f"  Items without Batch: {res['items_without_batch']}")
        if res['items_without_batch'] == 0:
            print("  ⚠️ THIS TRANSACTION WILL TRIGGER 'All items are already released' because all items have a batch_id.")

    conn.close()

if __name__ == "__main__":
    audit_reserved_batches()
