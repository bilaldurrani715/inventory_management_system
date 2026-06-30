import sqlite3

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"

def check_batch_stock():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    # Transaction 108, Product 6, Qty 2.0, Batch 13
    print("--- Auditing Transaction 108 / Product 6 / Batch 13 ---")
    
    cursor.execute("SELECT * FROM stock_batches WHERE id = 13")
    batch = cursor.fetchone()
    if batch:
        print(f"Batch 13: Received={batch['received_qty']}, Remaining={batch['remaining_qty']}")
    else:
        print("Batch 13 not found.")
        
    cursor.execute("SELECT * FROM transaction_items WHERE transaction_id = 108 AND product_id = 6")
    item = cursor.fetchone()
    if item:
        print(f"Transaction Item: Qty={item['quantity']}, Batch={item['batch_id']}")
        
    cursor.execute("SELECT * FROM products WHERE id = 6")
    product = cursor.fetchone()
    if product:
        print(f"Product 6: Stock={product['stock']}, Reserved={product['reserved_qty']}")

    conn.close()

if __name__ == "__main__":
    check_batch_stock()
