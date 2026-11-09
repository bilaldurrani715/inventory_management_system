# 10. Role-Based Access Control (RBAC) & Security Permissions

This document provides a comprehensive analysis of user roles, operational permissions, administrative secret password protections, multi-branch data scoping, and the real-time security lockout architecture.

---

## 1. User Roles & Access Hierarchy

The application defines three distinct access roles in `users.role`:

```
           +-----------------------------------------------+
           |                  SUPER_ADMIN                  |
           |  (System Owner / Managing Director)           |
           +-----------------------+-----------------------+
                                   |
                                   v
           +-----------------------------------------------+
           |                 BRANCH_ADMIN                  |
           |  (Branch Manager / Warehouse Supervisor)      |
           +-----------------------+-----------------------+
                                   |
                                   v
           +-----------------------------------------------+
           |                   SALESMAN                    |
           |  (Field Booking Agent / Counter Clerk)        |
           +-----------------------------------------------+
```

### 1. `SUPER_ADMIN` (Super Administrator / System Owner)
- **Scope**: Unrestricted cross-branch access across the entire application.
- **Key Capabilities**:
  - Full access to all screens, financial metrics, and ledgers.
  - Ability to create, switch, and delete business branches (`businesses`).
  - Ability to manage and provision staff accounts and assign roles.
  - Access to database reset, cloud backup/restore, and feature toggles.
  - Ability to configure and override the administrative secret password.

### 2. `BRANCH_ADMIN` (Branch Administrator / Manager)
- **Scope**: Scoped to their assigned business branch (`assigned_business_id`).
- **Key Capabilities**:
  - Full management of products, batches, stock adjustments, and inventory BOM.
  - Full access to Parties (Customers & Suppliers), Invoicing, Returns, and Cash Book.
  - Ability to add and manage staff within their assigned branch.
  - Restricted from creating new business branches or resetting the global database.

### 3. `SALESMAN` (Field Booking Agent / Retail Cashier)
- **Scope**: Strictly limited to counter selling, party creation, and POS invoicing.
- **Key Restrictions**:
  - **No Access to Products Screen**: Cannot view wholesale cost prices or adjust inventory.
  - **No Access to Cash Book or Bank Accounts**: Cannot view corporate liquid holdings.
  - **No Access to Financial Reports Hub**: Blocked from Trial Balance, Cash Flow, Profit & Loss.
  - **No Access to Settings or Staff**: Cannot change configurations, passwords, or users.
  - **No Access to Investors, Qarza, or Quotation Modules**: Hidden from sidebar navigation.

---

## 2. Dynamic Access Control Toggle (`enableRoleBasedAccess`)

In `lib/data/daos/user_dao.dart` (lines 458–468):

```dart
static Future<String> getUserRole() async {
  if (!enableRoleBasedAccess) {
    return 'SUPER_ADMIN'; // All role restrictions lifted when disabled by admin in Settings
  }
  final user = await getActiveUserRow();
  if (user != null) {
    return user['role'] as String? ?? 'SUPER_ADMIN';
  }
  return 'SUPER_ADMIN';
}
```

- When `enableRoleBasedAccess` is **`false`** (default in standard single-user installations), all role restrictions are bypassed. Every user terminal operates with full `SUPER_ADMIN` privileges.
- When `enableRoleBasedAccess` is **`true`** (enabled in Settings or inferred when staff accounts are detected in `users`), the RBAC permissions matrix below is strictly enforced across the sidebar, routes, and action handlers.

---

## 3. Comprehensive Role-Permission Matrix

