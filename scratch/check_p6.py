import sqlite3

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"

def check_product_6_reservations():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    print("--- Product 6 Reservations ---")
    cursor.execute("""
        SELECT ti.transaction_id, ti.quantity, ti.batch_id, t.sale_status, t.bill_no
        FROM transaction_items ti
        JOIN transactions t ON t.id = ti.transaction_id
        WHERE ti.product_id = 6 AND t.sale_status = 'RESERVED'
    """)
    rows = cursor.fetchall()
    for row in rows:
        print(f"TX {row['transaction_id']} (Bill {row['bill_no']}): Qty={row['quantity']}, Batch={row['batch_id']}, Status={row['sale_status']}")
        
    cursor.execute("SELECT reserved_qty, stock FROM products WHERE id = 6")
    prod = cursor.fetchone()
    print(f"\nProduct 6 totals: stock={prod['stock']}, reserved_qty={prod['reserved_qty']}")

    conn.close()

if __name__ == "__main__":
    check_product_6_reservations()
