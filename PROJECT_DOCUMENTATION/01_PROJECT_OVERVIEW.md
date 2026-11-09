# 01. Project Overview & Architecture Blueprint

## 1. Executive Summary

The **Inventory Management System (IMS)** is an enterprise-grade, offline-first, cross-platform retail, distribution, and wholesale business management software. Built using the Flutter framework with Dart, it operates seamlessly across **Desktop (Windows, macOS, Linux)** and **Mobile (Android, iOS)** platforms.

The application addresses complex trading, accounting, and supply-chain requirements for wholesale and retail merchants, including:
- Multi-tier product inventory with batch tracking and Bill of Materials (BOM) raw-material consumption.
- Dual-mode point of sale (Retail POS with barcode scanning and thermal receipt printing, alongside wholesale Invoicing with party khata / ledger).
- Complete double-entry bookkeeping journal entries, cash book, bank accounts, and automated trial balance generation.
- Customer/Supplier receivables and payables (Khata ledger with aging analysis and WhatsApp statement sharing).
- Specialized business modules: Direct Pass-Through Sales (drop-shipping/brokerage), Reserved Sales (lock stock before release), Investor Capital & Profit Sharing, and Personal/Business Loan Management (Qarza).
- Enterprise controls: Role-Based Access Control (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`), hardware-backed PIN/Biometric security, admin secret password confirmation for sensitive audits, multi-business branch partitioning, and a real-time cloud-managed Remote Kill Switch / Application Control Barrier.

---

## 2. Technology Stack

| Layer | Technology | Details / Library |
|---|---|---|
| **UI Framework** | Flutter SDK (Dart ^3.9.0) | Cross-platform Material 3 responsive UI (Desktop + Mobile edge-to-edge). |
| **Local Database** | SQLite | `sqflite` (Android/iOS) + `sqflite_common_ffi` (Windows/macOS/Linux). Schema version 34. |
| **Cloud Backend & Remote DB** | Supabase (PostgreSQL) | `supabase_flutter` (^2.8.1) via Supabase REST API, RPC calls, and Postgres Change Realtime channels. |
| **State Management** | Provider & ValueNotifier | `provider` (^6.1.5+1) for localized UI state (e.g. `ExpenseProvider`, `LocaleProvider`), combined with `ValueNotifier` for global real-time reactive streams (Sync status, Remote Lockout). |
| **Security & Cryptography** | Hardware Keystore & Biometrics | `flutter_secure_storage` (^9.2.2) for secure token/PIN storage; `local_auth` (^2.3.0) for biometric fingerprint/face authentication; `crypto` (^3.0.7) for password hashing. |
| **Background Processing** | Workmanager & Timers | `workmanager` for scheduled hourly Android background isolates; native Dart `Timer` for sub-second database watchers. |
| **Network & Connectivity** | Connectivity Plus | `connectivity_plus` (^7.3.1) listening to live WiFi/Ethernet/Mobile changes to automatically trigger data synchronization. |
| **Document Generation & Printing**| PDF & Printing | `pdf` (^3.11.3) and `printing` (^5.14.2) for generating customized multi-format invoices, statements, thermal slips, and reports. |
| **Data Visualization & Tables** | FL Chart & Data Table 2 | `fl_chart` (^1.1.1) for dashboard trends and financial graphs; `data_table_2` (^2.7.2) for paginated enterprise tables. |
| **Internationalization (i18n)** | Flutter L10n & ARB | Dual language support: English (`en`) and Urdu Nastaliq (`ur`) with automated text directionality. |
| **Window Management** | Window Manager | `window_manager` (^0.5.1) for desktop window centering, dimensions (1280x720), and min/max controls. |
| **Device Contacts** | Flutter Contacts | `flutter_contacts` (^2.1.0) & `permission_handler` (^11.3.1) for importing customer/supplier contacts directly from mobile address book. |

---

## 3. High-Level System Architecture

The application implements an **Offline-First Multi-Tiered Hybrid Architecture**. The local device is always the authoritative fast execution environment, while the cloud acts as a continuous backup, synchronization, and multi-terminal replication broker.

```
+-----------------------------------------------------------------------------------+
|                                PRESENTATION LAYER                                 |
|  [Desktop 1280x720 / Mobile Responsive UI] [Material 3 Theme] [i18n En/Urdu]      |
|                                                                                   |
|  +-----------------------------------------------------------------------------+  |
|  |                        AppControlBarrier (Kill Switch)                      |  |
|  +-----------------------------------------------------------------------------+  |
|  |  Auth / Login  |  Dashboard  |  Retail POS  |  Invoicing & Returns          |  |
|  |  Products/BOM  |  Parties    |  Cash Book   |  Bank Accounts | Direct Sales |  |
|  |  Investors     |  Qarza/Loans|  Reports Hub |  Staff & Business Settings    |  |
|  +-----------------------------------------------------------------------------+  |
+------------------------------------------+----------------------------------------+
                                           |
                                           v
+-----------------------------------------------------------------------------------+
|                        STATE MANAGEMENT & UTILITY LAYER                           |
|  - LocaleProvider (Urdu/English)         - ExpenseProvider                        |
|  - ValueNotifier<SyncState>              - ValueNotifier<AppControlStatus>        |
|  - ContactHelper (Address Book)          - CurrencyFormatter & StockFormatter     |
|  - LoggerService (AppLogger)             - Responsive Layout Breakpoints          |
+------------------------------------------+----------------------------------------+
                                           |
                                           v
+-----------------------------------------------------------------------------------+
|                                  SERVICE LAYER                                    |
|  - TransactionService  : Atomic sales/purchases, batch stock & khata handling     |
|  - JournalService      : Double-entry balanced ledger verification & posting      |
|  - AccountService      : System chart of accounts (Cash, Sales, Purchases, etc.)  |
|  - AppControlService   : Remote kill-switch watcher & secure persistent state     |
|  - CloudSyncService    : 31-table bidirectional UUID-mapping sync engine          |
|  - PdfService          : Standard, Modern, Thermal & Client-specific Invoices     |
|  - CashBookPdfService  : Cash Book ledger export & balance sheets                 |
|  - QarzaPdfService     : Loan ledger summaries & debt statement layout            |
+------------------------------------------+----------------------------------------+
                                           |
                                           v
+-----------------------------------------------------------------------------------+
|                          DATA ACCESS OBJECTS (DAO) LAYER                          |
|  - UserDao             - BusinessDao            - BusinessSettingsDao             |
|  - ProductDao          - StockBatchDao          - StockAdjustmentDao              |
|  - ProductMaterialsDao - ProductCustomFieldsDao - ProductUnitDao                  |
|  - PartyDao            - TransactionDao         - DirectSalesDao                  |
|  - CashBookDao         - BankAccountDao         - BankTransactionDao              |
|  - ExpenseDao          - InvestorDao            - QarzaDao                        |
|  - SalesmanDao         - DashboardDao           - ReportsDao                      |
+------------------------------------------+----------------------------------------+
                     |                                         |
                     v                                         v
+------------------------------------+   +------------------------------------------+
|            LOCAL STORAGE           |   |              REMOTE CLOUD                |
|  SQLite (DatabaseHelper v34)       |   |  Supabase (PostgreSQL 15)                |
|  - 32 Relational Tables            |   |  - 31 Mirrored Sync Tables               |
|  - Offline execution speed         |<->|  - app_control Realtime table            |
|  - Foreign keys & compound indexes |   |  - Row Level Security (RLS)              |
|  - Hardware PIN & Secure Storage   |   |  - RPC: check_has_super_admin            |
+------------------------------------+   +------------------------------------------+
```

---

## 4. Architectural Layers & Responsibilities

### 4.1. Presentation Layer (`lib/presentation/`)
- **Screens**: Handles user interface rendering, form inputs, interactive tables, charts, dialogs, and navigation transitions.
- **Widgets & Components**: Reusable interface elements (`Sidebar`, `AppPaginatedTable`, `StatCard`, `AppDropdown`, `AppTextField`, `AppSegmentedButton`).
- **Security Barrier (`AppControlBarrier`)**: Wraps the entire navigation root. If the administrative kill-switch is engaged remotely, user interaction is completely blocked by a full-screen lockout interface displaying the contact administrator credentials.

### 4.2. State Management Layer (`lib/providers/` & Reactive Notifiers)
- **ChangeNotifier Providers**: `LocaleProvider` manages runtime language switching between English and Urdu. `ExpenseProvider` caches active date ranges and total expense aggregations.
- **Reactive Notifiers (`ValueNotifier`)**: Used extensively in background services (`CloudSyncService.state`, `CloudSyncService.progress`, `UserDao.isBlockedNotifier`, `AppControlService.instance.statusNotifier`) to inform widgets of background operations without triggering expensive widget sub-tree rebuilds.

### 4.3. Business Logic & Service Layer (`lib/services/`)
- **`TransactionService`**: Orchestrates high-stakes transactional operations. In a single atomic database transaction (`txn`), it validates stock, writes master transaction headers, allocates batch deductions, updates product cached stock, posts double-entry journal entries, logs party ledger changes, and adjusts cash or bank balances.
- **`JournalService`**: Enforces strict accounting balance integrity: $\sum \text{Debits} - \sum \text{Credits} = 0$. Rejects unbalanced transactions immediately.
- **`CloudSyncService`**: Manages the offline-to-online sync lifecycle. Implements UUID discovery, foreign key translation across 31 tables, debounce timers, periodic sync, and connectivity-triggered auto-sync.
- **`AppControlService`**: Interacts with the Supabase `app_control` table and listens to sub-second PostgreSQL real-time change events. Persists the blocked status locally inside `FlutterSecureStorage` to prevent users from bypassing restrictions by toggling airplane mode.
- **`PdfService`, `CashBookPdfService`, `QarzaPdfService`**: Render document layouts conforming to ISO page sizes and receipt printer roll specifications (58mm, 80mm).

### 4.4. Data Access Layer (`lib/data/daos/`)
- Encapsulates all raw SQL queries, parameterized statements, transaction boundaries, and aggregation routines.
- 23 dedicated DAOs decouple the business logic from raw table manipulation.
- Includes automatic sync metadata population (`uuid`, `is_synced = 0`, `updated_at`, `is_deleted = 0`).

### 4.5. Persistence & Database Layer (`lib/data/database/`)
- **`DatabaseHelper`**: Singleton handling SQLite lifecycle, platform detection (`sqflite` on mobile vs `sqflite_common_ffi` on desktop), automatic migrations up to version 34, table initialization, and unified helper methods (`insertSync`, `updateSync`, `deleteSync`).
- **`SupabaseConfig`**: Manages multi-environment cloud configurations (9 client environments including default, Ibrahim, Shah Nadir, Nijad, Greenfield Energy, Master Autos Bannu, Khanbaz, Sufyan and Brothers, and Client Test).

---

## 5. Project Directory Structure

```
inventory_management_system/
│
├── .env / .env.example              # Environment variables & cloud credentials
├── analysis_options.yaml            # Dart static analysis configuration
├── app_control_schema.sql           # SQL definition for remote kill-switch table & RLS
├── pubspec.yaml                     # Project manifest, dependencies, assets, fonts
├── supabase_schema.sql              # Supabase cloud PostgreSQL master schema
│
├── assets/
│   ├── app_logo/                    # Core branding icons
│   ├── fonts/                       # Custom typography
│   │   └── Noto_Nastaliq_Urdu/      # Urdu language rendering fonts
│   └── logo/                        # Application icons & splash logos
│
└── lib/
    ├── main.dart                    # Application bootstrap, isolates, theme & root routing
    │
    ├── core/
    │   ├── config/
    │   │   ├── feature_flags.dart   # Global feature toggle constants
    │   │   ├── invoice_template_config.dart # Dynamic template and feature switches
    │   │   └── supabase_config.dart # Multi-tenant cloud endpoints and API keys
    │   ├── domain/enums/
    │   │   ├── cash_type.dart       # CashFlow (cashIn, cashOut) & CashType enums
    │   │   └── payment_type.dart    # PaymentType & PaymentMethod enums
    │   ├── routes/
    │   │   └── app_routes.dart      # Central route table & custom slide/fade page transitions
    │   ├── theme/
    │   │   ├── app_colors.dart      # Application palette (Primary, Accent, Success, Danger)
    │   │   └── app_theme.dart       # Light Material 3 theme configuration
    │   └── utils/
    │       ├── contact_helper.dart  # Native device contact picker wrapper
    │       ├── currency_formatter.dart # Currency formatting (Rs. / commas)
    │       ├── logger_service.dart  # Structured console logger (AppLogger)
    │       ├── responsive.dart      # Mobile vs Tablet vs Desktop layout helpers
    │       ├── stock_formatter.dart # Unit quantity & fractional decimal formatters
    │       └── whatsapp_helper.dart # WhatsApp URI generator & launcher
    │
    ├── data/
    │   ├── daos/                    # 23 Data Access Objects (SQL queries & operations)
    │   │   ├── bank_account_dao.dart
    │   │   ├── bank_transaction_dao.dart
    │   │   ├── business_dao.dart
    │   │   ├── business_settings_dao.dart
    │   │   ├── cash_book_dao.dart
    │   │   ├── dashboard_dao.dart
    │   │   ├── direct_sales_dao.dart
    │   │   ├── expense_dao.dart
    │   │   ├── investor_dao.dart
    │   │   ├── party_dao.dart
    │   │   ├── product_custom_fields_dao.dart
    │   │   ├── product_dao.dart
    │   │   ├── product_materials_dao.dart
    │   │   ├── product_unit_dao.dart
    │   │   ├── qarza_dao.dart
    │   │   ├── reports_dao.dart
    │   │   ├── salesman_dao.dart
    │   │   ├── sales_dao.dart       # [DEPRECATED / UNUSED]
    │   │   ├── stock_adjustment_dao.dart
    │   │   ├── stock_batch_dao.dart
    │   │   ├── stock_dao.dart       # [DEPRECATED / UNUSED]
    │   │   ├── transaction_dao.dart
    │   │   └── user_dao.dart
    │   ├── database/
    │   │   ├── database_helper.dart # SQLite database singleton, migrations v1-v34
    │   │   └── seed_data.dart       # Default initial system data seeding
    │   └── models/
    │       ├── daily_expense.dart   # Expense domain model
    │       ├── direct_sale.dart     # Direct pass-through sale model
    │       ├── edit_item_row.dart   # Transaction editing UI row model
    │       ├── transaction_charge.dart # Labour / Transport charge model
    │       └── trial_balance_row.dart  # Double-entry ledger row model
    │
    ├── l10n/
    │   ├── app_en.arb               # English localization key-value catalog
    │   ├── app_ur.arb               # Urdu localization key-value catalog
    │   ├── app_localizations.dart   # Generated localization lookup interface
    │   ├── app_localizations_en.dart# Generated English strings
    │   └── app_localizations_ur.dart# Generated Urdu strings
    │
    ├── presentation/
    │   ├── screens/                 # 40 Screen and Tab implementations
    │   │   ├── auth/                # Login, PIN setup, Cloud recovery & restore
    │   │   ├── bank/                # Bank accounts, transfers & cross-bank reports
    │   │   ├── Cash Book/           # Cash Book register, In/Out dialogs & transfers
    │   │   ├── dashboard/           # Analytics hub, KPIs, fl_chart graphs, quick stats
    │   │   ├── Direct Sales/        # Pass-through drop-shipping & brokerage sales
    │   │   ├── Expense/             # Daily business expense ledger
    │   │   ├── investors/           # Investor profiles, capital ledger & profit share
    │   │   ├── PartyLedger/         # Customers/Suppliers Khata, ledger & settlement
    │   │   ├── pos/                 # Retail POS checkout, barcode scanning, thermal slip
    │   │   ├── products/            # Product master, batches, BOM & stock adjustment
    │   │   ├── qarza/               # Personal loans / debts given and received
    │   │   ├── quotation/           # Quotation / estimate builder & PDF export
    │   │   ├── reports/             # Financial reports hub (Trial Balance, Cash Flow, etc.)
    │   │   ├── salesman/            # Salesman performance tracking & reports
    │   │   ├── settings/            # App preferences, business profile, staff & branding
    │   │   ├── transactions/        # Wholesale invoicing (Sale / Purchase / Returns)
    │   │   ├── completed_reserved_sales_screen.dart # Delivered reserved orders archive
    │   │   ├── reserved_sales.dart  # Active reserved orders with stock lock
    │   │   ├── transaction_edit_screen.dart # Modification of historic invoices
    │   │   └── transaction_return_screen.dart # Return processing tab & logic
    │   └── widgets/
    │       ├── app_control_barrier.dart # Full-screen application suspension blocker
    │       ├── components/          # Reusable UI controls (Buttons, Tables, Cards)
    │       └── dialogs/             # Standard modals (Password, Secret PIN, Add Party)
    │
    ├── providers/
    │   ├── expense_provider.dart    # Expense module ChangeNotifier
    │   └── locale_provider.dart     # Language selector ChangeNotifier
    │
    └── services/
        ├── account_service.dart     # System default chart of accounts manager
        ├── app_control_service.dart # Realtime kill-switch client & secure cache
        ├── cash_book_pdf_service.dart # Cash Book report layout builder
        ├── cloud_sync_service.dart  # 31-table bidirectional cloud synchronization engine
        ├── journal_service.dart     # Double-entry bookkeeping validator & poster
        ├── pdf_service.dart         # Multi-format invoice & statement PDF engine
        ├── purchase_service.dart    # [DEPRECATED / UNUSED]
        ├── qarza_pdf_service.dart   # Loan statement PDF document generator
        ├── sale_service.dart        # [DEPRECATED / UNUSED]
        └── transaction_service.dart # Central transactional business logic engine
```

---

## 6. Business Domain & Core Capabilities

The software is engineered specifically for merchants who manage inventory, physical stock batches, supplier debts, customer credit accounts, and multi-channel cash/bank accounts.

### 6.1. Inventory & Batch Management
- **Batched Stock**: Goods can be purchased in separate batches with unique purchase rates, batch numbers, and supplier tracking.
- **Stock Deductions**: When sales are made, stock is depleted from selected or available batches, with physical stock restored on returns or edits.
- **Unit Conversions & Sub-Units**: Supports selling products in cartons or base units (e.g. 1 Carton = 12 Pieces).
- **Bill of Materials (BOM)**: Manufactured products link to raw materials in `product_materials`. Selling the parent product automatically consumes constituent materials from inventory.
- **Stock Audit & Adjustments**: Ability to zero-out inventory or manually adjust quantities with mandatory audit logging in `stock_adjustments`.

### 6.2. Dual Point-of-Sale Models
1. **Retail POS (`retail_pos_screen.dart`)**:
   - Designed for fast counter sales.
   - Barcode scanner input with auto-focus recovery.
   - Quick cart manipulation, change calculation, and instant thermal printing (58mm/80mm).
2. **Wholesale Transaction Engine (`transaction_screen.dart`)**:
   - Designed for trading and distributor billing.
   - Invoicing with line-by-line discounts, custom fields, additional freight/labour charges, salesman tagging, and payment splitting (part cash, part credit to party khata).

### 6.3. Khata & Ledger Accounting
- Tracks receivables (customers) and payables (suppliers).
- Comprehensive statement generation with opening balances, bill-by-bill breakdown, lump-sum settlement allocations, debt aging, and direct WhatsApp sharing.
- Formal double-entry bookkeeping journal entries posted for every financial event, guaranteeing accurate Trial Balance computation.

### 6.4. Specialty Modules
- **Direct Sales**: Brokerage sales where goods transfer directly from supplier to customer without entering local warehouse stock, tracking gross profit margin directly.
- **Reserved Sales**: Allows customers to lock product inventory in advance. Stock is marked as reserved and prevented from being sold to others until formally delivered.
- **Investors**: Tracks external financing per batch or general capital, allocating profit or loss shares upon product sale.
- **Qarza**: Personal loans given to or received from individuals, fully tracked outside customer/supplier commercial sales.

