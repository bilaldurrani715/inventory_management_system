# 05. Screen Component Analysis & Button Action Dictionary

This document provides an exhaustive structural and behavioral breakdown of all reusable and screen-specific UI components across the application, followed by a complete **Button Action Dictionary** that details the exact execution logic of every button in the project.

---

## 1. Reusable Component Inventory

### 1.1. Navigation & Layout Components

#### 1. `Sidebar` (`lib/presentation/widgets/components/sidebar.dart`)
- **Type**: Stateful Navigation Drawer / Persistent Left Rail.
- **Location**: Rendered on the left side of desktop and tablet views ($\ge 900\text{px}$ breakpoint); accessible via standard hamburger drawer on mobile.
- **Data Displayed**:
  - Active Business Name and Switcher.
  - Active User Name and Role Badge (`SUPER_ADMIN` in Blue, `BRANCH_ADMIN` in Amber, `SALESMAN` in Green).
  - Cloud Sync Status Indicator: Displays live spinning progress icon during sync, green checkmark when synced, or error indicator if failed.
  - Complete Navigation Menu items with localization.
- **Role Restrictions & Visibility Conditions**:
  - `Products`: Hidden from `SALESMAN`.
  - `Investors`: Shown only if `InvoiceTemplateConfig.showInvestors` is true and role is NOT `SALESMAN`.
  - `Salesman Tracking`: Shown only if `showSalesmanInInvoice` is true and role is NOT `SALESMAN`.
  - `Quotation`: Hidden from `SALESMAN`.
  - `Cash Book`: Hidden from `SALESMAN`.
  - `Bank Accounts`: Hidden from `SALESMAN`.
  - `Qarza`: Shown only if `InvoiceTemplateConfig.showQarza` is true and role is NOT `SALESMAN`.
  - `Direct Sales`: Shown only if `InvoiceTemplateConfig.showDirectSales` is true and role is NOT `SALESMAN`.
  - `Reserved Sales`: Shown only if `kAllowReserveStock` is true and role is NOT `SALESMAN`.
  - `Reports Hub`: Hidden from `SALESMAN`.
  - `Staff Management`: Shown ONLY to `SUPER_ADMIN` and `BRANCH_ADMIN`.
  - `Settings`: Available to all.

#### 2. `AppControlBarrier` (`lib/presentation/widgets/app_control_barrier.dart`)
- **Type**: Global Security Overlay / Kill Switch Enforcer.
- **Location**: Root `MaterialApp.builder` wrapping the entire application.
- **Data Displayed**: High-priority alert banner with administrator name, phone number, and customizable suspension message when `app_control.is_active = false`.
- **User Interaction**: Blocks all taps to underlying application screens. Provides "Call Administrator" button to trigger phone dialer and "Refresh Status" to re-check Supabase status.

#### 3. `PageHeader` (`lib/presentation/widgets/components/page_header.dart`)
- **Type**: Standard Screen Header.
- **Location**: Top of content area on desktop/tablet pages.
- **Data Displayed**: Title, subtitle, breadcrumb, and trailing action button slot (e.g. Add, Print, Export).

---

### 1.2. Data Display & Visualization Components

#### 4. `StatCard` (`lib/presentation/widgets/components/stat_card.dart`)
- **Type**: Metric KPI Card.
- **Location**: Dashboard, Products, Cash Book, Qarza, Investors, and Reports screens.
- **Data Displayed**: Metric label, numeric value (formatted via `CurrencyFormatter` or `StockFormatter`), trend indicator percentage, background color tint, and Material icon.
- **User Interaction**: Tappable. Clicking routes to detailed filtered lists (e.g. clicking Low Stock card opens Products list filtered to stock $< 20$).

#### 5. `AppPaginatedTable` (`lib/presentation/widgets/components/app_paginated_table.dart`)
- **Type**: Paginated Data Table (wrapper around `DataTable2`).
- **Location**: Used in Expenses, Products, Ledger, and Transaction lists.
- **Data Displayed**: Tabular columns, sorting arrows, pagination controls (10, 25, 50, 100 rows per page), and page index indicators.
- **Empty State**: Renders empty container with friendly graphic and "No records found" message.

