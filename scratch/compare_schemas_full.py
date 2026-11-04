import json
import sqlite3
import re

# Load Supabase columns from step 565
with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\cdc786be-2503-4d51-ae3e-7927e7e4f95d\.system_generated\steps\579\output.txt', 'r', encoding='utf-8') as f:
    raw = json.load(f)

res = raw['result']
match = re.search(r'\[\s*\{.*\}\s*\]', res, re.DOTALL)
supa_cols = json.loads(match.group(0))

supa_schema = {}
for row in supa_cols:
    t = row['table_name']
    c = row['column_name']
    if t not in supa_schema:
        supa_schema[t] = {}
    supa_schema[t][c] = row

# Load local SQLite columns
conn = sqlite3.connect(r'C:\Users\durrani\OneDrive\Documents\inventory.db')
cur = conn.cursor()
cur.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")
local_tables = [r[0] for r in cur.fetchall()]

local_schema = {}
for t in local_tables:
    cur.execute(f'PRAGMA table_info("{t}")')
    local_schema[t] = {r[1]: {'type': r[2], 'notnull': r[3], 'dflt': r[4], 'pk': r[5]} for r in cur.fetchall()}

conn.close()

print("==================================================")
print("COMPREHENSIVE SCHEMA COMPARISON: LOCAL VS SUPABASE")
print("==================================================")

local_tables_set = set(local_schema.keys())
supa_tables_set = set(supa_schema.keys())

print(f"\nLocal Table Count:    {len(local_tables_set)}")
print(f"Supabase Table Count: {len(supa_tables_set)}")

missing_in_supa_tables = local_tables_set - supa_tables_set
missing_in_local_tables = supa_tables_set - local_tables_set

print(f"\nTables in Local but NOT in Supabase ({len(missing_in_supa_tables)}):")
for t in sorted(missing_in_supa_tables):
    print(f"  - {t}")

print(f"\nTables in Supabase but NOT in Local ({len(missing_in_local_tables)}):")
for t in sorted(missing_in_local_tables):
    print(f"  - {t}")

print("\n--- COLUMN LEVEL DIFFERENCES ---")
# Check columns in local missing in Supabase
cols_missing_in_supa = {}
cols_missing_in_local = {}

# Also note: Supabase tables usually have uuid foreign keys e.g. business_uuid, party_uuid
# Local SQLite tables have integer foreign keys e.g. business_id, party_id, plus uuid column
for t in sorted(local_tables_set & supa_tables_set):
    l_cols = set(local_schema[t].keys())
    s_cols = set(supa_schema[t].keys())
    
    # In local SQLite, 'id' is local autoincrement primary key.
    # What columns are in local but not Supabase?
    missing_in_s = l_cols - s_cols - {'id'}
    if missing_in_s:
        cols_missing_in_supa[t] = missing_in_s
        
    # What columns are in Supabase but not in local?
    # Exclude Supabase relational uuid columns that local stores as int id
    missing_in_l = s_cols - l_cols
    if missing_in_l:
        cols_missing_in_local[t] = missing_in_l

print("\nColumns in Local DB that are MISSING in Supabase:")
if cols_missing_in_supa:
    for t, cols in cols_missing_in_supa.items():
        print(f"  [{t}]: {sorted(list(cols))}")
else:
    print("  None!")

print("\nColumns in Supabase that are MISSING in Local DB:")
if cols_missing_in_local:
    for t, cols in cols_missing_in_local.items():
        print(f"  [{t}]: {sorted(list(cols))}")
else:
    print("  None!")
