import sqlite3
import json
import re

with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\a9de0ef6-588e-4d3f-8329-297453053a4a\.system_generated\steps\247\output.txt', 'r', encoding='utf-8') as f:
    outer = json.load(f)

res_str = outer['result']
match = re.search(r'\[\s*\{.*\}\s*\]', res_str, re.DOTALL)
if match:
    supa_cols_list = json.loads(match.group(0))
else:
    raise Exception("Could not parse inner JSON")

supa_schema = {}
for item in supa_cols_list:
    t = item['table_name']
    c = item['column_name']
    if t not in supa_schema:
        supa_schema[t] = set()
    supa_schema[t].add(c)

conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()
cur.execute("SELECT name FROM sqlite_master WHERE type='table'")
local_tables = [r[0] for r in cur.fetchall() if r[0] != 'sqlite_sequence']

local_schema = {}
for t in local_tables:
    cur.execute(f"PRAGMA table_info({t})")
    cols = {r[1] for r in cur.fetchall()}
    local_schema[t] = cols

print("================================================================")
print("SUPABASE VS LOCAL DATABASE COMPARISON REPORT")
print("================================================================")
print(f"Total Local Tables:    {len(local_schema)}")
print(f"Total Supabase Tables: {len(supa_schema)}")

# 1. Missing tables
missing_in_supa = [t for t in local_schema if t not in supa_schema]
missing_in_local = [t for t in supa_schema if t not in local_schema]
print(f"\nTables in Local but NOT in Supabase: {missing_in_supa if missing_in_supa else 'None'}")
print(f"Tables in Supabase but NOT in Local: {missing_in_local if missing_in_local else 'None'}")

# 2. Columns comparison
missing_cols_in_supa = {}
missing_cols_in_local = {}

for t in local_schema:
    if t in supa_schema:
        l_cols = local_schema[t]
        s_cols = supa_schema[t]
        
        diff_supa = l_cols - s_cols - {'id'}
        diff_local = s_cols - l_cols - {'id', 'business_uuid', 'party_uuid', 'customer_uuid', 'supplier_uuid', 'product_uuid', 'transaction_uuid', 'batch_uuid', 'payment_detail_uuid', 'user_id', 'assigned_business_uuid', 'account_uuid', 'journal_entry_uuid', 'ref_uuid', 'investor_uuid', 'source_transaction_uuid', 'person_uuid', 'field_uuid'}
        
        if diff_supa:
            missing_cols_in_supa[t] = list(diff_supa)
        if diff_local:
            missing_cols_in_local[t] = list(diff_local)

print("\n--- COLUMN COMPARISON ---")
print("Columns in Local DB missing in Supabase:")
if missing_cols_in_supa:
    for t, cols in missing_cols_in_supa.items():
        print(f"  {t}: {cols}")
else:
    print("  None (100% matched!)")

print("\nColumns in Supabase missing in Local DB:")
if missing_cols_in_local:
    for t, cols in missing_cols_in_local.items():
        print(f"  {t}: {cols}")
else:
    print("  None (100% matched!)")

conn.close()