#### 6. `FlChart` Dashboard Trends (`lib/presentation/screens/dashboard/dashboard_screen.dart`)
- **Type**: Interactive Line and Bar Graph (`fl_chart`).
- **Location**: Middle section of Analytics Dashboard.
- **Data Displayed**: 7-day revenue trend curves, showing X-axis date labels and Y-axis currency amounts. Tooltips appear on touch/hover showing exact day revenue.

---

### 1.3. Form Input & Action Components

#### 7. `AppTextField` (`lib/presentation/widgets/components/app_textfield.dart`) & `TextInput` (`text_input.dart`)
- **Type**: Styled Material 3 TextFormField.
- **Features**: Rounded border (12px), subtle focus outline, clear button, prefix icon, optional suffix icon, and validation error label.

#### 8. `AppDropdown` (`lib/presentation/widgets/components/app_dropdown.dart`)
- **Type**: Form Dropdown Button.
- **Features**: Searchable filtering, custom decoration matching `AppTextField`, and support for generic key-value types.

#### 9. `AppSegmentedButton` (`lib/presentation/widgets/components/app_segmented_button.dart`)
- **Type**: Multi-option Segmented Switch.
- **Location**: Used in Invoicing (Sale / Purchase / Returns), Cash Book (All / In / Out), and Debtors/Creditors.

#### 10. `PrimaryButton` & `AppButton` (`lib/presentation/widgets/components/app_button.dart`)
- **Type**: Elevated Action Button.
- **Features**: Built-in loading state with `CircularProgressIndicator`, disabled state styling, optional leading icon, and primary color theming.

---

### 1.4. Specialized Modal Dialogs

#### 11. `AppSecretPasswordDialog` (`lib/presentation/widgets/dialogs/app_secret_password_dialog.dart`)
- **Type**: High-Security Confirmation Dialog.
- **Purpose**: Protects irreversible or sensitive operations:
  - Revealing Net Profit on Dashboard.
  - Viewing confidential product cost prices and supplier purchase history.
  - Editing or deleting historic transactions.
  - Resetting or clearing local database.
- **Logic**: Reads `secret_password` from active user row or fallback `business_settings`. Validates input string against stored secret. Returns `true` if authorized, `false` otherwise.

#### 12. `AppPasswordDialog` (`lib/presentation/widgets/dialogs/app_password_dialog.dart`)
- **Type**: PIN Entry Modal.
- **Purpose**: Authenticates standard user identity prior to administrative actions.

#### 13. `AppConfirmDialog` (`lib/presentation/widgets/dialogs/app_confirm_dialog.dart`)
- **Type**: Destructive Action Confirmation Modal.
- **Purpose**: Prompts user confirmation prior to deleting records (e.g. "Are you sure you want to delete this product?").

#### 14. `AddPartyDialog` (`lib/presentation/widgets/dialogs/add_party_dialog.dart`)
- **Type**: Customer / Supplier Creation Dialog.
- **Features**: Built-in `ContactHelper.pickContact()` button allowing user to import contacts from native mobile address book.

---

## 2. Comprehensive Button Action Dictionary

