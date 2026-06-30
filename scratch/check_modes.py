import sqlite3

db_path = r"C:\Users\durrani\OneDrive\Documents\inventory.db"

def check_transaction_modes():
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    
    print("--- Reserved Sales ---")
    cursor.execute("SELECT id, bill_no, type, sale_mode, sale_status FROM transactions WHERE sale_mode = 'RESERVED' LIMIT 20")
    rows = cursor.fetchall()
    for row in rows:
        print(f"ID {row['id']} (Bill {row['bill_no']}): Type={row['type']}, Mode={row['sale_mode']}, Status={row['sale_status']}")

    conn.close()

if __name__ == "__main__":
    check_transaction_modes()
