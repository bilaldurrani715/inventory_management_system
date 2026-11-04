import sqlite3
import json

db_path = r'C:\Users\durrani\OneDrive\Documents\inventory.db'
conn = sqlite3.connect(db_path)
conn.row_factory = sqlite3.Row
cur = conn.cursor()

party_id = 45
account_id = 24

print("="*80)
print(f"COMPLETE AUDIT FOR CUSTOMER: JJ SWEETS BRANCH 2")
print(f"Party ID: {party_id} | Account ID: {account_id}")
print("="*80)

# 1. Party Record
cur.execute("SELECT * FROM parties WHERE id = ?", (party_id,))
party = dict(cur.fetchone())
print("\n1. CUSTOMER PROFILE:")
print(f"   Name: {party['name']}")
print(f"   Address: {party['address']}")
print(f"   Current Stored Balance: Rs {party['balance']:,.2f}")
print(f"   UUID: {party['uuid']}")

# 2. Transactions
cur.execute("""
    SELECT t.*, p.name as party_name 
    FROM transactions t
    LEFT JOIN parties p ON t.party_id = p.id
    WHERE t.party_id = ?
    ORDER BY t.created_at ASC, t.id ASC
""", (party_id,))
txs = [dict(r) for r in cur.fetchall()]
print(f"\n2. TRANSACTIONS ({len(txs)} found):")
total_sales_amount = 0.0
total_returns_amount = 0.0

for t in txs:
    t_id = t['id']
    t_type = t['type']
    total = float(t['total'] or 0)
    discount = float(t['discount'] or 0)
    net = total - discount
    is_ret = t.get('is_return') == 1 or t_type.lower() == 'return'
    
    if is_ret:
        total_returns_amount += net
    else:
        total_sales_amount += net

    print(f"\n   -> Tx ID: {t_id} | Bill No: {t.get('bill_no')} | Type: {t_type} | IsReturn: {t.get('is_return')}")
    print(f"      Date: {t.get('transaction_date') or t.get('created_at')} | Total: Rs {total:,.2f} | Discount: Rs {discount:,.2f} | Net: Rs {net:,.2f} | Status: {t.get('sale_status')} | Mode: {t.get('sale_mode')} | Deleted: {t.get('is_deleted')}")
    
    # Items
    cur.execute("""
        SELECT ti.*, pr.name as prod_name 
        FROM transaction_items ti
        LEFT JOIN products pr ON ti.product_id = pr.id
        WHERE ti.transaction_id = ?
    """, (t_id,))
    items = [dict(r) for r in cur.fetchall()]
    for it in items:
        qty = it.get('quantity')
        price = it.get('price')
        sub = float(qty or 0) * float(price or 0)
        print(f"         • Item: {it.get('prod_name')} (ID:{it.get('product_id')}) | Qty: {qty} {it.get('sale_unit')} @ Rs {price} = Rs {sub:,.2f} | Deleted: {it.get('is_deleted')}")
    
    # Payment details for this transaction
    cur.execute("SELECT * FROM payment_details WHERE transaction_id = ?", (t_id,))
    pds = [dict(r) for r in cur.fetchall()]
    for pd in pds:
        print(f"         [Payment Detail] ID: {pd['id']} | Type: {pd['payment_type']} | Source: {pd.get('source')} | Voucher: {pd.get('voucher_id')} | Date: {pd.get('payment_date')} | Deleted: {pd.get('is_deleted')}")
        # cash entry linked to payment detail
        cur.execute("SELECT * FROM cash_entries WHERE payment_detail_id = ?", (pd['id'],))
        ces = [dict(r) for r in cur.fetchall()]
        for ce in ces:
            print(f"            [Cash Entry] ID: {ce['id']} | Type: {ce['type']} | Amount: Rs {ce['amount']} | Voucher: {ce.get('voucher_id')} | Note: {ce.get('note')} | Deleted: {ce.get('is_deleted')}")

