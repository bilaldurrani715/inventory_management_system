import sys

path = 'lib/data/database/database_helper.dart'
with open(path, 'r', encoding='utf-8') as f:
    c = f.read()

# 1. Update version to 17
old_version = "static const int _dbVersion = 16;"
new_version = "static const int _dbVersion = 17;"
c = c.replace(old_version, new_version)

# 2. Add column to CREATE TABLE
old_create = """      CREATE TABLE business_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        invoice_prefix TEXT,
          phone TEXT,
          address TEXT,
        invoice_footer TEXT,
        secret_password TEXT,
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
        $_syncColumns
      )"""
c = c.replace(old_create, new_create)

# 3. Add migration in _onUpgrade
old_migration = """    if (oldVersion < 16) {
      await _addColumnIfMissing(db, 'business_settings', 'secret_password', 'TEXT');
    }
  }"""
new_migration = """    if (oldVersion < 16) {
      await _addColumnIfMissing(db, 'business_settings', 'secret_password', 'TEXT');
    }

    if (oldVersion < 17) {
      await _addColumnIfMissing(db, 'business_settings', 'invoice_template', 'TEXT DEFAULT \\'Standard\\'');
    }
  }"""
c = c.replace(old_migration, new_migration)

with open(path, 'w', encoding='utf-8') as f:
    f.write(c)

print("Updated database_helper.dart")
