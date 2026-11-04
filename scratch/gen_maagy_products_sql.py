import sqlite3

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
c = conn.cursor()
c.execute('''SELECT uuid, name, unit, sale_price, cost_price, stock, reserved_qty, updated_at, is_deleted, sub_unit, conversion_rate, is_sub_unit_enabled, is_manufactured 
             FROM products WHERE business_id = 1''')
rows = c.fetchall()

sql_values = []
for r in rows:
    uuid, name, unit, sale_price, cost_price, stock, reserved_qty, updated_at, is_deleted, sub_unit, conversion_rate, is_sub_unit_enabled, is_manufactured = r
    val = f"('{uuid}', '13049779-731f-46b3-a136-3aeea1589874', '{name}', '{unit}', {sale_price or 0}, {cost_price or 0}, {stock or 0}, {reserved_qty or 0}, '{updated_at}', {is_deleted or 0}, '{sub_unit or ''}', {conversion_rate or 1}, {is_sub_unit_enabled or 0}, {is_manufactured or 0})"
    sql_values.append(val)

sql = f"""INSERT INTO products (uuid, business_uuid, name, unit, sale_price, cost_price, stock, reserved_qty, updated_at, is_deleted, sub_unit, conversion_rate, is_sub_unit_enabled, is_manufactured)
VALUES
{','.join(sql_values)}
ON CONFLICT (uuid) DO UPDATE SET
  name = EXCLUDED.name,
  business_uuid = EXCLUDED.business_uuid,
  unit = EXCLUDED.unit,
  sale_price = EXCLUDED.sale_price,
  cost_price = EXCLUDED.cost_price,
  stock = EXCLUDED.stock;
"""

with open('scratch/insert_maagy_products.sql', 'w', encoding='utf-8') as f:
    f.write(sql)
print("Done writing scratch/insert_maagy_products.sql")
conn.close()
