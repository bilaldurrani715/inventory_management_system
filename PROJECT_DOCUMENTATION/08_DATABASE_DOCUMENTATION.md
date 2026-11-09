# 08. Complete Database & Relational Data Architecture

This document provides an exhaustive technical specification of the application's data tier, covering all 32 local SQLite tables, migration history from Version 1 to Version 34, synchronization metadata, entity relationships, constraints, indices, and transactional boundaries.

---

## 1. Relational Architecture Overview (Mermaid ERD)

```mermaid
erDiagram
    businesses ||--o{ users : "employs"
    businesses ||--o{ business_settings : "configures"
    businesses ||--o{ business_features : "enables"
    businesses ||--o{ parties : "trades_with"
    businesses ||--o{ products : "inventories"
    businesses ||--o{ transactions : "records"
    businesses ||--o{ bank_accounts : "owns"
    businesses ||--o{ investors : "partners_with"
    businesses ||--o{ qarza_persons : "loans_to"
    businesses ||--o{ direct_sales : "brokers"
    businesses ||--o{ accounts : "charts"

    parties ||--o{ transactions : "initiates"
    parties ||--o{ stock_batches : "supplies"
    parties ||--o{ direct_sales : "participates"

    products ||--o{ stock_batches : "batched_into"
    products ||--o{ transaction_items : "sold_in"
    products ||--o{ product_materials : "composed_of"
    products ||--o{ stock_adjustments : "audited_by"
    products ||--o{ product_custom_values : "has_attributes"
    products ||--o{ product_units : "converted_by"

    transactions ||--o{ transaction_items : "contains"
    transactions ||--o{ transaction_charges : "bears"
    transactions ||--o{ payment_details : "settled_by"
    transactions ||--o{ cash_entries : "generates_cash"
    transactions ||--o{ journal_entries : "posts_accounting"

    stock_batches ||--o{ transaction_items : "fulfills"
    investors ||--o{ investor_transactions : "funds"
    investors ||--o{ stock_batches : "finances"

    bank_accounts ||--o{ bank_transactions : "logs"
    qarza_persons ||--o{ qarza_transactions : "borrows"

    accounts ||--o{ journal_lines : "classifies"
    journal_entries ||--o{ journal_lines : "itemizes"
```

---

## 2. Universal Synchronization & Audit Pattern

Every syncable table in the SQLite database strictly adheres to the **`$_syncColumns`** standard to enable multi-device conflict resolution and cloud reconciliation:

| Column Name | Data Type | Default | Description |
|---|---|---|---|
| `uuid` | `TEXT UNIQUE` | `UUIDv4` | Global immutable identity across all distributed client devices and PostgreSQL. |
| `is_synced` | `INTEGER` | `0` | `0` = Local modification pending cloud upload; `1` = Synchronized and confirmed by cloud. |
| `updated_at` | `TEXT` | `ISO8601` | Timestamp of last local or remote update used for Last-Write-Wins (LWW) conflict arbitration. |
| `is_deleted` | `INTEGER` | `0` | Soft-deletion flag: `0` = Active record; `1` = Soft-deleted (preserved for audit trails & sync replication). |

---

## 3. Database Schema Dictionary (32 Tables)

### 3.1. Core Business & Multi-Tenant Entities

#### 1. `businesses`
- **Purpose**: Defines business entities, branches, and retail outlets.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `user_id`: `INTEGER` (Owner reference)
  - `user_uuid`: `TEXT`
  - `name`: `TEXT NOT NULL`
  - `phone`: `TEXT`
  - `secondary_phone`: `TEXT`
  - `address`: `TEXT`
  - `ntn`: `TEXT`
  - `currency_symbol`: `TEXT DEFAULT 'Rs.'`
  - `thermal_printer_width`: `TEXT DEFAULT '80mm'`
  - `created_at`: `TEXT`
  - `updated_at`: `TEXT`
  - `is_synced`: `INTEGER DEFAULT 0`
  - `is_deleted`: `INTEGER DEFAULT 0`

#### 2. `business_settings`
- **Purpose**: Configuration metadata, invoice template selections, and security keys.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `invoice_template`: `TEXT DEFAULT 'standard'`
  - `secret_password`: `TEXT` (Administrative secret authorization code)
  - `terms_and_conditions`: `TEXT`
  - `footer_note`: `TEXT`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 3. `business_features`
- **Purpose**: Dynamic feature flag switches per business branch.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `feature_name`: `TEXT NOT NULL`
  - `enabled`: `INTEGER NOT NULL DEFAULT 0`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 4. `users`