| Button Label | Screen & Location | Purpose | UI Action | Function Called | Exact Result |
|---|---|---|---|---|---|
| **Login / Sign In** | `SCR-01` Auth Screen | Authenticate user account | Click button | `_submit()` -> `Supabase.auth.signInWithPassword()` | Verifies credentials; checks remote business; opens Dashboard |
| **Set Security PIN** | `SCR-01` Auth Screen | Store hardware PIN | Click button | `_submit()` -> `UserDao.setPassword(pin)` | Saves PIN to secure hardware storage; unlocks application |
| **Restore from Cloud**| `SCR-01` Auth Screen | Download all remote data | Click button | `CloudSyncService.restoreAllFromCloud()` | Wipes local DB; imports 31 tables from Supabase; redirects to Dashboard |
| **Switch Language** | App Bar (Global) | Toggle English / Urdu | Click icon / dropdown | `LocaleProvider.setLocale(Locale('en'/'ur'))` | Re-renders entire UI with chosen translation and text direction |
| **Sync Now** | Header / Sidebar / Settings| Force instant cloud sync | Click cloud icon | `CloudSyncService.sync()` | Scans modified rows (`is_synced = 0`); uploads to Supabase; pulls remote updates |
| **Reveal Profit** | `SCR-02` Dashboard | Show hidden net profit | Tap Profit Stat Card | `_toggleProfitVisibility()` | Shows `AppSecretPasswordDialog`; if PIN valid, reveals masked profit |
| **Scan Barcode** | `SCR-03` Retail POS | Rapid barcode item addition | Hardware scan / Enter | `_handleBarcodeSubmitted(barcode)` | Queries `products.barcode`; increments cart quantity; refocuses field |
| **Cart + / -** | `SCR-03` Retail POS | Change item quantity | Tap `+` or `-` icon | `_updateItemQuantity(index, newQty)` | Recalculates cart subtotal, taxes, and grand total |
| **Clear Cart** | `SCR-03` Retail POS | Discard current checkout | Click trash icon | `_clearCart()` | Resets cart array to empty; refocuses barcode field |
| **Complete Checkout** | `SCR-03` Retail POS | Finalize POS sale & slip | Click "Charge" button | `_completeCheckout(printThermal: true)` | Deducts stock; inserts transaction; updates cash; sends print job to thermal printer |
| **Sale / Purchase** | `SCR-04` Invoicing | Toggle bill direction | Click Segmented Button | `_flowSelector()` -> `setState` | Changes polarity; reloads party list; generates next sale/purchase bill number |
| **Transaction Date** | `SCR-04` Invoicing | Back-date or set bill date| Tap date field | `showDatePicker(...)` | Updates `paymentDate`; adjusts debt aging schedule |
| **+ Add Party** | `SCR-04` Invoicing | Create client on the fly | Click `+` next to Party | `showDialog(AddPartyDialog())` | Saves new party to `parties`; auto-selects newly created party in bill |
| **+ Add Row** | `SCR-04` Invoicing | Add new item row to bill | Click "Add Item" button | `setState(() => items.add(_ItemRow()))`| Inserts blank item row into table |
| **Remove Row** | `SCR-04` Invoicing | Delete item from bill | Click red trash icon | `setState(() => items.removeAt(index))`| Removes row; deducts amount from invoice subtotal |
| **Save & Print** | `SCR-04` Invoicing | Finalize bill & print A4 | Click "Save & Print" | `_saveTransaction()` -> `PdfService.generateInvoicePdf()` | Persists transaction; updates stock/khata; launches printable PDF invoice |
| **Save & Print Slip** | `SCR-04` Invoicing | Finalize bill & thermal | Click "Print Slip" | `_saveTransaction()` -> `PdfService.generateThermalReceipt()` | Persists transaction; prints 58mm/80mm receipt |
| **Find Original Bill**| `SCR-05` Returns Tab | Look up bill for return | Click search icon | `TransactionDao.fetchBillItems(billNo)` | Pre-populates return items, original rates, and remaining returnable quantities |
| **Process Return** | `SCR-05` Returns Tab | Complete product return | Click "Submit Return" | `TransactionService.createTransaction(type: 'return')`| Restores physical stock to batch; credits/refunds customer; updates khata |
| **Save Edited Bill** | `SCR-06` Tx Edit Screen | Save modified bill | Click "Save Changes" | `_save()` -> `AppSecretPasswordDialog` | Prompts secret PIN; rolls back old stock/khata; applies new items and amounts |
| **Delete Transaction**| `SCR-06` / `SCR-09` | Permanently remove bill | Click Delete icon button| `TransactionService.deleteTransaction(id)` | Prompts secret PIN; reverses stock; restores party balance; sets `is_deleted = 1` |
| **Add Product** | `SCR-07` Products | Register new inventory item| Click "Add Product" FAB | `_showAddProductDialog()` | Inserts product row into `products` and initial batch into `stock_batches` |
| **Add Stock** | `SCR-07` Products | Quick stock increment | Click "Add Stock" icon | `_showAddStockDialog(product)` | Creates new batch in `stock_batches`; updates cached product total |
| **Adjust Stock** | `SCR-07` Products | Physical count adjustment | Click "Adjust" icon | `_showStockAdjustmentDialog(product)` | Increases, decreases, or zeroes out inventory; logs entry in `stock_adjustments` |
| **View Secret Info** | `SCR-07` Products | View cost & batch history | Click "Eye" / Secret icon| `_showSecretProductDetails(product)` | Prompts secret PIN; reveals purchase rate, supplier source, and profit margin |
| **Delete Product** | `SCR-07` Products | Soft delete product | Click Trash icon | `ProductDao.deleteProduct(id)` | Verifies no active transactions exist; sets `is_deleted = 1` |
| **Receive Payment** | `SCR-08` Party List | Record customer receipt | Click "Receive" button | `_openSettlement(party, isCustomer: true)`| Inserts payment into `cash_entries`/`bank_transactions`; reduces customer debt |
| **Pay Supplier** | `SCR-08` Party List | Record supplier payment | Click "Pay" button | `_openSettlement(party, isCustomer: false)`| Inserts disbursement; reduces supplier payable |
| **Delete Party** | `SCR-08` Party List | Remove party account | Click Trash icon | `PartyDao.deleteParty(id)` | Checks transaction count; blocks if history exists; soft deletes party |
| **WhatsApp Share** | `SCR-09` Party Ledger | Send balance statement | Click WhatsApp icon | `_showWhatsAppDialog()` -> `launchUrl(whatsappUri)` | Launches WhatsApp app with formatted debt statement text |
| **Export Statement** | `SCR-09` Party Ledger | Generate PDF Khata slip | Click Print icon | `PdfService.generatePartyStatement()` | Renders official party ledger statement PDF |
| **Cash In** | `SCR-11` Cash Book | Record cash injection | Click green "Cash In" | `showModalBottomSheet(CashInOutBottomSheet(isCashIn: true))` | Records cash entry; credits chosen account; increases drawer cash |
| **Cash Out** | `SCR-11` Cash Book | Record cash withdrawal | Click red "Cash Out" | `showModalBottomSheet(CashInOutBottomSheet(isCashIn: false))` | Records cash entry; debits chosen account; decreases drawer cash |
| **Transfer Funds** | `SCR-11` Cash Book | Transfer between accounts | Click "Transfer" button | `showDialog(AccountTransferDialog())` | Atomically transfers funds between cash and bank or between two banks |
| **Save Direct Sale** | `SCR-15` Direct Sales | Save brokerage deal | Click "Save Deal" | `DirectSalesDao.insert()` | Records pass-through sale; updates supplier and customer balances directly |
| **Release Reserved** | `SCR-16` Reserved Sales | Deliver locked stock | Click "Release" button | `TransactionDao.releaseReservedItem()` | Deducts units from active batch; updates status to `COMPLETED` |
| **Generate Quotation**| `SCR-18` Quotation | Print price estimate | Click "Generate PDF" | `PdfService.generateInvoicePdf(isQuotation: true)` | Renders estimate PDF without touching database inventory or ledger |
| **Add Bank Account** | `SCR-19` Bank Accounts | Register new bank | Click "Add Bank" button | `_showAddAccountDialog()` | Inserts bank profile into `bank_accounts` |
| **Add Loan Entry** | `SCR-24` Qarza Dashboard| Record loan give/take | Click "Quick Entry" | `_showQuickEntryDialog()` | Inserts row in `qarza_transactions`; updates `qarza_persons.balance` |
| **Add Staff User** | `SCR-39` Staff Screen | Create employee login | Click "Add Staff" button | `UserDao.createStaffAccount(...)` | Creates Supabase auth user; inserts role in `users`; assigns branch |
| **Block / Unblock Staff**| `SCR-39` Staff Screen | Lockout staff account | Toggle Switch | `UserDao.toggleUserBlocked(userId, isBlocked)` | Sets `is_blocked = 1` in Supabase; security watcher instantly locks out staff terminal |
| **Reset Database** | `SCR-38` Business Settings| Wipe all local records | Click "Reset DB" button | Prompts secret PIN & confirmation text | Truncates local SQLite database; resets schema to version 34 |
| **Logout** | `SCR-37` Settings | Sign out of terminal | Click "Logout" button | `Supabase.auth.signOut()` -> `AppRoutes.login` | Clears active session; redirects user to initial login screen |

