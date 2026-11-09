# 04. Category B: Data Entry & Data Management Screens

This document provides exhaustive documentation for all 20 Category B (Data Entry & Data Management) screens and modals. Every input field, validation rule, dependent calculation, form submission lifecycle, and database impact is analyzed in full detail.

---

## Screen SCR-01: Authentication, Login & Setup Screen

### 1. Metadata
- **Screen ID**: `SCR-01`
- **Screen Name**: Authentication, Login & Setup Screen
- **Source Code Location**: `lib/presentation/screens/auth/login_screen.dart`
- **Screen Purpose**: Controls initial business database setup, cloud user login/signup, hardware-backed PIN creation, local offline PIN entry, biometric fingerprint unlock, and cloud database restore.
- **Access Roles**: Unauthenticated / Public.
- **Navigation Path**: Initial application route `AppRoutes.login` (`/login`).

### 2. Input Fields Specification

#### Mode 1: Cloud Email Login / Signup (`AuthMode.emailLogin` / `AuthMode.emailSignup`)
| Property | Description |
|---|---|
| Field Name | `emailCtrl` |
| Label | Email Address |
| Input Type | Text (Email Address keyboard) |
| Required | Yes |
| Default Value | Empty string |
| Validation | Must not be empty; must match email regex format `^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$` |
| Data Source | User input |
| Database Mapping | Supabase Auth (`auth.users.email`) & `public.users.email` |
| Dependencies | Determines account identity |
| Behavior | Validated on submit |

| Property | Description |
|---|---|
| Field Name | `passCtrl` |
| Label | Password |
| Input Type | Text (Obscured password) |
| Required | Yes |
| Default Value | Empty string |
| Validation | Minimum 6 characters |
| Data Source | User input |
| Database Mapping | Supabase Auth (`auth.users.encrypted_password`) |
| Dependencies | Verified against Supabase Auth service |
| Behavior | Toggled visible/obscured via eye icon |

#### Mode 2: Local PIN Creation & Login (`AuthMode.createPin` / `AuthMode.localLogin`)
| Property | Description |
|---|---|
| Field Name | `passCtrl` |
| Label | 4-6 Digit Security PIN |
| Input Type | Number (PIN Keyboard) |
| Required | Yes |
| Default Value | Empty string |
| Validation | Must be 4 to 6 numeric digits |
| Data Source | User input |
| Database Mapping | Hardware Secure Storage via `flutter_secure_storage` key `user_pin` & `users.password` |
| Dependencies | Confirmed by `confirmCtrl` in `createPin` mode |
| Behavior | Submits automatically or on button click; unlocks local database |

### 3. Submission Logic & Database Tables Affected
1. **Cloud Authentication**: Calls `Supabase.instance.client.auth.signInWithPassword()` or `signUp()`.
2. **First-run Check**: Calls RPC `check_has_super_admin`. If no super admin exists, first registering user becomes `SUPER_ADMIN`. If already configured, rejects unauthorized signups.
3. **Cloud Restore Flow**: If local database has no business (`hasBusiness() == false`), triggers `CloudSyncService.restoreAllFromCloud()`, pulling all 31 tables from PostgreSQL into local SQLite.
4. **Biometric Integration**: Calls `local_auth.authenticate()` for fingerprint / face ID unlock.
5. **Success Result**: Navigates to `AppRoutes.dashboard` via `pushNamedAndRemoveUntil`.

---

## Screen SCR-03: Retail Point of Sale (POS)

### 1. Metadata
- **Screen ID**: `SCR-03`
- **Screen Name**: Retail Point of Sale (POS)
- **Source Code Location**: `lib/presentation/screens/pos/retail_pos_screen.dart`
- **Screen Purpose**: High-speed counter checkout screen with continuous barcode scanning, instant cart additions, sub-unit toggling, customer allocation, and thermal receipt printing.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`.
- **Navigation Path**: Sidebar / Bottom Bar -> "POS" (`AppRoutes.pos`).

### 2. Input Fields Specification

| Property | Description |
|---|---|
| Field Name | `barcodeCtrl` |
| Label | Scan Barcode / Search Product |
| Input Type | Text (Auto-focused) |
| Required | Optional (used for barcode scanner input) |
| Default Value | Empty string |
| Validation | None |
| Data Source | Hardware USB/Bluetooth Barcode Scanner or manual text |
| Database Mapping | `products.barcode` |
| Dependencies | Triggers `_handleBarcodeSubmitted` |
| Behavior | On barcode scanned, instantly matches product, adds 1 unit to cart, clears field, and refocuses |

| Property | Description |
|---|---|
| Field Name | `cartItem.qty` |
| Label | Item Quantity |
| Input Type | Number (Decimal allowed) |
| Required | Yes |
| Default Value | `1.0` |
| Validation | Must be $> 0$; warning if $> \text{available stock}$ |
| Data Source | User input / Cart increment buttons |
| Database Mapping | `transaction_items.quantity` & `transaction_items.base_quantity` |
| Dependencies | Multiplied by item sale price to calculate `lineTotal` |
| Behavior | Live updates cart subtotal and grand total |

| Property | Description |
|---|---|
| Field Name | `tenderedAmountCtrl` |
| Label | Amount Received (Tendered) |
| Input Type | Number (Decimal allowed) |
| Required | Yes |
| Default Value | Grand total amount |
| Validation | Must be $\ge 0$ |
| Data Source | User input or quick denomination chips (Rs. 500, 1000, 5000) |
| Database Mapping | `payment_details.amount` & `cash_entries.amount` |
| Dependencies | Generates `Change Return`: $\text{Tendered} - \text{Grand Total}$ |
| Behavior | Dynamically displays change to return to customer |

| Property | Description |
|---|---|
| Field Name | `selectedPartyId` |
| Label | Customer |
| Input Type | Dropdown / Search Dialog |
| Required | Yes (Defaults to Walk-in Customer) |
| Default Value | ID of "Walk-in Customer" (`getOrCreateWalkInCustomer`) |
| Validation | Must reference valid row in `parties` |
| Data Source | `parties` table (`type = 'customer'`) |
| Database Mapping | `transactions.party_id` |
| Dependencies | Any unpaid balance ($\text{Grand Total} - \text{Tendered}$) is charged to party balance |
| Behavior | If customer has credit, balance updates on checkout |

| Property | Description |
|---|---|
| Field Name | `paymentMethod` |
| Label | Payment Method |
| Input Type | Segmented Toggle (`Cash`, `Bank`, `Credit`) |
| Required | Yes |
| Default Value | `Cash` |
| Validation | Valid enum |
| Data Source | Selection |
| Database Mapping | `payment_details.payment_type` |
| Dependencies | If `Bank`, shows `bankAccountDropdown` |
| Behavior | Routes funds to `cash_entries` or `bank_transactions` |

### 3. Submission Lifecycle & Database Impact
- **Function Called**: `_completeCheckout({required bool printThermal})` -> invokes `TransactionService.createTransaction()`.
- **Tables Affected**:
  - `transactions`: Inserts master header (`type = 'sale'`, `bill_no`, `total`, `party_id`).
  - `transaction_items`: Inserts line items (`product_id`, `batch_id`, `quantity`, `price`).
  - `stock_batches`: Deducts physical inventory from batch (`remaining_qty = remaining_qty - qty`).
  - `products`: Updates cached stock aggregate.
  - `cash_entries` / `bank_transactions`: Logs liquid receipt.
  - `payment_details`: Records payment split.
  - `journal_entries` & `journal_lines`: Posts double-entry bookkeeping lines (DR Cash, CR Sales).
- **Thermal Slip**: Immediately calls `PdfService.generateThermalReceipt()` and sends ESC/POS raster to printer.

---

## Screen SCR-04: Wholesale Invoicing (New Sale & New Purchase)

### 1. Metadata
- **Screen ID**: `SCR-04`
- **Screen Name**: Wholesale Invoicing
- **Source Code Location**: `lib/presentation/screens/transactions/transaction_screen.dart`
- **Screen Purpose**: Commercial distributor billing screen supporting multi-item wholesale sales, supplier purchase bills, batch selection, custom pricing, transport/labour charges, and credit settlements.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`.
- **Navigation Path**: Sidebar / Bottom Bar -> "New Transaction" (`AppRoutes.transaction`).