- **Purpose**: System operators, branch administrators, and salesmen.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE` (Maps 1:1 to Supabase `auth.users.id`)
  - `email`: `TEXT`
  - `name`: `TEXT`
  - `phone`: `TEXT`
  - `password`: `TEXT` (Encrypted / Hashed local password)
  - `role`: `TEXT DEFAULT 'SUPER_ADMIN'` (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`)
  - `assigned_business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `assigned_business_uuid`: `TEXT`
  - `secret_password`: `TEXT`
  - `is_blocked`: `INTEGER DEFAULT 0` (Real-time remote lockout switch)
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

---

### 3.2. Commercial Parties & Khata Ledger

#### 5. `parties`
- **Purpose**: Customers and Suppliers trade directory with running Khata balances.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `name`: `TEXT NOT NULL`
  - `phone`: `TEXT`
  - `address`: `TEXT`
  - `type`: `TEXT CHECK(type IN ('customer', 'supplier'))`
  - `balance`: `REAL NOT NULL DEFAULT 0.0` (Running receivable if customer; payable if supplier)
  - `opening_balance`: `REAL NOT NULL DEFAULT 0.0`
  - `credit_limit`: `REAL DEFAULT 0.0`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`
- **Indexes**: `CREATE INDEX idx_parties_business_type ON parties(business_id, type, is_deleted);`

---

### 3.3. Product Master, Batches, BOM & Adjustments

#### 6. `products`
- **Purpose**: Master product catalog with pricing and aggregated warehouse stock.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `name`: `TEXT NOT NULL`
  - `unit`: `TEXT NOT NULL DEFAULT 'PCS'`
  - `sale_price`: `REAL NOT NULL DEFAULT 0.0`
  - `cost_price`: `REAL NOT NULL DEFAULT 0.0`
  - `stock`: `REAL NOT NULL DEFAULT 0.0` (Cached aggregate of all active `stock_batches.remaining_qty`)
  - `reserved_qty`: `REAL NOT NULL DEFAULT 0.0` (Locked stock for advance orders)
  - `barcode`: `TEXT`
  - `category`: `TEXT`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`
- **Indexes**: `CREATE INDEX idx_products_barcode ON products(barcode);`

#### 7. `stock_batches`
- **Purpose**: Physical inventory batches tracking procurement cost, remaining stock, and origin.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `batch_no`: `TEXT NOT NULL`
  - `purchase_rate`: `REAL NOT NULL DEFAULT 0.0`
  - `initial_qty`: `REAL NOT NULL DEFAULT 0.0`
  - `remaining_qty`: `REAL NOT NULL DEFAULT 0.0`
  - `supplier_id`: `INTEGER` (FK $\to$ `parties.id`)
  - `investor_id`: `INTEGER` (FK $\to$ `investors.id`)
  - `source_transaction_id`: `INTEGER` (FK $\to$ `transactions.id`)
  - `expiry_date`: `TEXT`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`
- **Indexes**: `CREATE INDEX idx_batches_product_remaining ON stock_batches(product_id, remaining_qty, is_deleted);`

#### 8. `stock_adjustments`
- **Purpose**: Permanent audit log of physical stock counts, zero-out events, and manual corrections.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `batch_id`: `INTEGER` (FK $\to$ `stock_batches.id`)
  - `adjustment_type`: `TEXT NOT NULL` (`ADD`, `REDUCE`, `ZERO_OUT`)
  - `quantity`: `REAL NOT NULL`
  - `previous_stock`: `REAL NOT NULL`
  - `new_stock`: `REAL NOT NULL`
  - `reason`: `TEXT NOT NULL`
  - `user_id`: `INTEGER`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 9. `product_materials`
- **Purpose**: Bill of Materials (BOM) raw material composition linking parent product to constituent materials.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `parent_product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `material_product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `quantity`: `REAL NOT NULL DEFAULT 1.0` (Units of raw material consumed per 1 unit of parent)
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 10. `product_units`
- **Purpose**: Packaging conversion rules (e.g. 1 Carton = 12 Pieces).
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `unit_name`: `TEXT NOT NULL`
  - `conversion_factor`: `REAL NOT NULL DEFAULT 1.0`
  - `sale_price`: `REAL`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 11. `product_custom_fields` & 12. `product_custom_values`
- **Purpose**: User-defined attributes per product (e.g. Size, Color, Grade, Engine Model).
- **Columns (`product_custom_fields`)**: `id`, `uuid`, `business_id`, `field_name`, `field_type`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.
- **Columns (`product_custom_values`)**: `id`, `uuid`, `product_id`, `field_id`, `value`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

---

### 3.4. Commercial Transactions & Line Items

