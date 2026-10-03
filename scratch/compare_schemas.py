import json
import re

with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\2d00b16f-a70c-467d-8575-0f4ea87c16c4\.system_generated\steps\21\output.txt', 'r', encoding='utf-8') as f:
    supabase_data = json.load(f)

supa_tables = {}
for t in supabase_data.get('tables', []):
    tname = t['name'].replace('public.', '')
    supa_tables[tname] = {c['name']: c for c in t.get('columns', [])}

with open(r'd:\RND projects\StudioProjects\inventory_management_system\full_supabase_schema.sql', 'r', encoding='utf-8') as f:
    full_sql = f.read()

# Also let's check database_helper.dart for any extra tables / columns
with open(r'd:\RND projects\StudioProjects\inventory_management_system\lib\data\database\database_helper.dart', 'r', encoding='utf-8') as f:
    db_helper = f.read()

create_blocks = re.findall(r'CREATE TABLE IF NOT EXISTS\s+(\w+)\s*\((.*?)\);', full_sql, re.DOTALL | re.IGNORECASE)

expected_tables = {}
for tname, body in create_blocks:
    cols = []
    for line in body.split('\n'):
        line = line.strip().rstrip(',')
        if not line or line.startswith('--') or line.startswith('//'):
            continue
        if line.upper().startswith(('FOREIGN KEY', 'CHECK', 'PRIMARY KEY (', 'CONSTRAINT')):
            continue
        parts = line.split()
        if parts:
            cname = parts[0].strip('"`')
            cols.append((cname, ' '.join(parts[1:])))
    expected_tables[tname] = cols

print(f"Total tables defined in full schema: {len(expected_tables)}")
print(f"Total tables in current Supabase: {len(supa_tables)}")

missing_tables = [t for t in expected_tables if t not in supa_tables]
print("\nMissing tables in Supabase:", missing_tables)

print("\n--- Column differences in existing tables ---")
missing_cols_total = {}
for tname, cols in expected_tables.items():
    if tname not in supa_tables:
        continue
    s_cols = supa_tables[tname]
    missing = []
    for cname, ctype in cols:
        if cname not in s_cols:
            missing.append((cname, ctype))
    if missing:
        missing_cols_total[tname] = missing
        print(f"Table [{tname}] is missing columns: {missing}")