### 2. Input Fields Specification

| Property | Description |
|---|---|
| Field Name | `flow` |
| Label | Transaction Mode |
| Input Type | Segmented Button (`Sale`, `Purchase`, `Returns`) |
| Required | Yes |
| Default Value | `Sale` (CashFlow.cashIn) |
| Validation | Mandatory selection |
| Data Source | State selector |
| Database Mapping | `transactions.type` (`sale` vs `purchase`) |
| Dependencies | Switches parties between Customers and Suppliers; re-generates bill number |
| Behavior | Sets form accounting polarity |

| Property | Description |
|---|---|
| Field Name | `paymentDate` |
| Label | Transaction Date |
| Input Type | Date Picker |
| Required | Yes |
| Default Value | `DateTime.now()` |
| Validation | Valid date between 2020 and today |
| Data Source | Calendar modal |
| Database Mapping | `transactions.transaction_date` & `transactions.created_at` |
| Dependencies | Affects financial reporting periods and debt aging |
| Behavior | Stored as ISO8601 string |

| Property | Description |
|---|---|
| Field Name | `selectedPartyId` |
| Label | Party (Customer / Supplier) |
| Input Type | Searchable Dropdown with `+` Add Party button |
| Required | Yes |
| Default Value | `null` |
| Validation | Must not be null |
| Data Source | `parties` table filtered by `type` |
| Database Mapping | `transactions.party_id` |
| Dependencies | Loads party's current previous balance |
| Behavior | Displays Previous Balance & Net Balance |

| Property | Description |
|---|---|
| Field Name | `billNoCtrl` |
| Label | Bill Number / Invoice No |
| Input Type | Text |
| Required | Yes |
| Default Value | Auto-generated via `TransactionDao.getNextSaleBillNo` (e.g. `INV-1001`) |
| Validation | Must not be empty; must be unique per business |
| Data Source | System auto-increment counter or manual supplier invoice no |
| Database Mapping | `transactions.bill_no` |
| Dependencies | Indexed for search |
| Behavior | User can override with manual bill number |

| Property | Description |
|---|---|
| Field Name | `selectedSalesman` |
| Label | Salesman / Booking Agent |
| Input Type | Dropdown |
| Required | Optional (Mandatory if enabled in settings) |
| Default Value | `null` |
| Validation | String name |
| Data Source | `users` (role `SALESMAN`) & `salesman_dao` |
| Database Mapping | `transactions.salesman` |
| Dependencies | Filters salesman commission and performance reports |
| Behavior | Stored directly in transaction row |

#### Items Table (Dynamic Row Addition)
| Property | Description |
|---|---|
| Field Name | `item.productId` |
| Label | Select Product |
| Input Type | Searchable Autocomplete Dropdown |
| Required | Yes |
| Default Value | `null` |
| Validation | Must be selected |
| Data Source | `products` table |
| Database Mapping | `transaction_items.product_id` |
| Dependencies | Populates available batches, default sale price, and cost price |
| Behavior | Updates row details on selection |

| Property | Description |
|---|---|
| Field Name | `item.batchId` |
| Label | Stock Batch |
| Input Type | Dropdown |
| Required | Yes for Sale; Auto-generated for Purchase |
| Default Value | First available non-empty batch |
| Validation | Must have remaining quantity $\ge \text{quantity}$ |
| Data Source | `stock_batches` table |
| Database Mapping | `transaction_items.batch_id` |
| Dependencies | Deducts stock from selected batch |
| Behavior | Displays batch number, purchase rate, and remaining stock |

| Property | Description |
|---|---|
| Field Name | `item.quantityCtrl` |
| Label | Quantity |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `1` |
| Validation | Must be $> 0$ |
| Data Source | User input |
| Database Mapping | `transaction_items.quantity` |
| Dependencies | Multiplied by price to compute `itemTotal` |
| Behavior | Live updates invoice total |