# 3. Direct Sales for this customer
cur.execute("""
    SELECT ds.*, p.name as prod_name 
    FROM direct_sales ds
    LEFT JOIN products p ON ds.product_id = p.id
    WHERE ds.customer_id = ?
""", (party_id,))
ds_list = [dict(r) for r in cur.fetchall()]
print(f"\n3. DIRECT SALES ({len(ds_list)} found):")
total_direct_sales = 0.0
for ds in ds_list:
    total_sale = float(ds['total_sale'] or 0)
    total_direct_sales += total_sale
    print(f"   -> ID: {ds['id']} | Date: {ds.get('created_at')} | Product: {ds.get('prod_name')} | Qty: {ds.get('quantity')} | Sale Price: Rs {ds.get('sale_price')} | Total Sale: Rs {total_sale:,.2f} | PayType: {ds.get('payment_type')} | Deleted: {ds.get('is_deleted')}")

# 4. Standalone Cash Entries / Customer Payments (Vouchers / Receipts)
cur.execute("""
    SELECT ce.*, pd.payment_type, pd.transaction_id, pd.transaction_ref
    FROM cash_entries ce
    LEFT JOIN payment_details pd ON ce.payment_detail_id = pd.id
    WHERE ce.note LIKE '%JJ SWEETS%' OR ce.note LIKE '%45%' OR pd.transaction_id IN (SELECT id FROM transactions WHERE party_id = ?)
""", (party_id,))
all_ces = [dict(r) for r in cur.fetchall()]
print(f"\n4. ALL LINKED CASH ENTRIES ({len(all_ces)} found):")
for ce in all_ces:
    print(f"   -> ID: {ce['id']} | Type: {ce['type']} | Amount: Rs {ce['amount']} | Date: {ce['created_at']} | Note: {ce.get('note')} | Voucher: {ce.get('voucher_id')} | Deleted: {ce.get('is_deleted')}")

# 5. Journal Entries & Lines (General Ledger Khata)
cur.execute("""
    SELECT jl.id as line_id, jl.debit, jl.credit, jl.is_deleted as line_deleted, jl.created_at as line_created,
           je.id as entry_id, je.date, je.description, je.source, je.source_id, je.is_deleted as entry_deleted
    FROM journal_lines jl
    JOIN journal_entries je ON jl.journal_entry_id = je.id
    WHERE jl.account_id = ?
    ORDER BY je.date ASC, je.id ASC, jl.id ASC
""", (account_id,))
jl_rows = [dict(r) for r in cur.fetchall()]

print(f"\n5. JOURNAL / ACCOUNT LEDGER ENTRIES ({len(jl_rows)} lines found):")
calc_balance = 0.0
total_debits = 0.0
total_credits = 0.0

print(f"{'Date':<12} | {'Entry ID':<8} | {'Source':<12} | {'Description':<35} | {'Debit (Dr)':<12} | {'Credit (Cr)':<12} | {'Balance':<12} | {'Status'}")
print("-" * 120)
for r in jl_rows:
    is_del = r['line_deleted'] == 1 or r['entry_deleted'] == 1
    dr = float(r['debit'] or 0)
    cr = float(r['credit'] or 0)
    if not is_del:
        total_debits += dr
        total_credits += cr
        calc_balance += (dr - cr)
    status = "DELETED" if is_del else "ACTIVE"
    desc = (r['description'] or '')[:35]
    dt = (r['date'] or r['line_created'] or '')[:10]
    print(f"{dt:<12} | {r['entry_id']:<8} | {str(r['source']):<12} | {desc:<35} | {dr:>12,.2f} | {cr:>12,.2f} | {calc_balance:>12,.2f} | {status}")

print("-" * 120)
print(f"Total Debits (Sales/Charges to Customer):   Rs {total_debits:,.2f}")
print(f"Total Credits (Payments Received/Returns): Rs {total_credits:,.2f}")
print(f"Calculated Ledger Balance (Dr - Cr):       Rs {calc_balance:,.2f}")
print(f"Parties Table Stored Balance:              Rs {party['balance']:,.2f}")

if abs(calc_balance - float(party['balance'])) < 0.01:
    print(">>> AUDIT RESULT: PERFECT MATCH! Parties table balance exactly matches Journal Ledger.")
else:
    print(f">>> AUDIT RESULT: MISMATCH of Rs {calc_balance - float(party['balance']):,.2f}")

conn.close()
