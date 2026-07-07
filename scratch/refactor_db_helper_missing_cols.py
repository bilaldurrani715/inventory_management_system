import sys

path = 'lib/data/database/database_helper.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# 1. Update CREATE TABLE
old_create = """      CREATE TABLE business_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        invoice_prefix TEXT,
          phone TEXT,
          address TEXT,
        invoice_footer TEXT,
        secret_password TEXT,
        invoice_template TEXT DEFAULT 'Standard',
        $_syncColumns
      )"""
new_create = """      CREATE TABLE business_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        invoice_prefix TEXT,
          phone TEXT,
          address TEXT,
        invoice_footer TEXT,
        secret_password TEXT,
        invoice_template TEXT DEFAULT 'Standard',
        currency TEXT DEFAULT 'PKR',
        tax_enabled INTEGER DEFAULT 0,
        tax_percentage REAL DEFAULT 0.0,
        $_syncColumns
      )"""
c = c.replace(old_create, new_create)

# 2. Update migration
old_migration = """    if (oldVersion < 17) {
      await _addColumnIfMissing(db, 'business_settings', 'invoice_template', 'TEXT DEFAULT \\'Standard\\'');
    }
  }"""
new_migration = """    if (oldVersion < 17) {
      await _addColumnIfMissing(db, 'business_settings', 'invoice_template', 'TEXT DEFAULT \\'Standard\\'');
      await _addColumnIfMissing(db, 'business_settings', 'currency', 'TEXT DEFAULT \\'PKR\\'');
      await _addColumnIfMissing(db, 'business_settings', 'tax_enabled', 'INTEGER DEFAULT 0');
      await _addColumnIfMissing(db, 'business_settings', 'tax_percentage', 'REAL DEFAULT 0.0');
    }
  }"""
c = c.replace(old_migration, new_migration)

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

print("Updated database_helper.dart with missing columns")
