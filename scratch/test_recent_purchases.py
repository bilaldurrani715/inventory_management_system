import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()

cleanQuery = ''
isSearching = False
businessId = 2

txSubQuery = '''
    SELECT * FROM transactions 
    WHERE type = 'purchase' AND is_deleted = 0 AND business_id = ?
    ORDER BY id DESC LIMIT 50
'''
queryArgs = [businessId]

query = f'''
    SELECT
      t.id                    AS transaction_id,
      t.bill_no               AS bill_no,
      t.total                 AS total,
      t.salesman              AS salesman,
      t.created_at            AS created_at,
      t.discount              AS discount,
      t.discount_percent      AS discount_percent,
      (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) AS paid_amount,
      (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM transaction_charges WHERE transaction_id = t.id) AS charges,

      t.party_id              AS party_id,
      pr.name                 AS party_name,
      pr.phone                AS party_phone,
      pr.address              AS party_address,
      pr.balance              AS party_balance,

      ti.id                   AS item_id,
      p.name                  AS product_name,
      ti.quantity             AS quantity,
      ti.base_quantity        AS base_quantity,
      ti.sale_unit            AS sale_unit,
      ti.base_unit            AS base_unit,
      ti.price                AS price,

      sb.container_no         AS container_no,
      pd.payment_date         AS payment_date,
      COALESCE(t.transaction_date, pd.payment_date, t.created_at) AS display_date

    FROM (
      {txSubQuery}
    ) t

    LEFT JOIN parties pr
      ON pr.id = t.party_id

    JOIN transaction_items ti
      ON ti.transaction_id = t.id AND ti.is_deleted = 0

    JOIN products p
      ON p.id = ti.product_id

    LEFT JOIN stock_batches sb
      ON sb.id = ti.batch_id

    LEFT JOIN (
      SELECT transaction_id, MAX(payment_date) AS payment_date
      FROM payment_details
      WHERE is_deleted = 0
      GROUP BY transaction_id
    ) pd
    ON pd.transaction_id = t.id

    ORDER BY t.id DESC
'''

c.execute(query, queryArgs)
rows = c.fetchall()
print(f'Rows returned by recentPurchases for business 2: {len(rows)}')
if rows:
    print('First row:', rows[0])
else:
    # Find out why 0 rows!
    print('Testing why 0 rows...')
    c.execute(txSubQuery, queryArgs)
    txs = c.fetchall()
    print('Transactions in subquery:', len(txs))

    c.execute('SELECT count(*) FROM transaction_items ti JOIN transactions t ON t.id = ti.transaction_id WHERE t.business_id = 2 AND t.type = "purchase"')
    print('Transaction items for purchases:', c.fetchone()[0])

    c.execute('''
        SELECT ti.id, ti.transaction_id, ti.product_id, p.id, p.name 
        FROM transaction_items ti
        JOIN transactions t ON t.id = ti.transaction_id
        LEFT JOIN products p ON p.id = ti.product_id
        WHERE t.business_id = 2 AND t.type = "purchase"
        LIMIT 10
    ''')
    print('Sample items with products:', c.fetchall())

conn.close()
