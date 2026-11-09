# 06. Functionality Reference & Execution Path Tracing

This document provides a comprehensive technical reference for the core functions implemented throughout the application. It details input/output contracts, business logic constraints, and traces the complete end-to-end execution path from user gesture down to SQLite database mutations and cloud synchronization.

---

## 1. Functional Categorization Matrix

| Category | Primary Functions & Methods | Primary Source Files |
|---|---|---|
| **1. Navigation** | `_buildModernRoute`, `pushNamed`, `pushReplacementNamed`, `pop` | `lib/core/routes/app_routes.dart` |
| **2. Transactional CRUD** | `createTransaction`, `updateTransaction`, `deleteTransaction` | `lib/services/transaction_service.dart`, `transaction_dao.dart` |
| **3. Catalog & Inventory CRUD** | `insertProduct`, `updateProduct`, `deleteProduct`, `createBatch`, `adjustStockCustom`, `zeroOutStock` | `lib/data/daos/product_dao.dart`, `stock_batch_dao.dart`, `stock_adjustment_dao.dart` |
| **4. Accounting & Khata CRUD** | `insertParty`, `settleAmount`, `reconcileBalance`, `recordTransfer`, `recordPartyEntry`, `addExpenseWithCashCut` | `lib/data/daos/party_dao.dart`, `cash_book_dao.dart`, `expense_dao.dart` |
| **5. Specialty Modules CRUD** | `insert` (Direct Sales), `insertTransaction` (Qarza), `addTransaction` (Investors), `releaseReservedItem` | `lib/data/daos/direct_sales_dao.dart`, `qarza_dao.dart`, `investor_dao.dart` |
| **6. Search & Autocomplete** | `_onSearchChanged`, `getByBarcode`, `partyExists`, `getPendingBills`, `_searchCustomers` | `lib/presentation/screens/pos/retail_pos_screen.dart`, `party_list_screen.dart`, `product_dao.dart` |
| **7. Filter & Sorting** | `fetchByDateRange`, `getEntries` (filtered), `getBusinessStats` (period filters), `getDailySales` | `lib/data/daos/dashboard_dao.dart`, `cash_book_dao.dart`, `expense_dao.dart` |
| **8. Financial Calculations** | `_resolveItemCostRate`, `salesVsPurchases`, `cashFlow`, `partyOutstanding`, `getSummary` | `lib/services/transaction_service.dart`, `reports_dao.dart`, `dashboard_dao.dart` |
| **9. Validation Routines** | `validate()`, Form key checks, balance equilibrium check, stock availability checks | Multiple screens, `journal_service.dart`, `transaction_service.dart` |
| **10. Auth & Biometrics** | `signInWithPassword`, `signUp`, `authenticate` (Biometrics), `setPassword` (Hardware PIN) | `lib/presentation/screens/auth/login_screen.dart`, `user_dao.dart` |
| **11. Authorization & Security** | `getUserRole`, `isSuperAdmin`, `isCurrentUserBlocked`, `startSecurityWatcher`, `AppSecretPasswordDialog` | `lib/data/daos/user_dao.dart`, `app_secret_password_dialog.dart` |
| **12. Double-Entry Posting** | `ensureDefaultAccounts`, `getOrCreatePartyAccount`, `post` (Balanced Journal Lines) | `lib/services/account_service.dart`, `journal_service.dart` |
| **13. Cloud Sync & RPC** | `sync`, `uploadLocalChanges`, `downloadRemoteChanges`, `check_has_super_admin`, `checkStatus` | `lib/services/cloud_sync_service.dart`, `app_control_service.dart` |
| **14. Reporting & Auditing** | `fetchTrialBalance`, `salesVsPurchases`, `partyOutstandingTable`, `getSupplierBatchPurchasesReport` | `lib/data/daos/reports_dao.dart`, `party_dao.dart` |
| **15. PDF & Thermal Printing** | `generateInvoicePdf`, `generateThermalReceipt`, `generatePartyStatement`, `generateCashBookPdf` | `lib/services/pdf_service.dart`, `cash_book_pdf_service.dart`, `qarza_pdf_service.dart` |
| **16. Background Tasks** | `callbackDispatcher`, Workmanager periodic hourly isolate, `Timer.periodic` security watcher | `lib/main.dart`, `user_dao.dart` |
| **17. Device Integrations** | `pickContact` (Address Book), `launchUrl` (WhatsApp dispatch), `windowManager` (Desktop resizing) | `lib/core/utils/contact_helper.dart`, `whatsapp_helper.dart` |

---

## 2. Core Function Deep-Dives

### 2.1. `TransactionService.createTransaction`
- **Source File**: `lib/services/transaction_service.dart` (lines 223–1212)
- **Purpose**: Central business engine function that creates a commercial Sale, Purchase, or Return transaction with ACID transactional guarantees.
- **Input Parameters**:
  - `int businessId`: Branch business ID.
  - `int? partyId`: Customer or Supplier ID.
  - `String type`: `'sale'`, `'purchase'`, `'sale_return'`, or `'purchase_return'`.
  - `String? billNo`: Unique invoice code.
  - `DateTime date`: Transaction date.
  - `List<Map<String, dynamic>> items`: Array of line items containing `productId`, `batchId`, `quantity`, `price`, `discountPercent`, `saleUnit`, etc.
  - `List<TransactionCharge> charges`: Freight, loading, and handling fees.
  - `double paidAmount`: Initial payment tendered.
  - `String paymentType`: `'cash'` or `'bank'`.
  - `int? bankAccountId`: Target bank account if payment type is bank.
  - `String? salesman`: Attributed salesman name.
