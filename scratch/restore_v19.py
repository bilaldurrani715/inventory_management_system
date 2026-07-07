import re
import os

path = 'lib/data/database/database_helper.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Make sure we don't duplicate
if 'static const int _dbVersion = 19;' not in content:
    # 1. Update version to 19
    content = re.sub(r'static const int _dbVersion = \d+;', 'static const int _dbVersion = 19;', content)
    
    # 2. Update CREATE TABLE business_settings
    # Find the current CREATE TABLE business_settings and replace it with the final one
    old_create = re.search(r'CREATE TABLE business_settings \((.*?)\)', content, re.DOTALL)
    if old_create:
        new_create = """CREATE TABLE business_settings (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          business_id INTEGER,
          invoice_prefix TEXT,
          phone TEXT,
          address TEXT,
          invoice_footer TEXT,
          secret_password TEXT,
          invoice_template TEXT DEFAULT 'Standard',
          logo_path TEXT,
          currency TEXT DEFAULT 'PKR',
          tax_percentage REAL DEFAULT 0,
          tax_enabled INTEGER DEFAULT 0,
          show_custom_details INTEGER DEFAULT 1,
          date_format TEXT DEFAULT 'dd-MM-yyyy',
          $_syncColumns
        )"""
        content = content.replace(old_create.group(0), new_create)
    
    # 3. Add migrations for v15, 16, 17, 18, 19
    migrations = """
    if (oldVersion < 15) {
      await _addColumnIfMissing(db, 'transactions', 'discount', 'REAL DEFAULT 0');
      await _addColumnIfMissing(db, 'transaction_items', 'discount', 'REAL DEFAULT 0');
    }
    
    if (oldVersion < 16) {
      await _addColumnIfMissing(db, 'business_settings', 'secret_password', 'TEXT');
    }
    
    if (oldVersion < 17) {
      await _addColumnIfMissing(db, 'business_settings', 'invoice_template', "TEXT DEFAULT 'Standard'");
      await _addColumnIfMissing(db, 'business_settings', 'currency', "TEXT DEFAULT 'PKR'");
      await _addColumnIfMissing(db, 'business_settings', 'tax_enabled', 'INTEGER DEFAULT 0');
      await _addColumnIfMissing(db, 'business_settings', 'tax_percentage', 'REAL DEFAULT 0.0');
    }

    if (oldVersion < 18) {
      await db.execute('ALTER TABLE parties ADD COLUMN address TEXT');
    }

    if (oldVersion < 19) {
      await _addColumnIfMissing(db, 'business_settings', 'show_custom_details', 'INTEGER DEFAULT 1');
    }
"""
    # Insert before the end of _onUpgrade
    if 'if (oldVersion < 15)' not in content:
        # Find where to insert (maybe right after oldVersion < 14 block or at the end of _onUpgrade)
        # Let's find "if (oldVersion < 11)"
        if 'if (oldVersion < 11)' in content:
            content = content.replace('if (oldVersion < 11) {', migrations + '\n    if (oldVersion < 11) {')
        else:
            print("Could not find insertion point for migrations.")

    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)
    print("Successfully restored database_helper.dart to v19.")
else:
    print("Already at version 19.")