#### 13. `transactions`
- **Purpose**: Master invoice headers for Sales, Purchases, Sales Returns, and Purchase Returns.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER` (FK $\to$ `businesses.id`)
  - `party_id`: `INTEGER` (FK $\to$ `parties.id`)
  - `type`: `TEXT CHECK(type IN ('sale', 'purchase', 'sale_return', 'purchase_return', 'cash'))`
  - `bill_no`: `TEXT NOT NULL`
  - `total`: `REAL NOT NULL` (Grand total invoice amount)
  - `salesman`: `TEXT`
  - `sale_mode`: `TEXT CHECK(sale_mode IN ('DIRECT', 'RESERVED')) DEFAULT 'DIRECT'`
  - `sale_status`: `TEXT CHECK(sale_status IN ('RESERVED', 'COMPLETED')) DEFAULT 'COMPLETED'`
  - `release_date`: `TEXT`
  - `transaction_date`: `TEXT NOT NULL`
  - `created_at`: `TEXT NOT NULL`
  - `updated_at`: `TEXT`
  - `is_synced`: `INTEGER DEFAULT 0`
  - `is_deleted`: `INTEGER DEFAULT 0`
- **Indexes**: `CREATE INDEX idx_transactions_bill_no ON transactions(business_id, bill_no, is_deleted);`

#### 14. `transaction_items`
- **Purpose**: Line items belonging to commercial transaction invoices.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `transaction_id`: `INTEGER NOT NULL` (FK $\to$ `transactions.id`)
  - `product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `batch_id`: `INTEGER` (FK $\to$ `stock_batches.id`, NULL if unallocated reserved order)
  - `quantity`: `REAL NOT NULL`
  - `base_quantity`: `REAL NOT NULL`
  - `sale_unit`: `TEXT`
  - `base_unit`: `TEXT`
  - `price`: `REAL NOT NULL`
  - `cost_rate`: `REAL DEFAULT 0.0`
  - `unit_length`: `REAL DEFAULT 1.0`
  - `weight_per_unit`: `REAL DEFAULT 1.0`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 15. `transaction_charges`
- **Purpose**: Inbound/outbound freight, transport, labour, and loading charges attached to an invoice.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER`
  - `transaction_id`: `INTEGER NOT NULL` (FK $\to$ `transactions.id`)
  - `type`: `TEXT NOT NULL` (`transport`, `labour`, `other`)
  - `amount`: `REAL NOT NULL`
  - `borne_by`: `TEXT DEFAULT 'company'` (`company` vs `supplier`)
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 16. `stock_transactions`
- **Purpose**: Stock movement ledger recording inventory directional deltas.
- **Columns**: `id`, `uuid`, `business_id`, `product_id`, `transaction_id`, `type` (`in`/`out`), `quantity`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

---

### 3.5. Liquidity, Cash Book & Banking

#### 17. `cash_entries`
- **Purpose**: Physical cash drawer inflows and outflows.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER`
  - `transaction_id`: `INTEGER` (Optional FK $\to$ `transactions.id`)
  - `payment_detail_id`: `INTEGER` (FK $\to$ `payment_details.id`)
  - `type`: `TEXT CHECK(type IN ('in', 'out'))`
  - `source`: `TEXT` (`sale`, `purchase`, `party_payment`, `expense`, `transfer`, `qarza`, `investor`)
  - `amount`: `REAL NOT NULL`
  - `note`: `TEXT`
  - `date`: `TEXT`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 18. `payment_details`
- **Purpose**: Invoice settlement splits (how much was paid in cash/bank vs charged to credit).
- **Columns**: `id`, `uuid`, `business_id`, `transaction_id`, `amount`, `payment_type` (`cash`/`bank`/`credit`), `bank_name`, `account_no`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 19. `bank_accounts`
- **Purpose**: Corporate bank account profiles.
- **Columns**: `id`, `uuid`, `business_id`, `bank_name`, `account_title`, `account_number`, `branch`, `balance`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 20. `bank_transactions`
- **Purpose**: Bank ledger transaction lines.
- **Columns**: `id`, `uuid`, `business_id`, `account_id`, `type` (`DEPOSIT`, `WITHDRAWAL`, `TRANSFER_IN`, `TRANSFER_OUT`), `amount`, `balance_after`, `description`, `date`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 21. `cash_ledger`
- **Purpose**: Historical running balance cash audit mirror.
- **Columns**: `id`, `uuid`, `business_id`, `ref_type`, `ref_id`, `debit`, `credit`, `balance`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

---

### 3.6. Formal Double-Entry Bookkeeping Ledger