- **Output**: Returns generated integer `transactionId`.
- **Execution Flow & Business Rules**:
  1. Opens SQLite transaction (`db.transaction((txn) async { ... })`).
  2. Resolves or generates unique `billNo` via `TransactionDao.getNextSaleBillNo`.
  3. Validates physical stock availability for sales: iterates through items, queries `stock_batches`, and verifies $\text{remaining\_qty} \ge \text{requested qty}$.
  4. Inserts master row into `transactions` table with sync metadata (`uuid`, `is_synced = 0`).
  5. For each item:
     - Resolves cost rate via `_resolveItemCostRate` (checks batch purchase rate $\to$ product cost price $\to$ historic purchase bills).
     - Inserts line row into `transaction_items`.
     - Updates `stock_batches`: reduces remaining quantity on sale; increases remaining quantity on purchase or sale return.
     - Updates `products.stock` cached total.
     - If product has raw materials configured in `product_materials`, calls `ProductMaterialsDao.deductMaterialsOnSale`.
     - If batch is funded by an external investor, calls `_recordInvestorProfitLoss`.
  6. Inserts additional transport/labour fees into `transaction_charges`.
  7. Calculates Invoice Totals:
     $$\text{Items Total} = \sum (\text{Qty} \times \text{Effective Price})$$
     $$\text{Charges Total} = \sum \text{Charge Amount}$$
     $$\text{Grand Total} = \text{Items Total} + \text{Charges Total}$$
     $$\text{Balance Impact} = \text{Grand Total} - \text{Paid Amount}$$
  8. Updates party khata balance in `parties`: increases debt for sale credit; reduces debt for payment.
  9. If `paidAmount > 0`:
     - Inserts receipt into `payment_details`.
     - If cash: inserts row into `cash_entries` and updates `cash_ledger`.
     - If bank: inserts row into `bank_transactions` and updates `bank_accounts.balance`.
  10. Posts balanced double-entry accounting records:
      - For Cash Sale: DR Cash Account, CR Sales Income Account.
      - For Credit Sale: DR Party Receivable Asset Account, CR Sales Income Account.
  11. Commits transaction and triggers background auto-sync via `CloudSyncService.triggerAutoSync()`.
- **Error Handling**: Any failure (e.g. stock underflow, unbalanced journal) throws an exception, causing the entire SQLite transaction to roll back cleanly.

---

### 2.2. `TransactionService.deleteTransaction`
- **Source File**: `lib/services/transaction_service.dart` (lines 2851–3285)
- **Purpose**: Atomically reverses and soft-deletes an erroneous or cancelled transaction.
- **Input Parameters**: `int transactionId`.
- **Execution Flow**:
  1. Fetches complete transaction payload with line items, payments, charges, and party info.
  2. Restores physical stock: for every sale item, returns deducted quantities to original or latest `stock_batches` via `_restorePhysicalStock`.
  3. Reverses BOM materials if raw materials were consumed.
  4. Reverses investor profit/loss entries if investor batches were sold.
  5. Reverses party balance: removes invoice amount from customer/supplier khata.
  6. Reverses payment: if cash was received, deletes corresponding `cash_entries` and adjusts cash drawer; if bank, reverts `bank_transactions` and restores bank balance.
  7. Soft-deletes rows by marking `is_deleted = 1`, `updated_at = NOW()`, and `is_synced = 0` across `transactions`, `transaction_items`, `transaction_charges`, `payment_details`, `cash_entries`, `bank_transactions`, and `journal_entries`.
  8. Calls `CloudSyncService.triggerAutoSync()`.

---

### 2.3. `JournalService.post`
- **Source File**: `lib/services/journal_service.dart`
- **Purpose**: Validates and records balanced double-entry accounting journal entries.
- **Input Parameters**:
  - `int businessId`: Branch ID.
  - `String description`: Memo / Description.
  - `String source`: Module origin (`transaction`, `cash_entry`, `expense`, `transfer`).
  - `int sourceId`: Foreign key to originating record.
  - `List<JournalLine> lines`: Debit and credit legs with `accountId`.
- **Business Rule & Mathematical Invariant**:
  $$\left| \sum \text{Debits} - \sum \text{Credits} \right| \le 0.0001$$
  If total debits do not equal total credits, execution halts immediately with:
  `Exception: Journal not balanced: DR=X CR=Y`.
- **Database Tables Affected**: Inserts master entry into `journal_entries` and lines into `journal_lines`.

---