| Property | Description |
|---|---|
| Field Name | `item.priceCtrl` |
| Label | Unit Price / Rate |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `product.sale_price` |
| Validation | Must be $\ge 0$ |
| Data Source | User input |
| Database Mapping | `transaction_items.price` |
| Dependencies | Line total: $\text{Quantity} \times \text{Price}$ |
| Behavior | Updates subtotal |

| Property | Description |
|---|---|
| Field Name | `item.discountPercentCtrl` |
| Label | Line Discount % |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.0` |
| Validation | $0 \le \text{Discount} \le 100$ |
| Data Source | User input (Condition: `showProductDiscount = true`) |
| Database Mapping | Calculated into line total |
| Dependencies | Reduces line total |
| Behavior | $\text{Effective Price} = \text{Price} \times (1 - \text{Discount} / 100)$ |

#### Charges & Payment Breakdown
| Property | Description |
|---|---|
| Field Name | `transportCtrl` |
| Label | Freight / Transport Charge |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.0` |
| Validation | $\ge 0$ |
| Data Source | User input |
| Database Mapping | `transaction_charges` (`type = 'transport'`, `amount`) |
| Dependencies | Borne by Company or Supplier (via toggle checkbox) |
| Behavior | Added to Grand Total |

| Property | Description |
|---|---|
| Field Name | `labourCtrl` |
| Label | Labour / Loading Charge |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.0` |
| Validation | $\ge 0$ |
| Data Source | User input |
| Database Mapping | `transaction_charges` (`type = 'labour'`, `amount`) |
| Dependencies | Borne by Company or Supplier |
| Behavior | Added to Grand Total |

| Property | Description |
|---|---|
| Field Name | `paidAmountCtrl` |
| Label | Amount Paid / Received |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` or Grand Total |
| Validation | $0 \le \text{Paid} \le \text{Grand Total}$ |
| Data Source | User input |
| Database Mapping | `payment_details.amount` |
| Dependencies | $\text{Remaining Balance} = \text{Grand Total} - \text{Paid}$ |
| Behavior | Remaining balance added to party khata |

### 3. Submission Lifecycle & Database Impact
- **Method**: `TransactionService.createTransaction()` inside atomic `db.transaction()`.
- **Database Tables Mutated**:
  1. `transactions`: Creates master bill row.
  2. `transaction_items`: Inserts line items.
  3. `stock_batches`: Deducts sold batch quantity or creates new batch for purchase.
  4. `products`: Reconciles cached total stock.
  5. `product_materials`: If BOM enabled, deducts raw material quantities.
  6. `transaction_charges`: Records transport and labour costs.
  7. `parties`: Updates running debt balance.
  8. `cash_entries` / `bank_transactions`: Records initial payment.
  9. `journal_entries` & `journal_lines`: Double-entry accounting lines posted.

---

## Screen SCR-05: Transaction Return Processing Tab

### 1. Metadata
- **Screen ID**: `SCR-05`
- **Screen Name**: Transaction Return Processing Tab
- **Source Code Location**: `lib/presentation/screens/transaction_return_screen.dart`
- **Screen Purpose**: Processes customer sales returns or supplier purchase returns against original bills or as unlinked direct returns.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`.
- **Navigation Path**: Mode toggle "Returns" in `transaction_screen.dart`.

### 2. Input Fields Specification
| Property | Description |
|---|---|
| Field Name | `returnType` |
| Label | Return Classification |
| Input Type | Segmented Button (`Sale Return`, `Purchase Return`) |
| Required | Yes |
| Default Value | `Sale Return` |
| Validation | Mandatory |
| Data Source | Selector |
| Database Mapping | `transactions.type` (`sale_return` / `purchase_return`) |
| Dependencies | Changes party selection and stock direction |
| Behavior | Sale return increases stock; purchase return decreases stock |

| Property | Description |
|---|---|
| Field Name | `originalBillNoCtrl` |
| Label | Search Original Bill No |
| Input Type | Text with Search Icon button |
| Required | Optional (Mandatory for bill-linked returns) |
| Default Value | Empty |
| Validation | Must match existing non-deleted transaction bill number |
| Data Source | `transactions` table lookup |
| Database Mapping | Linked via original bill reference |
| Dependencies | Automatically loads original items, sale prices, and previous return quantities |
| Behavior | Pre-fills returnable items table |

| Property | Description |
|---|---|
| Field Name | `returnQtyCtrl` |
| Label | Return Quantity |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $0 \le \text{Return Qty} \le (\text{Original Qty} - \text{Already Returned Qty})$ |
| Data Source | User input |
| Database Mapping | `transaction_items.quantity` (marked negative or return type) |
| Dependencies | Multiplied by original effective price |
| Behavior | Prevents returning more units than originally billed |

### 3. Submission Lifecycle & Database Impact
- **Stock Restoration**: Calls `_restorePhysicalStock()` in `TransactionService`, allocating returned units back into active `stock_batches` and updating `products.stock`.
- **Financial Adjustment**: Debits/credits party balance to reflect invoice reduction, issues cash refund or updates ledger balance, and posts reversing journal entries.

---

## Screen SCR-06: Transaction Edit Screen

### 1. Metadata
- **Screen ID**: `SCR-06`
- **Screen Name**: Transaction Edit Screen
- **Source Code Location**: `lib/presentation/screens/transaction_edit_screen.dart`
- **Screen Purpose**: Administrative modification of historic transactions (change prices, edit quantities, add/remove items, adjust charges).
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Strictly protected by admin secret password).
- **Navigation Path**: `AppRoutes.transactionEdit` (`/transaction-edit`) passed with `transactionId` argument.

### 2. Security & Submission Logic
1. **Security Gate**: Before saving changes, invokes `AppSecretPasswordDialog.confirm(context)`. The user must enter the administrative secret password.
2. **Atomic Rollback & Reapply**:
   - Reverses old stock movements across `stock_batches`.
   - Reverses old khata balance adjustments on `parties`.
   - Deletes old `transaction_items`, `transaction_charges`, `journal_entries`, and `payment_details`.
   - Re-applies updated line items with new quantities and prices.
   - Re-evaluates stock batch deductions and party balance.
   - Updates `transactions.updated_at` and sets `is_synced = 0`.

---

## Screen SCR-07: Product Management Screen (Modals)

### 1. Metadata
- **Screen ID**: `SCR-07`
- **Screen Name**: Product Management Screen
- **Source Code Location**: `lib/presentation/screens/products/products_screen.dart`
- **Screen Purpose**: Add, edit, delete, adjust stock, configure BOM raw materials, and view secret cost metrics for products.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`).
- **Navigation Path**: Sidebar -> "Products" (`AppRoutes.products`).