#### 22. `accounts`
- **Purpose**: Chart of Accounts (Assets, Liabilities, Income, Expenses, Equity).
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER`
  - `name`: `TEXT NOT NULL`
  - `type`: `TEXT NOT NULL` (`asset`, `liability`, `income`, `expense`, `equity`)
  - `ref_type`: `TEXT` (`system`, `party`, `bank`, `expense`)
  - `ref_id`: `INTEGER`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 23. `journal_entries`
- **Purpose**: Master accounting transaction headers for double-entry ledger.
- **Columns**: `id`, `uuid`, `business_id`, `date`, `description`, `source`, `source_id`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 24. `journal_lines`
- **Purpose**: Debit and credit legs of a double-entry journal entry.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `journal_entry_id`: `INTEGER NOT NULL` (FK $\to$ `journal_entries.id`)
  - `account_id`: `INTEGER NOT NULL` (FK $\to$ `accounts.id`)
  - `debit`: `REAL NOT NULL DEFAULT 0.0`
  - `credit`: `REAL NOT NULL DEFAULT 0.0`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

---

### 3.7. Operational Expenses & Specialty Modules

#### 25. `expenses`
- **Purpose**: Daily business operational expenditures.
- **Columns**: `id`, `uuid`, `business_id`, `title`, `amount`, `date`, `notes`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 26. `direct_sales`
- **Purpose**: Brokerage and pass-through drop-shipping sales without warehouse stock.
- **Columns**:
  - `id`: `INTEGER PRIMARY KEY AUTOINCREMENT`
  - `uuid`: `TEXT UNIQUE`
  - `business_id`: `INTEGER`
  - `supplier_id`: `INTEGER NOT NULL` (FK $\to$ `parties.id`)
  - `customer_id`: `INTEGER NOT NULL` (FK $\to$ `parties.id`)
  - `product_id`: `INTEGER NOT NULL` (FK $\to$ `products.id`)
  - `quantity`: `INTEGER NOT NULL`
  - `buy_rate`: `REAL NOT NULL`
  - `sale_rate`: `REAL NOT NULL`
  - `total_buy`: `REAL NOT NULL`
  - `total_sale`: `REAL NOT NULL`
  - `profit`: `REAL NOT NULL`
  - `bank_account_id`: `INTEGER`
  - `date`: `TEXT NOT NULL`
  - `created_at`, `updated_at`, `is_synced`, `is_deleted`

#### 27. `investors` & 28. `investor_transactions`
- **Purpose**: External capital financiers and profit distributions.
- **Columns (`investors`)**: `id`, `uuid`, `business_id`, `name`, `phone`, `balance`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.
- **Columns (`investor_transactions`)**: `id`, `uuid`, `investor_id`, `type` (`INVESTMENT`, `WITHDRAWAL`, `PROFIT`, `LOSS`), `amount`, `note`, `date`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 29. `qarza_persons` & 30. `qarza_transactions`
- **Purpose**: Personal and commercial loan management.
- **Columns (`qarza_persons`)**: `id`, `uuid`, `business_id`, `name`, `phone`, `cnic`, `type` (`GIVE`, `GET`), `balance`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.
- **Columns (`qarza_transactions`)**: `id`, `uuid`, `business_id`, `person_id`, `type` (`GIVE`, `RETURN`, `TAKE`, `REPAY`), `amount`, `payment_method` (`CASH`, `BANK`), `bank_account_id`, `note`, `date`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 31. `devices`
- **Purpose**: Registered terminal hardware identifiers for multi-terminal sync.
- **Columns**: `id`, `uuid`, `device_id`, `device_name`, `last_synced_at`, `created_at`, `updated_at`, `is_synced`, `is_deleted`.

#### 32. `app_settings`
- **Purpose**: Key-value table for terminal-local configuration flags (e.g. `password`, `is_first_run`).
- **Columns**: `key TEXT PRIMARY KEY`, `value TEXT`.

---

## 4. SQLite Schema Migration History (v1 to v34)

The database version is managed in `DatabaseHelper` via `_dbVersion = 34`. Below is the incremental migration log executed during `onUpgrade`:

- **v1–v10**: Initial relational tables: `users`, `businesses`, `parties`, `products`, `transactions`, `transaction_items`, `cash_entries`.
- **v11**: Introduction of sync architecture: added `uuid`, `is_synced`, `updated_at`, `is_deleted` across all existing tables.
- **v12–v14**: Added `stock_batches` and batch-level stock depletion logic.
- **v15–v16**: Created `transaction_charges` table for transport and labour tracking.
- **v17–v19**: Introduced `direct_sales` table for brokerage and pass-through sales.
- **v20–v22**: Introduced `product_units` and `product_materials` (BOM raw material consumption).
- **v23–v25**: Added `business_settings` and `business_features` tables for dynamic per-branch feature flags.
- **v26–v28**: Implemented banking module: `bank_accounts` and `bank_transactions`.
- **v29–v30**: Implemented `investors` and `investor_transactions` module.
- **v31–v32**: Implemented `qarza_persons` and `qarza_transactions` (Personal Loan system).
- **v33**: Added `stock_adjustments` table for warehouse discrepancy auditing.
- **v34**: Upgraded `users` table schema: added `assigned_business_id`, `assigned_business_uuid`, `secret_password`, and `is_blocked` for real-time security watcher enforcement.

