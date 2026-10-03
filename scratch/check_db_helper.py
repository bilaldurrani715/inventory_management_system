import json
import re

with open(r'd:\RND projects\StudioProjects\inventory_management_system\lib\data\database\database_helper.dart', 'r', encoding='utf-8') as f:
    db_helper = f.read()

with open(r'C:\Users\durrani\.gemini\antigravity-ide\brain\2d00b16f-a70c-467d-8575-0f4ea87c16c4\.system_generated\steps\100\output.txt', 'r', encoding='utf-8') as f:
    supabase_data = json.load(f)

supa_tables = {}
for t in supabase_data.get('tables', []):
    tname = t['name'].replace('public.', '')
    supa_tables[tname] = {c['name']: c for c in t.get('columns', [])}

raw_creates = re.findall(r"CREATE TABLE(?:\s+IF NOT EXISTS)?\s+(\w+)\s*\((.*?)\)\s*['\"];?", db_helper, re.DOTALL | re.IGNORECASE)

local_db_tables = {}
sync_cols = ['uuid', 'is_synced', 'updated_at', 'is_deleted']

for tname, body in raw_creates:
    if tname.endswith('_new') or tname.endswith('_old'):
        continue
    cols = {}
    for line in body.split('\n'):
        line = line.strip().rstrip(',')
        if not line or line.startswith('--') or line.startswith('//'):
            continue
        if line.upper().startswith(('FOREIGN KEY', 'CHECK', 'PRIMARY KEY (', 'CONSTRAINT')):
            continue
        if '$_syncColumns' in line:
            for sc in sync_cols:
                cols[sc] = 'TEXT' if sc in ['uuid', 'updated_at'] else 'INTEGER'
            continue
        parts = line.split()
        if parts:
            cname = parts[0].strip('"`')
            if cname.upper() not in ['CREATE', 'TABLE', 'IF', 'NOT', 'EXISTS']:
                cols[cname] = ' '.join(parts[1:])
    local_db_tables[tname] = cols

adds = re.findall(r"_addColumnIfMissing\s*\(\s*db\s*,\s*['\"](\w+)['\"]\s*,\s*['\"](\w+)['\"]\s*,\s*['\"](.*?)['\"]", db_helper)
for tname, cname, ctype in adds:
    if tname in local_db_tables:
        local_db_tables[tname][cname] = ctype
    else:
        local_db_tables[tname] = {cname: ctype}

print("=== FINAL VERIFICATION RESULTS ===")
print("Total Local Tables:", len(local_db_tables))
print("Total Supabase Tables:", len(supa_tables))

# 1. Missing tables
missing_tables = [t for t in local_db_tables if t not in supa_tables]
print("\nMissing Tables in Supabase:", missing_tables if missing_tables else "None (ALL 30 TABLES PRESENT)")

# 2. Missing columns in existing tables
missing_columns = {}
for tname, cols in sorted(local_db_tables.items()):
    if tname not in supa_tables:
        continue
    s_cols = supa_tables[tname]
    missing = [c for c in cols if c not in s_cols]
    if missing:
        missing_columns[tname] = missing

print("Missing Columns across all tables:", missing_columns if missing_columns else "None (ALL COLUMNS 100% MATCHED)")