### 2. Add / Edit Product Modal Fields (`_showAddProductDialog`)
| Property | Description |
|---|---|
| Field Name | `nameCtrl` |
| Label | Product Name |
| Input Type | Text |
| Required | Yes |
| Default Value | Empty string |
| Validation | Must not be empty; minimum 2 characters |
| Data Source | User input |
| Database Mapping | `products.name` |
| Dependencies | Primary catalog identifier |
| Behavior | Indexed for fast search |

| Property | Description |
|---|---|
| Field Name | `unitCtrl` |
| Label | Base Unit |
| Input Type | Dropdown / Text (`PCS`, `KG`, `LTR`, `BOX`, `MTR`, `PACK`) |
| Required | Yes |
| Default Value | `PCS` |
| Validation | Must not be empty |
| Data Source | Dropdown list |
| Database Mapping | `products.unit` |
| Dependencies | Displayed on invoice and POS |
| Behavior | Baseline unit for inventory |

| Property | Description |
|---|---|
| Field Name | `salePriceCtrl` |
| Label | Default Sale Price |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | Must be $\ge 0$ |
| Data Source | User input |
| Database Mapping | `products.sale_price` |
| Dependencies | Auto-populates wholesale and POS price |
| Behavior | Default selling rate |

| Property | Description |
|---|---|
| Field Name | `costPriceCtrl` |
| Label | Default Cost Price |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.0` |
| Validation | Must be $\ge 0$ |
| Data Source | User input |
| Database Mapping | `products.cost_price` |
| Dependencies | Fallback valuation rate if no batch exists |
| Behavior | Used in profit margin calculations |

| Property | Description |
|---|---|
| Field Name | `initialStockCtrl` |
| Label | Initial Opening Stock |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.0` |
| Validation | Must be $\ge 0$ |
| Data Source | User input (Add mode only) |
| Database Mapping | `products.stock` & creates initial row in `stock_batches` |
| Dependencies | Establishes starting batch |
| Behavior | Creates batch with code `BATCH-INIT` |

| Property | Description |
|---|---|
| Field Name | `barcodeCtrl` |
| Label | Barcode / SKU |
| Input Type | Text |
| Required | Optional |
| Default Value | Empty string |
| Validation | Must be unique per business |
| Data Source | User input / Barcode scanner |
| Database Mapping | `products.barcode` |
| Dependencies | Fast POS barcode lookup |
| Behavior | Indexed for $O(1)$ product retrieval |

### 3. Stock Adjustment Modal Fields (`_showStockAdjustmentDialog`)
| Property | Description |
|---|---|
| Field Name | `adjustmentType` |
| Label | Adjustment Action |
| Input Type | Radio / Toggle (`Add Stock`, `Reduce Stock`, `Zero-Out Inventory`) |
| Required | Yes |
| Default Value | `Add Stock` |
| Validation | Mandatory |
| Data Source | Selection |
| Database Mapping | `stock_adjustments.adjustment_type` |
| Dependencies | Zero-out forces quantity to current total stock |
| Behavior | Sets adjustment operation |

| Property | Description |
|---|---|
| Field Name | `adjustQtyCtrl` |
| Label | Quantity to Adjust |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $> 0$; if reducing, must not exceed available stock |
| Data Source | User input |
| Database Mapping | `stock_adjustments.quantity` |
| Dependencies | Mutates `stock_batches.remaining_qty` and `products.stock` |
| Behavior | Modifies inventory directly |

| Property | Description |
|---|---|
| Field Name | `reasonCtrl` |
| Label | Reason / Notes |
| Input Type | Text (e.g. `Damage`, `Theft`, `Physical Audit Count`, `Expiry`) |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input |
| Database Mapping | `stock_adjustments.reason` |
| Dependencies | Permanent audit trail |
| Behavior | Stored in `stock_adjustments` for historical compliance |

---

## Screen SCR-08: Party Management Screen (Modals)

### 1. Metadata
- **Screen ID**: `SCR-08`
- **Screen Name**: Party Management Screen
- **Source Code Location**: `lib/presentation/screens/PartyLedger/party_list_screen.dart`
- **Screen Purpose**: Manage customers and suppliers, import contacts from phone, and process direct debt collections or supplier disbursements.
- **Access Roles**: All Roles.
- **Navigation Path**: Sidebar -> "Parties" (`AppRoutes.parties`).

### 2. Add Party Modal Fields (`AddPartyDialog`)
| Property | Description |
|---|---|
| Field Name | `_nameCtrl` |
| Label | Name |
| Input Type | Text with Contact Picker icon |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input or imported via `ContactHelper.pickContact()` |
| Database Mapping | `parties.name` |
| Dependencies | Primary Khata party name |
| Behavior | Automatically creates party account in `accounts` |

| Property | Description |
|---|---|
| Field Name | `_phoneCtrl` |
| Label | Phone (optional) |
| Input Type | Text (Phone keyboard) |
| Required | Optional |
| Default Value | Empty |
| Validation | Valid phone format |
| Data Source | User input / Contact book |
| Database Mapping | `parties.phone` |
| Dependencies | Used for WhatsApp statement dispatch |
| Behavior | Cleaned of dashes/spaces |

| Property | Description |
|---|---|
| Field Name | `_addressCtrl` |
| Label | Address (optional) |
| Input Type | Text (Multi-line) |
| Required | Optional |
| Default Value | Empty |
| Validation | None |
| Data Source | User input |
| Database Mapping | `parties.address` |
| Dependencies | Displayed on formal invoice letterhead |
| Behavior | Stored in `parties` |

