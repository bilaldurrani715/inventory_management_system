# 12. Missing Functionality, Code Gaps & Security Audit

This document provides a rigorous architectural, code quality, and security vulnerability audit of the application. Every finding has been verified directly against the source code and classified into four severity tiers: **Critical**, **High**, **Medium**, and **Low**.

---

## 1. Summary of Audit Findings

| Issue ID | Category | Finding Summary | Severity | Status |
|---|---|---|:---:|:---:|
| **GAP-01** | Accounting Integrity | Direct Sales does not post balanced double-entry journal lines | **High** | Confirmed |
| **GAP-02** | Security & Credentials | Production Supabase URLs and Anon JWT keys hardcoded in source repository | **High** | Confirmed |
| **GAP-03** | Authorization | Role-based access control defaults to disabled (`enableRoleBasedAccess = false`) | **High** | Confirmed |
| **GAP-04** | Security | Secret password bypass when unset (defaults to unauthenticated `true`) | **Medium** | Confirmed |
| **GAP-05** | Inventory Logic | Automated FIFO stock batch depletion is commented out | **Medium** | Confirmed |
| **GAP-06** | Dead Code | Obsolete `SalesDao` querying non-existent `'sales'` table | **Low** | Confirmed |
| **GAP-07** | Dead Code | Obsolete `StockDao` querying non-existent `'stock'` and `'product_variants'` tables | **Low** | Confirmed |
| **GAP-08** | Dead Code | Fully commented-out legacy service files (`sale_service.dart`, `purchase_service.dart`) | **Low** | Confirmed |
| **GAP-09** | Dead Code | Commented-out screen modal (`reports_detail_dialog.dart`) | **Low** | Confirmed |
| **GAP-10** | Feature Flags | Core features disabled at compilation level (`kAllowReserveStock = false`) | **Low** | Confirmed |
| **GAP-11** | Edge Case | Unsanitized international phone numbers in native contact book import | **Low** | Confirmed |
| **GAP-12** | Database Gaps | `devices` table present in schema but lacks active UI management | **Low** | Confirmed |

---

## 2. In-Depth Vulnerability & Defect Analysis

### GAP-01: Direct Sales Omits Double-Entry Journal Postings
- **Classification**: **High**
- **Location**: `lib/data/daos/direct_sales_dao.dart` (lines 8–48)
- **Confirmed Defect**:
  When a pass-through brokerage sale is recorded via `DirectSalesDao.insert()`, the code updates `parties.balance` for both the supplier and customer:
  ```dart
  await txn.rawUpdate(
    'UPDATE parties SET balance = balance + ?, ... WHERE id = ?',
    [totalBuy, supplierId]
  );
  await txn.rawUpdate(
    'UPDATE parties SET balance = balance + ?, ... WHERE id = ?',
    [totalSale, customerId]
  );
  ```
  However, it **never invokes `JournalService.post()`** to record debit/credit lines into `journal_entries` and `journal_lines`.
- **Business Impact**:
  Because the Trial Balance report (`SCR-32`) calculates assets and liabilities strictly from `journal_lines`, all brokerage receivables, payables, and commission revenues recorded through Direct Sales are **omitted from the Trial Balance**. This leads to a discrepancy between the Party Outstanding report and the Trial Balance report.
- **Recommended Remedy**:
  Add formal double-entry posting inside `DirectSalesDao.insert()`:
  - DR Customer Receivable (`totalSale`)
  - CR Supplier Payable (`totalBuy`)
  - CR Brokerage Income (`profit`)

---

### GAP-02: Hardcoded Production Supabase Credentials in Repository
- **Classification**: **High**
- **Location**: `lib/core/config/supabase_config.dart` (lines 24–67)
- **Confirmed Defect**:
  Production database URLs and Supabase `anon` JWT keys for 9 distinct client environments (`ibrahimEnv`, `shahNadirEnv`, `najidEnv`, `greenfieldEnv`, `masterAutosBannuEnv`, `khanbazEnv`, `sufyanAndBrothersEnv`, `defaultEnv`, `clientTestEnv`) are embedded as plaintext static constants in source control.
- **Security Impact**:
  Anyone with access to the source code or decompiled Flutter APK/binary can extract the API keys and query client database endpoints directly using external REST tools (e.g. Postman), constrained only by PostgreSQL Row Level Security (RLS) policies.
- **Recommended Remedy**:
  Extract all client URLs and API keys into external environment variables via `.env` loaded securely during compilation (`--dart-define` / `flutter_dotenv`).

---

### GAP-03: Role-Based Access Control Defaults to Open Super Admin
- **Classification**: **High**
- **Location**: `lib/core/config/invoice_template_config.dart` (line 43) & `lib/data/daos/user_dao.dart` (lines 458–468)
- **Confirmed Defect**:
  `InvoiceTemplateConfig.enableRoleBasedAccess` is initialized to `false`. When disabled, `UserDao.getUserRole()` returns:
  ```dart
  if (!enableRoleBasedAccess) {
    return 'SUPER_ADMIN'; // All role restrictions lifted
  }
  ```