| Screen / Module | Screen ID | `SUPER_ADMIN` | `BRANCH_ADMIN` | `SALESMAN` | Special Conditions / Notes |
|---|---|:---:|:---:|:---:|---|
| **Analytics Dashboard** | `SCR-02` | ✅ Full | ✅ Full | ⚠️ Restricted | Salesman cannot view business-wide profit cards |
| **Retail POS** | `SCR-03` | ✅ Full | ✅ Full | ✅ Full | Available to all cashiers |
| **Wholesale Invoicing** | `SCR-04` | ✅ Full | ✅ Full | ✅ Full | Salesman can create sales; restricted purchases |
| **Product Returns** | `SCR-05` | ✅ Full | ✅ Full | ✅ Full | Available to all |
| **Transaction Edit** | `SCR-06` | 🔒 Secret | 🔒 Secret | ❌ Blocked | Requires Admin Secret Password |
| **Transaction Delete** | `SCR-06` / `09` | 🔒 Secret | 🔒 Secret | ❌ Blocked | Requires Admin Secret Password |
| **Products Management** | `SCR-07` | ✅ Full | ✅ Full | ❌ Blocked | Hidden from Salesman sidebar |
| **Add / Edit Product** | `SCR-07` | ✅ Full | ✅ Full | ❌ Blocked | Administrative only |
| **Stock Adjust / Zero-Out**| `SCR-07` | ✅ Full | ✅ Full | ❌ Blocked | Controlled by `enableStockAdjustment` flag |
| **View Cost Price & Margins**| `SCR-07` | 🔒 Secret | 🔒 Secret | ❌ Blocked | Masked behind `AppSecretPasswordDialog` |
| **Parties (Customers/Suppliers)**| `SCR-08` | ✅ Full | ✅ Full | ⚠️ Limited | Salesman can create customers; restricted suppliers |
| **Party Settlement (Receive/Pay)**| `SCR-08` | ✅ Full | ✅ Full | ✅ Full | Salesman can collect customer dues |
| **Party Ledger** | `SCR-09` | ✅ Full | ✅ Full | ✅ Full | Statement viewing and WhatsApp sharing |
| **Expense Ledger** | `SCR-10` | ✅ Full | ✅ Full | ✅ Full | Recording operational expenses |
| **Cash Book Register** | `SCR-11` | ✅ Full | ✅ Full | ❌ Blocked | Hidden from Salesman sidebar |
| **Cash In / Out Modals** | `SCR-12` | ✅ Full | ✅ Full | ❌ Blocked | Administrative cash adjustments |
| **Account Fund Transfer** | `SCR-13` | ✅ Full | ✅ Full | ❌ Blocked | Moving money between cash & banks |
| **Direct Sales (Brokerage)**| `SCR-14` / `15` | ✅ Full | ✅ Full | ❌ Blocked | Controlled by `showDirectSales` flag |
| **Reserved Sales** | `SCR-16` / `17` | ✅ Full | ✅ Full | ❌ Blocked | Controlled by `kAllowReserveStock` flag |
| **Quotation Builder** | `SCR-18` | ✅ Full | ✅ Full | ❌ Blocked | Hidden from Salesman sidebar |
| **Bank Accounts** | `SCR-19` / `20` | ✅ Full | ✅ Full | ❌ Blocked | Hidden from Salesman sidebar |
| **Bank Reports** | `SCR-21` | ✅ Full | ✅ Full | ❌ Blocked | Cross-bank reconciliation |
| **Investors Module** | `SCR-22` / `23` | ✅ Full | ✅ Full | ❌ Blocked | Controlled by `showInvestors` flag |
| **Qarza (Loans) Module** | `SCR-24` / `25` | ✅ Full | ✅ Full | ❌ Blocked | Controlled by `showQarza` flag |
| **Salesman Tracking** | `SCR-26` / `27` | ✅ Full | ✅ Full | ❌ Blocked | Performance ranking of staff |
| **Reports Hub (All Reports)**| `SCR-28` to `36` | ✅ Full | ✅ Full | ❌ Blocked | Hidden from Salesman sidebar |
| **Trial Balance** | `SCR-32` | ✅ Full | ✅ Full | ❌ Blocked | Double-entry accounting audit |
| **General Settings** | `SCR-37` | ✅ Full | ✅ Limited | ⚠️ Minimal | Salesman can only switch language |
| **Business Settings** | `SCR-38` | ✅ Full | ❌ Blocked | ❌ Blocked | Super Admin exclusive |
| **Reset Database** | `SCR-38` | 🔒 Secret | ❌ Blocked | ❌ Blocked | Super Admin exclusive + Secret Password |
| **Staff Management** | `SCR-39` | ✅ Full | ⚠️ Branch only| ❌ Blocked | Creating and blocking staff accounts |

---

## 4. Administrative Secret Password Protection Layer

Certain operations carry severe accounting and financial risks. Even if a user is logged in as `SUPER_ADMIN` or `BRANCH_ADMIN`, the system enforces a second-tier security barrier known as the **Administrative Secret Code** (`AppSecretPasswordDialog`):

```dart
// Location: lib/presentation/widgets/dialogs/app_secret_password_dialog.dart
static Future<bool> confirm(BuildContext context) async {
  final secret = await UserDao.getActiveUserSecretPassword();
  if (secret == null || secret.isEmpty) {
    return true; // No password configured -> permit action
  }
  // Shows PIN dialog and verifies against secret
}
```

### Sensitive Operations Requiring Secret Password:
1. **Revealing Net Profit on Dashboard (`SCR-02`)**:
   - If `InvoiceTemplateConfig.requirePasswordForProfit = true`, the Profit card displays `****`.
   - Clicking prompts for secret password.
2. **Viewing Confidential Product Cost Prices & Batches (`SCR-07`)**:
   - `_showSecretProductDetails()` prompts for secret password before displaying purchase rates, supplier names, and margins.
3. **Modifying an Existing Transaction (`SCR-06`)**:
   - `_save()` in `transaction_edit_screen.dart` strictly requires secret confirmation before altering lines or stock.
4. **Deleting a Transaction (`SCR-06`, `SCR-09`)**:
   - `TransactionService.deleteTransaction()` requires secret password verification.
5. **Deleting or Resetting the Database (`SCR-38`)**:
   - Clearing local data requires typing `"RESET"` plus the secret password.

---

## 5. Security Watcher & Real-Time Lockout Architecture

To prevent compromised or terminated employees from continuing to trade or view balances on their mobile terminals, the application implements a dual-layer security watcher:

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Super Admin
    participant Cloud as Supabase Remote
    participant Watcher as UserDao.startSecurityWatcher
    participant Terminal as Salesman Device

    Admin->>Cloud: Toggles Staff to Blocked (is_blocked = 1)
    par Realtime WebSocket Channel
        Cloud-->>Watcher: Broadcasts PostgresChangeEvent (sub-second)
    and 10-Second Periodic Polling Fallback
        Watcher->>Cloud: Checks checkRemoteUserBlockedStatus()
    end
    Watcher->>Terminal: Evicts User: handleUserBlocked()
    Terminal->>Terminal: Navigates to AppRoutes.login
    Terminal-->>Admin: Terminal Locked Down
```

1. **Sub-Second Realtime Stream**: Subscribed to Supabase table changes on `users` filtered to `uuid == currentUser.id`.
2. **Periodic Polling Fallback**: Runs every 10 seconds in the background isolate, guaranteeing detection even if WebSockets reconnect.
3. **Immediate Lockout Execution**:
   - Flags `isBlockedNotifier.value = true`.
   - Invokes: `AppRoutes.navigatorKey.currentState.pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);`.
   - Clears active tokens from memory. The employee cannot navigate back or access cached business data.

