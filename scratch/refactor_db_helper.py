import re

file_path = 'lib/data/database/database_helper.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Update _dbVersion
content = re.sub(r'static const int _dbVersion = 13;', 'static const int _dbVersion = 14;', content)

# 2. Update resetSyncStatus tables
tables_to_add = "      'business_settings',\n      'business_features',\n      'product_custom_fields',\n      'product_custom_values',\n"
content = re.sub(r"('direct_sales',\n\s+'transaction_charges',\n\s+'cash_entries',\n\s+'stock_transactions',\n\s+'product_units',\n\s+'devices',\n\s+'accounts',\n\s+'journal_entries',\n\s+'journal_lines',)", r"\1\n" + tables_to_add, content)

# 3. Update clearLocalDataExceptSettings
content = re.sub(r"('direct_sales',\n\s+'product_units',\n\s+'expenses',)", r"\1\n" + tables_to_add, content)

# 4. Update _healMissingUUIDs
content = re.sub(r"('cash_ledger',\n\s+'direct_sales',\n\s+'transaction_charges',)", r"\1\n" + tables_to_add, content)

# 5. Add to _createCoreTables
new_tables_sql = '''
    await db.execute(\'\'\'
      CREATE TABLE business_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        invoice_prefix TEXT,
        invoice_footer TEXT,
        invoice_template TEXT DEFAULT 'classic',
        logo_path TEXT,
        currency TEXT DEFAULT 'PKR',
        tax_percentage REAL DEFAULT 0,
        tax_enabled INTEGER DEFAULT 0,
        date_format TEXT DEFAULT 'dd-MM-yyyy',
        $_syncColumns
      )
    \'\'\');

    await db.execute(\'\'\'
      CREATE TABLE business_features (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        feature_name TEXT,
        enabled INTEGER DEFAULT 0,
        $_syncColumns
      )
    \'\'\');

    await db.execute(\'\'\'
      CREATE TABLE product_custom_fields (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        business_id INTEGER,
        name TEXT,
        type TEXT,
        is_required INTEGER DEFAULT 0,
        sort_order INTEGER DEFAULT 0,
        $_syncColumns
      )
    \'\'\');

    await db.execute(\'\'\'
      CREATE TABLE product_custom_values (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        field_id INTEGER,
        value TEXT,
        $_syncColumns
      )
    \'\'\');
'''
content = content.replace("await db.execute('''\n      CREATE TABLE businesses (", new_tables_sql + "\n    await db.execute('''\n      CREATE TABLE businesses (")

# 6. Add to _onUpgrade
upgrade_sql = '''
    if (oldVersion < 14) {
      await db.execute(\'\'\'
        CREATE TABLE business_settings (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          business_id INTEGER,
          invoice_prefix TEXT,
          invoice_footer TEXT,
          invoice_template TEXT DEFAULT 'classic',
          logo_path TEXT,
          currency TEXT DEFAULT 'PKR',
          tax_percentage REAL DEFAULT 0,
          tax_enabled INTEGER DEFAULT 0,
          date_format TEXT DEFAULT 'dd-MM-yyyy',
          is_synced INTEGER DEFAULT 0,
          is_deleted INTEGER DEFAULT 0,
          uuid TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      \'\'\');

      await db.execute(\'\'\'
        CREATE TABLE business_features (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          business_id INTEGER,
          feature_name TEXT,
          enabled INTEGER DEFAULT 0,
          is_synced INTEGER DEFAULT 0,
          is_deleted INTEGER DEFAULT 0,
          uuid TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      \'\'\');

      await db.execute(\'\'\'
        CREATE TABLE product_custom_fields (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          business_id INTEGER,
          name TEXT,
          type TEXT,
          is_required INTEGER DEFAULT 0,
          sort_order INTEGER DEFAULT 0,
          is_synced INTEGER DEFAULT 0,
          is_deleted INTEGER DEFAULT 0,
          uuid TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      \'\'\');

      await db.execute(\'\'\'
        CREATE TABLE product_custom_values (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER,
          field_id INTEGER,
          value TEXT,
          is_synced INTEGER DEFAULT 0,
          is_deleted INTEGER DEFAULT 0,
          uuid TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      \'\'\');
    }
'''

content = content.replace("    if (oldVersion < 13) {", upgrade_sql + "\n    if (oldVersion < 13) {")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)
print("Updated database_helper.dart successfully")