- **Security Impact**:
  If a business owner registers staff members but has not explicitly discovered and enabled the "Role Based Access" toggle in Settings, any salesman logging into the app on their phone is granted full `SUPER_ADMIN` privileges, allowing them to view total business profit, corporate cash balances, and delete transactions.
- **Recommended Remedy**:
  Enforce RBAC by default whenever a user account has `role == 'SALESMAN'` or `role == 'BRANCH_ADMIN'` in the database, rather than requiring an explicit toggle.

---

### GAP-04: Unset Secret Password Bypasses Protection Dialog
- **Classification**: **Medium**
- **Location**: `lib/presentation/widgets/dialogs/app_secret_password_dialog.dart` (lines 14–19)
- **Confirmed Defect**:
  ```dart
  static Future<bool> confirm(BuildContext context) async {
    final secret = await UserDao.getActiveUserSecretPassword();
    if (secret == null || secret.isEmpty) {
      return true; // No password configured -> permit action directly
    }
    ...
  }
  ```
- **Operational Impact**:
  If a new installation has not yet explicitly set an administrative secret code in Settings, any user (including junior staff or unauthorized operators) can edit or delete historic transactions and unmask confidential product purchase prices without being prompted for a password.
- **Recommended Remedy**:
  If no secret password is configured, prompt the user to establish an administrative secret password first before permitting destructive transaction modifications.

---

### GAP-05: Automated FIFO Batch Deduction is Commented Out
- **Classification**: **Medium**
- **Location**: `lib/data/daos/stock_batch_dao.dart` (lines 170–204)
- **Confirmed Defect**:
  The automated First-In, First-Out (FIFO) stock batch depletion method `deductFIFO()` is commented out in source code.
- **Operational Impact**:
  When creating a Wholesale Sale (`SCR-04`), the operator must manually select which batch to deplete from a dropdown list. If the user does not change the selection, the system depletes from whatever batch is currently selected, which may exhaust newer batches before older inventory is sold.
- **Recommended Remedy**:
  Uncomment and activate `deductFIFO()` to automatically deduct units across batches in chronological order of acquisition.

---

### GAP-06 & GAP-07: Obsolete / Dead DAOs Querying Non-Existent Tables
- **Classification**: **Low**
- **Locations**:
  - `lib/data/daos/sales_dao.dart`
  - `lib/data/daos/stock_dao.dart`
- **Confirmed Defect**:
  - `SalesDao` contains methods like `createSale()` that insert rows into table `'sales'`. Table `'sales'` does not exist in `DatabaseHelper` schema version 34 (the app uses `transactions`).
  - `StockDao` queries table `'stock'` and `'product_variants'`, neither of which exists in SQLite (the app uses `stock_batches` and `products`).
  - Neither DAO is imported or called by any active screen.
- **Remedy**: Safely delete both dead code files to prevent confusion for future developers.

---

### GAP-08 & GAP-09: Commented-Out Legacy Files
- **Classification**: **Low**
- **Locations**:
  - `lib/services/sale_service.dart` (100% commented out)
  - `lib/services/purchase_service.dart` (100% commented out)
  - `lib/presentation/screens/reports/reports_detail_dialog.dart` (100% commented out)
- **Confirmed Defect**:
  These files contain legacy prototypes that were superseded by `TransactionService` and modern report dialogs.
- **Remedy**: Safely delete these files or archive them.

---

### GAP-10: Compile-Time Feature Flags Disabling Complete Modules
- **Classification**: **Low**
- **Location**: `lib/core/config/feature_flags.dart` (lines 4–6)
- **Confirmed Defect**:
  ```dart
  const bool kAllowReserveStock = false;
  const bool kAllowUnitConversion = false;
  ```
  Despite `reserved_sales.dart` (645 lines) and `product_units` conversion logic being fully implemented and tested, both modules are hidden from end users because their compile-time flags are set to `false`.
- **Remedy**: Provide dynamic runtime toggles in Business Settings rather than static constants.

---

### GAP-11: Contact Import Phone Number Sanitization
- **Classification**: **Low**
- **Location**: `lib/core/utils/contact_helper.dart` & `add_party_dialog.dart`
- **Confirmed Defect**:
  When a contact is imported from the mobile address book via `ContactHelper.pickContact()`, phone numbers formatted with international prefixes (e.g. `+92-300-1234567`) or spaces are inserted directly.
- **Operational Impact**:
  If the phone string contains unescaped dashes or non-standard characters, direct WhatsApp statement URLs generated in `WhatsappHelper.sendStatement()` may fail to resolve properly on certain mobile devices.
- **Remedy**: Add a regex sanitizer: `phone.replaceAll(RegExp(r'[^0-9+]'), '')`.