### 2.4. `CloudSyncService.sync`
- **Source File**: `lib/services/cloud_sync_service.dart` (lines 150–520)
- **Purpose**: Bidirectional sync engine synchronizing 31 SQLite tables with remote Supabase PostgreSQL.
- **Execution Lifecycle**:
  1. Sets `state.value = SyncState.syncing`.
  2. Verifies network connectivity via `Connectivity().checkConnectivity()`.
  3. **Phase 1: Local Upload (Push)**:
     - Iterates through 31 tables in dependency order (`businesses` $\to$ `users` $\to$ `parties` $\to$ `products` $\to$ `transactions` $\to$ `transaction_items` $\to$ `stock_batches` $\to$ `cash_entries` ...).
     - Queries local rows where `is_synced = 0`.
     - Translates local integer foreign keys to global UUIDs using `_tableRelations` discovery map.
     - Upserts rows to Supabase via `.from(table).upsert(rows, onConflict: 'uuid')`.
     - Marks uploaded local rows as `is_synced = 1`.
  4. **Phase 2: Remote Download (Pull)**:
     - Fetches rows from Supabase updated after the last sync timestamp.
     - Translates remote UUID relationships back to local integer foreign keys (`_mapUuidToLocalId`).
     - Inserts or updates local SQLite rows using Last-Write-Wins (`updated_at` comparison).
  5. Triggers `syncFinishedTrigger.value++`, informing listening UI screens to refresh.
  6. Sets `state.value = SyncState.idle`.

---

### 2.5. `UserDao.startSecurityWatcher`
- **Source File**: `lib/data/daos/user_dao.dart` (lines 571–625)
- **Purpose**: Real-time staff monitoring daemon that enforces instantaneous account lockouts.
- **Execution Flow**:
  1. Registers a 10-second periodic timer checking cloud user blocked status.
  2. Establishes a Supabase Realtime channel subscription:
     ```dart
     Supabase.instance.client
         .channel('public_users_${user.id}')
         .onPostgresChanges(
           event: PostgresChangeEvent.all,
           schema: 'public',
           table: 'users',
           filter: PostgresChangeFilter(
             type: PostgresChangeFilterType.eq,
             column: 'uuid',
             value: user.id,
           ),
           callback: (payload) async { ... }
         )
         .subscribe();
     ```
  3. When an administrator toggles a staff user to Blocked (`is_blocked = 1`), the event is received within milliseconds.
  4. Calls `handleUserBlocked()`, immediately executing:
     `AppRoutes.navigatorKey.currentState.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);`.

---

## 3. End-to-End Execution Path Trace

Below is the verified end-to-end execution trace for the primary commercial action in the system: **Recording a New Wholesale Sale Invoice**.

```
USER ACTION
    │
    │  User clicks "Save & Print" button on Wholesale Invoicing Screen (SCR-04)
    ▼
UI COMPONENT
    │
    │  PrimaryButton widget triggers onPressed handler
    ▼
EVENT HANDLER
    │
    │  _saveTransaction() in lib/presentation/screens/transactions/transaction_screen.dart
    │  - Validates party selection (selectedPartyId != null)
    │  - Validates items list (items.isNotEmpty)
    │  - Checks line quantities (qty > 0) and prices (price >= 0)
    │  - Formats charges and payment tender amounts
    ▼
STATE MANAGEMENT
    │
    │  setState(() => isSaving = true) displays loading spinner
    ▼
SERVICE LAYER
    │
    │  TransactionService.createTransaction(...) in lib/services/transaction_service.dart
    │  - Initiates SQLite atomic transaction: db.transaction((txn) async { ... })
    │  - Validates stock batch availability
    │  - Computes effective discount prices and charges
    │  - Allocates batches and computes Cost of Goods Sold (COGS)
    ▼
DATA ACCESS / REPOSITORY LAYER
    │
    │  - TransactionDao: writes header row into 'transactions'
    │  - TransactionDao: writes item rows into 'transaction_items'
    │  - StockBatchDao: executes UPDATE stock_batches SET remaining_qty = remaining_qty - ?
    │  - ProductDao: recalculates cached product stock
    │  - ProductMaterialsDao: deducts BOM raw materials if configured
    │  - PartyDao: updates party debt balance (parties.balance)
    │  - CashBookDao / BankAccountDao: logs paid amount into cash_entries / bank_transactions
    │  - AccountService: retrieves Chart of Accounts IDs
    │  - JournalService: posts balanced double-entry lines into journal_entries & journal_lines
    ▼
DATABASE EXECUTION
    │
    │  SQLite writes 7+ relational table rows locally with is_synced = 0
    │  Transaction commits successfully
    ▼
BACKGROUND TRIGGER
    │
    │  CloudSyncService().triggerAutoSync() debounce timer schedules background upload
    ▼
RESPONSE & DOCUMENT GENERATION
    │
    │  TransactionService returns new transactionId
    │  PdfService.generateInvoicePdf(...) compiles invoice layout
    │  Printing.layoutPdf opens native OS print dialog / thermal raster stream
    ▼
STATE UPDATE & UI REFRESH
    │
    │  _resetForm() clears controllers, item rows, and charges
    │  billNoCtrl.text advances to next sequential invoice number
    │  setState(() => isSaving = false)
    │  ScaffoldMessenger displays green success SnackBar: "Sale saved successfully"
```