| Property | Description |
|---|---|
| Field Name | `_balanceCtrl` |
| Label | Opening Balance (optional) |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.00` |
| Validation | Valid decimal |
| Data Source | User input |
| Database Mapping | `parties.balance` & `parties.opening_balance` |
| Dependencies | Baseline debtor/creditor amount |
| Behavior | Initializes party starting ledger line |

### 3. Payment Settlement Modal Fields (`_openSettlement`)
| Property | Description |
|---|---|
| Field Name | `paymentMode` |
| Label | Payment Mode |
| Input Type | Segmented Button (`Cash`, `Bank`) |
| Required | Yes |
| Default Value | `Cash` |
| Validation | Mandatory |
| Data Source | Selection |
| Database Mapping | Determines `cash_entries` vs `bank_transactions` |
| Dependencies | If `Bank`, displays bank account selector |
| Behavior | Directs liquid fund movement |

| Property | Description |
|---|---|
| Field Name | `billAllocation` |
| Label | Payment Allocation |
| Input Type | Dropdown (`All Bills (Account Payment)` or Specific Pending Invoice) |
| Required | Yes |
| Default Value | `All Bills` |
| Validation | Mandatory |
| Data Source | `PartyDao.getPendingBills(partyId)` |
| Database Mapping | `payment_details.transaction_id` |
| Dependencies | If specific bill selected, limits max payment to pending bill amount |
| Behavior | Clears specific bill or applies lump-sum reduction |

| Property | Description |
|---|---|
| Field Name | `amountCtrl` |
| Label | Settlement Amount |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | Pending bill amount or full debt |
| Validation | $> 0$ |
| Data Source | User input |
| Database Mapping | `cash_entries.amount` / `bank_transactions.amount` |
| Dependencies | Deducted from `parties.balance` |
| Behavior | Records payment and reconciles running balance |

---

## Screen SCR-10: Business Expense Ledger (Modal)

### 1. Metadata
- **Screen ID**: `SCR-10`
- **Screen Name**: Business Expense Ledger
- **Source Code Location**: `lib/presentation/screens/Expense/expense_screen.dart` & `lib/presentation/widgets/components/add_expense_dialog.dart`
- **Screen Purpose**: Record daily operational expenditures with cash drawer deductions.
- **Access Roles**: All Roles.
- **Navigation Path**: Sidebar -> "Expenses" (`AppRoutes.expenses`).

### 2. Input Fields Specification (`AddExpenseDialog`)
| Property | Description |
|---|---|
| Field Name | `titleCtrl` |
| Label | Expense Category / Title |
| Input Type | Text with Quick Category Dropdown |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input or presets (`Rent`, `Electricity`, `Salaries`, `Tea`, `Transport`, `Packaging`) |
| Database Mapping | `expenses.title` |
| Dependencies | Category reporting |
| Behavior | Saved to `expenses` |

| Property | Description |
|---|---|
| Field Name | `amountCtrl` |
| Label | Amount |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $> 0$ |
| Data Source | User input |
| Database Mapping | `expenses.amount` |
| Dependencies | Triggers automatic Cash Out entry in `cash_entries` |
| Behavior | Reduces drawer cash liquidity |

| Property | Description |
|---|---|
| Field Name | `expenseDate` |
| Label | Expense Date |
| Input Type | Date Picker |
| Required | Yes |
| Default Value | `DateTime.now()` |
| Validation | Valid date |
| Data Source | Calendar modal |
| Database Mapping | `expenses.date` |
| Dependencies | Monthly Profit & Loss accounting |
| Behavior | Formatted as ISO8601 |

| Property | Description |
|---|---|
| Field Name | `notesCtrl` |
| Label | Description / Remarks |
| Input Type | Text (Multi-line) |
| Required | Optional |
| Default Value | Empty |
| Validation | None |
| Data Source | User input |
| Database Mapping | `expenses.notes` |
| Dependencies | Audit reference |
| Behavior | Saved with record |

---

## Screen SCR-12: Cash In / Out Entry Modal

### 1. Metadata
- **Screen ID**: `SCR-12`
- **Screen Name**: Cash In / Out Entry Modal
- **Source Code Location**: `lib/presentation/screens/Cash Book/widgets/cash_in_out_bottom_sheet.dart`
- **Screen Purpose**: Manual liquid fund injections or withdrawals across entities (Customer, Supplier, Investor, Direct Cash).
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Cash Book (`SCR-11`) -> Click "Cash In" or "Cash Out".

### 2. Input Fields Specification
| Property | Description |
|---|---|
| Field Name | `_selectedType` |
| Label | Entity Type |
| Input Type | Segmented Selector |
| Required | Yes |
| Default Value | `Customer` (for In) / `Supplier` (for Out) |
| Validation | Mandatory |
| Data Source | Choices: `Customer`, `Supplier`, `Investor`, `Other/Manual` |
| Database Mapping | Determines target table updating |
| Dependencies | Toggles entity dropdown |
| Behavior | Routes accounting posting |

| Property | Description |
|---|---|
| Field Name | `_amountCtrl` |
| Label | Amount |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | Must be $> 0$ |
| Data Source | User input |
| Database Mapping | `cash_entries.amount` |
| Dependencies | Mutates cash in hand or bank balance |
| Behavior | Form validation check |

| Property | Description |
|---|---|
| Field Name | `_paymentMode` |
| Label | Payment Mode |
| Input Type | Radio / Toggle (`Cash`, `Bank`) |
| Required | Yes |
| Default Value | `Cash` |
| Validation | Mandatory |
| Data Source | Selection |
| Database Mapping | `cash_entries` vs `bank_transactions` |
| Dependencies | If `Bank`, displays bank accounts dropdown |
| Behavior | Sets transaction ledger target |

---

## Screen SCR-13: Account Fund Transfer Dialog

### 1. Metadata
- **Screen ID**: `SCR-13`
- **Screen Name**: Account Fund Transfer Dialog
- **Source Code Location**: `lib/presentation/screens/Cash Book/widgets/account_transfer_dialog.dart`
- **Screen Purpose**: Transfer money between physical drawer cash and registered bank accounts, or between two bank accounts.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Cash Book (`SCR-11`) -> "Account Transfer" button.

### 2. Input Fields Specification
| Property | Description |
|---|---|
| Field Name | `_transferType` |
| Label | Transfer Mode |
| Input Type | Radio Selection (`Cash to Bank`, `Bank to Cash`, `Bank to Bank`) |
| Required | Yes |
| Default Value | `Cash to Bank` (`cash_to_bank`) |
| Validation | Mandatory |
| Data Source | Selection |
| Database Mapping | `CashBookDao.recordTransfer` |
| Dependencies | Dynamically updates source and destination dropdowns |
| Behavior | Determines debit and credit accounts |

| Property | Description |
|---|---|
| Field Name | `_fromBankId` |
| Label | Source Bank Account |
| Input Type | Dropdown |
| Required | Conditional (if `bank_to_cash` or `bank_to_bank`) |
| Default Value | `null` |
| Validation | Must not be null; balance must be $\ge \text{transfer amount}$ |
| Data Source | `bank_accounts` |
| Database Mapping | `bank_accounts.id` (source) |
| Dependencies | Must not equal destination bank |
| Behavior | Deducts balance from source bank |

| Property | Description |
|---|---|
| Field Name | `_toBankId` |
| Label | Destination Bank Account |
| Input Type | Dropdown |
| Required | Conditional (if `cash_to_bank` or `bank_to_bank`) |
| Default Value | `null` |
| Validation | Must not be null; must not equal source bank |
| Data Source | `bank_accounts` |
| Database Mapping | `bank_accounts.id` (destination) |
| Dependencies | Validated against source bank |
| Behavior | Increases balance of destination bank |

| Property | Description |
|---|---|
| Field Name | `_amountCtrl` |
| Label | Transfer Amount |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $> 0$; cannot exceed source balance |
| Data Source | User input |
| Database Mapping | Recorded across accounts |
| Dependencies | Transfer liquidity balance |
| Behavior | Validated against available funds |

---

## Screen SCR-15: Direct Sales Entry Form

### 1. Metadata
- **Screen ID**: `SCR-15`
- **Screen Name**: Direct Sales Entry Form
- **Source Code Location**: `lib/presentation/screens/Direct Sales/direct_sale_form.dart`
- **Screen Purpose**: Record pass-through brokerage deals linking a supplier, a customer, and products with independent purchase and selling rates.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Direct Sales Dashboard (`SCR-14`) -> "New Direct Sale" modal.

### 2. Input Fields Specification
| Property | Description |
|---|---|
| Field Name | `selectedSupplierId` |
| Label | Sourcing Supplier |
| Input Type | Searchable Dropdown |
| Required | Yes |
| Default Value | `null` |
| Validation | Must be selected |
| Data Source | `parties` (`type = 'supplier'`) |
| Database Mapping | `direct_sales.supplier_id` |
| Dependencies | Credited with total purchase cost |
| Behavior | Links procurement liability |

| Property | Description |
|---|---|
| Field Name | `selectedCustomerId` |
| Label | Destination Customer |
| Input Type | Searchable Dropdown |
| Required | Yes |
| Default Value | `null` |
| Validation | Must be selected; cannot equal supplier |
| Data Source | `parties` (`type = 'customer'`) |
| Database Mapping | `direct_sales.customer_id` |
| Dependencies | Debited with total sale revenue |
| Behavior | Links customer receivable |

#### Multi-Product Rows
| Property | Description |
|---|---|
| Field Name | `item.productId` |
| Label | Product |
| Input Type | Dropdown |
| Required | Yes |
| Default Value | `null` |
| Validation | Must be selected |
| Data Source | `products` |
| Database Mapping | `direct_sales.product_id` |
| Dependencies | Catalog identification |
| Behavior | Links product record |

| Property | Description |
|---|---|
| Field Name | `item.buyCtrl` |
| Label | Supplier Buying Rate |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $\ge 0$ |
| Data Source | User input |
| Database Mapping | `direct_sales.buy_rate` |
| Dependencies | $\text{Total Buy} = \text{Qty} \times \text{Buy Rate}$ |
| Behavior | Computes supplier payable |

| Property | Description |
|---|---|
| Field Name | `item.saleCtrl` |
| Label | Customer Selling Rate |
| Input Type | Number (Decimal) |
| Required | Yes |
| Default Value | `0.0` |
| Validation | $\ge \text{Buy Rate}$ (warning if selling at loss) |
| Data Source | User input |
| Database Mapping | `direct_sales.sale_rate` |
| Dependencies | $\text{Total Sale} = \text{Qty} \times \text{Sale Rate}$ |
| Behavior | Computes customer receivable |

| Property | Description |
|---|---|
| Field Name | `Margin (Profit)` |
| Label | Calculated Profit Margin |
| Input Type | Non-editable Calculated Label |
| Required | N/A |
| Default Value | `0.0` |
| Validation | Automatic |
| Data Source | Real-time calculation |
| Database Mapping | `direct_sales.profit` |
| Dependencies | $\text{Total Sale} - \text{Total Buy}$ |
| Behavior | Live updates as quantities or rates change |

---

## Screen SCR-16: Reserved Sales Screen (Release Modal)

### 1. Metadata
- **Screen ID**: `SCR-16`
- **Screen Name**: Reserved Sales Screen
- **Source Code Location**: `lib/presentation/screens/reserved_sales.dart`
- **Screen Purpose**: Track advance locked orders and release physical stock when products are delivered to the customer.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Sidebar -> "Reserved Sales" (`AppRoutes.reservedSales`).

### 2. Release Stock Modal Fields
| Property | Description |
|---|---|
| Field Name | `selectedBatchId` |
| Label | Deduct From Stock Batch |
| Input Type | Dropdown |
| Required | Yes |
| Default Value | Batch with earliest creation date |
| Validation | Batch must have $\text{remaining\_qty} \ge \text{reserved quantity}$ |
| Data Source | `stock_batches` |
| Database Mapping | `transaction_items.batch_id` |
| Dependencies | Unlocks reserved line item |
| Behavior | Links batch to line item and deducts physical inventory |

| Property | Description |
|---|---|
| Field Name | `releaseDate` |
| Label | Delivery / Release Date |
| Input Type | Date Picker |
| Required | Yes |
| Default Value | `DateTime.now()` |
| Validation | Valid date |
| Data Source | Calendar modal |
| Database Mapping | `transactions.release_date` |
| Dependencies | Sets status to `COMPLETED` when all items released |
| Behavior | Moves order to `SCR-17` archive |

---

## Screen SCR-18: Quotation / Estimate Builder

### 1. Metadata
- **Screen ID**: `SCR-18`
- **Screen Name**: Quotation / Estimate Builder
- **Source Code Location**: `lib/presentation/screens/quotation/quotation_screen.dart`
- **Screen Purpose**: Build and print price estimates without impacting warehouse stock or customer financial balance.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Sidebar -> "Quotation" (`AppRoutes.quotation`).

### 2. Input Fields Specification
- **Customer Selection**: Searchable customer dropdown or free-text customer name.
- **Quotation Date & Validity**: Expiry date picker.
- **Salesman**: Optional tagging of booking agent.
- **Items Grid**: Product selector, quantity, unit price, line discount %.
- **Additional Charges**: Transport and labour costs.
- **Submission Action**: "Generate PDF" calls `PdfService.generateInvoicePdf(isQuotation: true)`. Does NOT write to `transactions` or modify inventory.

---

## Screen SCR-19: Bank Accounts Management Screen (Modal)

### 1. Metadata
- **Screen ID**: `SCR-19`
- **Screen Name**: Bank Accounts Management Screen
- **Source Code Location**: `lib/presentation/screens/bank/bank_accounts_screen.dart`
- **Screen Purpose**: Register corporate bank accounts and manage liquidity.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Sidebar -> "Bank Accounts" (`AppRoutes.bankAccounts`).

### 2. Add / Edit Bank Modal Fields (`_showAddAccountDialog`)
| Property | Description |
|---|---|
| Field Name | `_bankNameCtrl` |
| Label | Bank Name |
| Input Type | Text (e.g. `Meezan Bank`, `HBL`, `UBL`) |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input |
| Database Mapping | `bank_accounts.bank_name` |
| Dependencies | Primary bank label |
| Behavior | Displayed across payment dropdowns |

| Property | Description |
|---|---|
| Field Name | `_accountTitleCtrl` |
| Label | Account Title |
| Input Type | Text (e.g. `Ibrahim Traders`) |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input |
| Database Mapping | `bank_accounts.account_title` |
| Dependencies | Legal account designation |
| Behavior | Stored in `bank_accounts` |

| Property | Description |
|---|---|
| Field Name | `_accountNumberCtrl` |
| Label | Account Number / IBAN |
| Input Type | Text |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty; unique per business |
| Data Source | User input |
| Database Mapping | `bank_accounts.account_number` |
| Dependencies | Account identification |
| Behavior | Stored in `bank_accounts` |

| Property | Description |
|---|---|
| Field Name | `_initialBalanceCtrl`|
| Label | Opening Balance |
| Input Type | Number (Decimal) |
| Required | Optional |
| Default Value | `0.00` |
| Validation | Valid decimal |
| Data Source | User input (Add mode only) |
| Database Mapping | `bank_accounts.balance` |
| Dependencies | Starting liquid bank balance |
| Behavior | Initializes bank balance |

---

## Screen SCR-22: Investors Management Screen (Modals)

### 1. Metadata
- **Screen ID**: `SCR-22`
- **Screen Name**: Investors Management Screen
- **Source Code Location**: `lib/presentation/screens/investors/investors_screen.dart`
- **Screen Purpose**: Manage external equity financiers, capital contributions, and profit distributions.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Condition: `InvoiceTemplateConfig.showInvestors = true`).
- **Navigation Path**: Sidebar -> "Investors" (`AppRoutes.investors`).

### 2. Modals & Fields
1. **Add Investor Dialog (`_showAddInvestorDialog`)**:
   - `Name`: Investor legal name (Required).
   - `Phone`: Contact phone (Optional).
   - `Initial Capital`: Starting investment balance (Mapped to `investors.balance`).
2. **Add Transaction Dialog (`_showAddTransactionDialog`)**:
   - `Transaction Type`: Dropdown (`INVESTMENT`, `WITHDRAWAL`, `PROFIT`, `LOSS`).
   - `Amount`: Numeric amount ($> 0$).
   - `Note`: Description / Batch reference.
   - Updates `investors.balance` and logs entry in `investor_transactions`.

---

## Screen SCR-24 & SCR-25: Qarza (Loan Management) Screens (Modals)

### 1. Metadata
- **Screen IDs**: `SCR-24` (Dashboard) & `SCR-25` (Detail Screen)
- **Screen Name**: Qarza Management Screens
- **Source Code Location**: `lib/presentation/screens/qarza/qarza_dashboard_screen.dart` & `qarza_detail_screen.dart`
- **Screen Purpose**: Track personal/business loans given to or received from third parties.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Condition: `InvoiceTemplateConfig.showQarza = true`).
- **Navigation Path**: Sidebar -> "Qarza" (`AppRoutes.qarzaHome`).

### 2. Modals & Fields
1. **Add Person Dialog (`_showAddPersonDialog`)**:
   - `Name`: Person name (Required).
   - `Phone`: Contact number (Optional).
   - `CNIC`: National ID card number (Optional).
   - `Person Type`: Radio (`You will get / Receivable`, `You will give / Payable`).
   - `Initial Balance`: Starting loan balance.
   - Saved to `qarza_persons`.
2. **Quick Entry Dialog (`_showQuickEntryDialog`)**:
   - `Loan Action`: Give Loan (`GIVE`), Return Loan (`RETURN`), Borrow Loan (`TAKE`), Repay Loan (`REPAY`).
   - `Amount`: Numeric decimal.
   - `Payment Method`: Cash or Bank.
   - `Notes`: Reason for loan.
   - Inserts row in `qarza_transactions`, updates `qarza_persons.balance`, and syncs with `cash_entries` or `bank_transactions`.

---

## Screen SCR-37: Application Settings Screen

### 1. Metadata
- **Screen ID**: `SCR-37`
- **Screen Name**: Application Settings Screen
- **Source Code Location**: `lib/presentation/screens/settings/settings_screen.dart`
- **Screen Purpose**: Configure language, trigger cloud sync, customize invoice templates, manage security PINs, and toggle business feature flags.
- **Access Roles**: All Roles (Salesmen have restricted visibility).
- **Navigation Path**: Sidebar -> "Settings" (`AppRoutes.settings`).

### 2. Configuration Options & Controls
1. **Language Preference**: Dropdown (`English` vs `Urdu`). Calls `LocaleProvider.setLocale()`.
2. **Cloud Synchronization**:
   - "Sync Now" button: Triggers `CloudSyncService.sync()`.
   - "Force Push All": Overrides cloud state.
   - "Restore from Cloud": Completely downloads cloud data into local database.
3. **Security Management**:
   - "Change Login PIN": Prompts old PIN, validates new 4-6 digit PIN.
   - "Change Secret Admin Password": Sets secret code used for transaction edits/deletions and profit reveal.
   - "Biometric Unlock Toggle": Enables hardware biometric prompt on launch.
4. **Invoice Template Selection**: Dropdown selecting template layout (`Standard`, `Modern`, `Minimal`, `Thermal ESC/POS`, `Najid Showroom`, `Khanbaz Traders`, `Hassan Enterprises`, `Master Auto`, `Sufyan and Brothers`).
5. **System Feature Switches** (Stored in `business_features` via `BusinessSettingsDao`):
   - `show_product_unit` (Show PCS, KG unit conversion)
   - `show_product_discount` (Enable per-line item discount % / Rs)
   - `show_previous_balance_in_invoice` (Display customer opening/previous balance on bill)
   - `show_salesman_in_invoice` (Show booking salesman name)
   - `require_password_for_profit` (Mask profit on dashboard until secret PIN is entered)
   - `show_investors` (Toggle investors module)
   - `show_qarza` (Toggle loans module)
   - `show_direct_sales` (Toggle brokerage module)
   - `enable_role_based_access` (Toggle staff access controls)
   - `enable_stock_adjustment` (Enable manual warehouse audit adjustments)

---

## Screen SCR-38: Business Profile & Multi-Branch Settings Screen

### 1. Metadata
- **Screen ID**: `SCR-38`
- **Screen Name**: Business Profile & Multi-Branch Settings Screen
- **Source Code Location**: `lib/presentation/screens/settings/business_settings_screen.dart`
- **Screen Purpose**: Configure enterprise letterhead, corporate tax ID, thermal printer widths, create new branches, or switch active branch.
- **Access Roles**: `SUPER_ADMIN` only.
- **Navigation Path**: Settings Screen (`SCR-37`) -> "Business Settings" (`AppRoutes.businessSettings`).

### 2. Input Fields Specification
- `Business Name`: Displayed on all printed invoices and reports (Required).
- `Primary Phone` & `Secondary Phone`: Contact numbers for bill footer.
- `Business Address`: Physical warehouse or showroom location.
- `NTN / Tax Number`: Government tax registration code.
- `Currency Symbol`: Default currency (e.g. `Rs.`, `$`, `AED`).
- `Thermal Printer Width`: Dropdown (`58mm` vs `80mm`).
- `Switch Active Business`: Dropdown selecting active branch row from `businesses`.
- `Reset Database`: Danger zone button; requires entering `"RESET"` and secret password to truncate local database.

---

## Screen SCR-39: Staff & Employee Management Screen

### 1. Metadata
- **Screen ID**: `SCR-39`
- **Screen Name**: Staff & Employee Management Screen
- **Source Code Location**: `lib/presentation/screens/settings/staff_screen.dart`
- **Screen Purpose**: Create employee accounts, assign roles, reassign branch associations, and remotely block compromised staff.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Settings Screen (`SCR-37`) -> "Staff Management" (`AppRoutes.staff`).

### 2. Input Fields Specification (`AddStaffDialog`)
| Property | Description |
|---|---|
| Field Name | `emailCtrl` |
| Label | Staff Email Address |
| Input Type | Text (Email) |
| Required | Yes |
| Default Value | Empty |
| Validation | Must match email regex |
| Data Source | User input |
| Database Mapping | `users.email` (and creates Supabase Auth user) |
| Dependencies | Cloud login identity |
| Behavior | Provisioned staff account |

| Property | Description |
|---|---|
| Field Name | `nameCtrl` |
| Label | Full Name |
| Input Type | Text |
| Required | Yes |
| Default Value | Empty |
| Validation | Must not be empty |
| Data Source | User input |
| Database Mapping | `users.name` |
| Dependencies | Displayed on invoices and audit logs |
| Behavior | Stored in `users` |

| Property | Description |
|---|---|
| Field Name | `roleDropdown` |
| Label | Access Role |
| Input Type | Dropdown (`BRANCH_ADMIN`, `SALESMAN`) |
| Required | Yes |
| Default Value | `SALESMAN` |
| Validation | Mandatory selection |
| Data Source | Enum options |
| Database Mapping | `users.role` |
| Dependencies | Governs sidebar visibility and screen permissions |
| Behavior | Restricts staff access immediately |

| Property | Description |
|---|---|
| Field Name | `businessDropdown` |
| Label | Assigned Business Branch |
| Input Type | Dropdown |
| Required | Yes |
| Default Value | Active business ID |
| Validation | Must reference valid row in `businesses` |
| Data Source | `businesses` table |
| Database Mapping | `users.assigned_business_id` & `assigned_business_uuid` |
| Dependencies | Scopes staff data to assigned branch |
| Behavior | Partitions sales and stock by branch |

| Property | Description |
|---|---|
| Field Name | `isBlockedSwitch` |
| Label | Account Status (Active / Blocked) |
| Input Type | Toggle Switch |
| Required | Yes |
| Default Value | `Active` (`is_blocked = 0`) |
| Validation | None |
| Data Source | State toggle |
| Database Mapping | `users.is_blocked` |
| Dependencies | Triggers real-time security watcher in `UserDao` |
| Behavior | Setting to Blocked instantly evicts the user to login screen within 10 seconds |

