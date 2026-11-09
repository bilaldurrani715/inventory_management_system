# 07. Complete User Workflows

This document outlines the major end-to-end operational workflows discovered in the application. Each workflow is documented step-by-step, explaining the screens traversed, buttons pressed, data entered, business calculations executed, and database tables updated.

---

## Workflow WF-01: First-Run Setup & Super Admin Provisioning

- **Starting Screen**: `SCR-01` Authentication & Login Screen
- **User Role Required**: First device installer / System Owner
- **Screens Involved**: `SCR-01` (Auth), `SCR-38` (Business Settings), `SCR-02` (Dashboard)
- **Step-by-Step Instructions**:
  1. Launch the application on a fresh device.
  2. The system checks cloud status via RPC `check_has_super_admin`.
  3. Because no super admin exists yet, the screen presents **Cloud Registration** mode.
  4. Enter the primary administrator email address and a secure cloud password ($\ge 6$ characters).
  5. Click **Sign Up / Register**.
  6. The system provisions the cloud account in Supabase Auth, assigns the `SUPER_ADMIN` role in `users`, and initializes local SQLite database schema version 34.
  7. The screen prompts the administrator to set a **4 to 6 digit local security PIN**.
  8. Enter the PIN, re-enter to confirm, and click **Set PIN**. The PIN is saved to hardware-backed secure storage.
  9. The application prompts for the initial Business Name (e.g. "Ibrahim Traders").
  10. Enter the business profile details and click **Save**.
  11. The application seeds default chart of accounts (`Cash`, `Sales`, `Purchases`, `Equity`) via `AccountService`.
  12. The system navigates to `SCR-02` Analytics Dashboard.
- **Database Tables Mutated**: `users`, `businesses`, `business_settings`, `accounts`, `app_settings`.
- **Final Result**: The business instance is initialized, cloud-linked, and secured with PIN and cloud credentials.

---

## Workflow WF-02: Daily Terminal Login & Biometric Unlock

- **Starting Screen**: `SCR-01` Login Screen
- **User Role Required**: Any registered user (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`)
- **Screens Involved**: `SCR-01` (Login), `SCR-02` (Dashboard)
- **Step-by-Step Instructions**:
  1. Open the application.
  2. The system detects an existing local database and active cloud session.
  3. If biometric authentication is enabled in Settings, the native biometric prompt (Fingerprint / Face ID) automatically appears.
  4. User places finger on scanner. Upon verification via `local_auth`, the database unlocks instantly.
  5. If biometrics fails or is disabled, the user enters their 4-6 digit security PIN on the numeric keypad.
  6. User clicks **Unlock** (or auto-submits upon entering the final digit).
  7. The system queries `users` and hardware keystore, validates the PIN hash, and starts `UserDao.startSecurityWatcher()`.
  8. The system checks `is_blocked`. If active, access is granted and `SCR-02` Dashboard renders.
- **Database Tables Read**: `users`, `app_settings`.
- **Final Result**: The user terminal is unlocked and synced with the active branch profile.

---

## Workflow WF-03: Adding a New Product & Initial Inventory

- **Starting Screen**: `SCR-02` Dashboard
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-02` (Dashboard), `SCR-07` (Products Management)
- **Step-by-Step Instructions**:
  1. On the Dashboard or Sidebar, click **Products** (`SCR-07`).
  2. Click the floating action button **+ Add Product**.
  3. The `_showAddProductDialog` modal opens.
  4. Enter the **Product Name** (e.g. "Basmati Rice 25kg").
  5. Select or type the **Base Unit** (e.g. `BAG` or `PCS`).
  6. Enter the **Default Sale Price** (e.g. `Rs. 5,500`).
  7. Enter the **Default Cost Price** (e.g. `Rs. 4,800`).
  8. Enter the **Initial Opening Stock** (e.g. `50`).
  9. (Optional) Scan or enter the **Barcode / SKU**.
  10. (Optional) If unit conversion is needed, specify sub-unit (e.g. 1 Bag = 25 KG).
  11. Click **Save Product**.
  12. The system validates that the product name is unique and not empty.
  13. The application inserts the product row into `products` and creates an opening stock batch in `stock_batches` with code `BATCH-INIT`.
  14. A success SnackBar confirms: "Product created successfully".
  15. The new product appears immediately in the products list with stock count 50.
- **Database Tables Mutated**: `products`, `stock_batches`.
- **Final Result**: The catalog item is ready for retail POS or wholesale invoicing.

---

## Workflow WF-04: Procuring Stock from Supplier (Purchase Transaction)

- **Starting Screen**: `SCR-02` Dashboard
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-04` Wholesale Invoicing (`transaction_screen.dart`)
- **Step-by-Step Instructions**:
  1. Click **New Transaction** (`SCR-04`) from the sidebar.
  2. On the top segmented toggle, click **Purchase** (CashFlow.cashOut).
  3. The form switches to Purchase mode; party selector filters to **Suppliers**.
  4. Select the sourcing **Supplier** from the dropdown (or click `+` to add a new supplier).
  5. Enter the supplier's external bill number in **Bill No** (e.g. `SUPP-8821`).
  6. Under Items, click **Select Product** and pick the product to replenish.
  7. Enter the **Quantity** purchased (e.g. `100`).
  8. Enter the negotiated **Purchase Rate / Unit Price** (e.g. `Rs. 4,750`).
  9. The line total automatically calculates: $100 \times 4,750 = \text{Rs. } 475,000$.
  10. Under Additional Charges, enter any inbound freight in **Transport** (e.g. `Rs. 3,000`) and toggle whether borne by supplier or company.
  11. The Grand Total updates: $\text{Rs. } 478,000$.
  12. Under Payment Details, enter the initial advance paid in **Paid Amount** (e.g. `Rs. 200,000` paid via Bank; `Rs. 278,000` remaining on credit).
  13. Select Payment Method **Bank** and choose the corporate bank account.
  14. Click **Save & Print**.
  15. `TransactionService.createTransaction` executes:
      - Inserts purchase header into `transactions`.
      - Inserts item into `transaction_items`.
      - Creates a new stock batch in `stock_batches` with code `BATCH-<ID>`, purchase rate `4,750`, and initial/remaining quantity `100`.
      - Increments `products.stock` by 100.
      - Deducts `Rs. 200,000` from selected `bank_accounts.balance`.
      - Adds `Rs. 278,000` to the supplier's credit balance in `parties.balance`.
      - Posts balanced double-entry lines (DR Inventory/Purchases, CR Bank, CR Accounts Payable).
  16. Purchase bill preview renders and form resets for the next entry.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`, `parties`, `bank_accounts`, `bank_transactions`, `payment_details`, `journal_entries`, `journal_lines`.
- **Final Result**: Physical stock is replenished in a traceable batch and supplier credit balance is updated.

---

## Workflow WF-05: Wholesale Sale Invoicing & Khata Billing

- **Starting Screen**: `SCR-02` Dashboard
- **User Role Required**: `SUPER_ADMIN`, `BRANCH_ADMIN`, or `SALESMAN`
- **Screens Involved**: `SCR-04` Wholesale Invoicing (`transaction_screen.dart`)
- **Step-by-Step Instructions**:
  1. Navigate to **New Transaction** (`SCR-04`).
  2. Mode defaults to **Sale**; Bill No auto-generates (e.g. `INV-1045`).
  3. Select the **Customer** from the dropdown. The customer's **Previous Balance** displays immediately (e.g. `Rs. 15,000`).
  4. (Optional) Select the booking **Salesman**.
  5. Select the **Product** to sell.
  6. The **Stock Batch** dropdown shows available batches with remaining units and cost rates. Select the batch (or accept default).
  7. Enter the **Quantity** to sell (e.g. `20`).
  8. Enter or verify the **Selling Rate** (e.g. `Rs. 5,500`).
  9. (Optional) Enter line discount % (e.g. `2%`).
  10. Click **+ Add Item** to add additional products as needed.
  11. (Optional) Enter labour or delivery charges.
  12. System computes:
      - $\text{Items Subtotal} = \text{Rs. } 107,800$
      - $\text{Grand Total} = \text{Rs. } 107,800$
      - $\text{Previous Balance} = \text{Rs. } 15,000$
      - $\text{Net Payable} = \text{Rs. } 122,800$
  13. Under Payment, enter the amount received upfront in **Paid Amount** (e.g. `Rs. 50,000` in Cash).
  14. Click **Save & Print**.
  15. The system performs ACID transaction:
      - Verifies batch has $\ge 20$ units.
      - Deducts 20 units from `stock_batches` and updates `products.stock`.
      - Writes `transactions` and `transaction_items`.
      - Logs `Rs. 50,000` in `cash_entries` (increasing drawer cash).
      - Adds unpaid credit of $\text{Rs. } 57,800$ to customer's ledger in `parties.balance`.
      - Posts double-entry journal entries (DR Cash `50,000`, DR Party Receivable `57,800`, CR Sales `107,800`).
  16. Launches A4/Letter invoice PDF showing detailed item rows, previous balance, payment received, and closing net balance.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`, `parties`, `cash_entries`, `payment_details`, `journal_entries`, `journal_lines`.
- **Final Result**: Goods are dispatched, physical stock is decremented, cash is received, and customer credit ledger is updated.

---

## Workflow WF-06: Retail Counter POS Checkout & Thermal Printing

- **Starting Screen**: `SCR-02` Dashboard
- **User Role Required**: Any Role
- **Screens Involved**: `SCR-03` Retail POS (`retail_pos_screen.dart`)
- **Step-by-Step Instructions**:
  1. Open **Retail POS** (`SCR-03`). The barcode input field is focused automatically.
  2. Scan a product barcode using a handheld barcode scanner (or tap an item on the quick product grid).
  3. The product is added to the cart table with quantity 1.
  4. If multiple units are purchased, scan again or tap `+` on the cart row.
  5. Repeat for all items presented by the customer.
  6. (Optional) If selling in sub-units (e.g. loose pieces from a box), toggle the sub-unit button on the cart row.
  7. Review Cart Grand Total (e.g. `Rs. 1,450`).
  8. Customer tenders cash. Type the received amount into **Amount Tendered** (e.g. `Rs. 2,000`).
  9. The POS display instantly highlights the change to return: **Change: Rs. 550**.
  10. Hand the change of Rs. 550 to the customer.
  11. Tap the large green **Charge / Print Slip** button.
  12. `TransactionService.createTransaction` executes in $< 100\text{ms}$:
      - Deducts inventory units from active batches.
      - Records cash sale under "Walk-in Customer".
      - Inserts cash drawer receipt into `cash_entries`.
  13. `PdfService.generateThermalReceipt` immediately sends the formatted 58mm/80mm receipt to the connected thermal receipt printer.
  14. Cart clears, counters update, and barcode input refocuses for the next customer in line.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`, `cash_entries`, `payment_details`, `journal_entries`, `journal_lines`.
- **Final Result**: High-speed counter sale executed, receipt printed, and stock depleted.

---

## Workflow WF-07: Customer Debt Settlement & WhatsApp Statement Dispatch

- **Starting Screen**: `SCR-08` Party Management
- **User Role Required**: Any Role
- **Screens Involved**: `SCR-08` (Party List), `SCR-09` (Party Ledger)
- **Step-by-Step Instructions**:
  1. Navigate to **Parties** (`SCR-08`) and tap the **Customers** tab.
  2. Search for the debtor customer (e.g. "Haji Kareem").
  3. The card displays current overdue balance: `Rs. 45,000`.
  4. Click the green **Receive** button on the card.
  5. The Payment Settlement modal (`_openSettlement`) opens.
  6. Choose **Payment Allocation**: select **All Bills (Account Payment)** for lump-sum or pick a specific invoice number.
  7. Enter the payment amount in **Amount** (e.g. `Rs. 30,000`).
  8. Choose Payment Mode: **Cash** or **Bank**.
  9. Select Payment Date and enter optional receipt reference.
  10. Click **Save Payment**.
  11. `PartyDao.settleAmount` executes:
      - Deducts `Rs. 30,000` from `parties.balance` (reducing debt to `Rs. 15,000`).
      - Records cash inflow in `cash_entries`.
      - Posts DR Cash, CR Party Receivable in double-entry journal.
  12. To send an updated Khata receipt to the customer, tap the customer card to open `SCR-09` Party Ledger.
  13. Click the **WhatsApp** icon on the top action bar.
  14. The system formats a localized Urdu/English debt statement message:
      ```
      Dear Haji Kareem,
      We have received your payment of Rs. 30,000.
      Your remaining outstanding balance is Rs. 15,000.
      Thank you for your business! - Ibrahim Traders
      ```
  15. The device launches WhatsApp with the pre-filled message ready to send.
- **Database Tables Mutated**: `parties`, `cash_entries` (or `bank_transactions`), `payment_details`, `journal_entries`, `journal_lines`.
- **Final Result**: Customer debt is reduced and official statement shared via WhatsApp.

---

## Workflow WF-08: Processing a Product Return

- **Starting Screen**: `SCR-04` Invoicing
- **User Role Required**: Any Role
- **Screens Involved**: `SCR-04` (Invoicing), `SCR-05` (Returns Tab)
- **Step-by-Step Instructions**:
  1. Navigate to **New Transaction** (`SCR-04`).
  2. Click the **Returns** segment on the top toggle (`SCR-05`).
  3. Select return type: **Sale Return** (customer returning goods) or **Purchase Return** (returning goods to supplier).
  4. In the **Original Bill No** field, type the invoice number (e.g. `INV-1045`) and click Search.
  5. The system fetches the original bill items, original sale prices, and previous return history.
  6. The return table populates with the items from that bill.
  7. In the **Return Qty** column, enter the quantity being returned (e.g. `2`). The system validates that return quantity $\le \text{original quantity} - \text{previously returned}$.
  8. The return credit amount calculates: $2 \times 5,500 = \text{Rs. } 11,000$.
  9. Choose refund method: **Refund Cash** (deducts from drawer) or **Adjust Account Balance** (credits customer khata).
  10. Click **Submit Return**.
  11. `TransactionService` executes:
      - Inserts return transaction header and items.
      - Restores 2 units back into the product's active batch in `stock_batches`.
      - Increments `products.stock` by 2.
      - Debits/credits customer ledger or records cash payout in `cash_entries`.
      - Posts reversing journal entries.
  12. A confirmation SnackBar confirms return completion.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`, `parties`, `cash_entries`, `journal_entries`, `journal_lines`.
- **Final Result**: Physical inventory is safely restored to batches and financial balance adjusted.

---

## Workflow WF-09: Correcting a Historic Invoice with Admin Secret Code

- **Starting Screen**: `SCR-02` Dashboard or `SCR-09` Party Ledger
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-06` Transaction Edit Screen, `AppSecretPasswordDialog`
- **Step-by-Step Instructions**:
  1. Locate the erroneous historic invoice on the Dashboard recent feed or Party Ledger.
  2. Click the **Edit** icon button.
  3. The application opens `SCR-06` Transaction Edit Screen, loading all original item rows, quantities, prices, charges, and payment details.
  4. Modify the incorrect fields (e.g. change item price from `Rs. 5,000` to `Rs. 4,500`, or adjust quantity from `10` to `8`).
  5. Add or remove items as needed.
  6. Click **Save Changes**.
  7. The system pops the **Administrative Secret Code Dialog** (`AppSecretPasswordDialog`).
  8. Enter the confidential admin password.
  9. If invalid, the dialog shakes and aborts.
  10. If valid, the system executes atomic rollback and reapplication:
      - Calculates quantity differential ($\Delta \text{Qty}$) and adjusts `stock_batches`.
      - Calculates price differential ($\Delta \text{Price}$) and adjusts customer `parties.balance`.
      - Re-posts balanced journal lines.
      - Updates `transactions.updated_at` and flags `is_synced = 0`.
  11. Screen pops back to ledger showing the corrected invoice totals.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`, `parties`, `payment_details`, `journal_entries`, `journal_lines`.
- **Final Result**: Historic invoice is audited and corrected with full ledger/stock consistency.

---

## Workflow WF-10: Recording Daily Expenses & Cash Drawer Deductions

- **Starting Screen**: `SCR-02` Dashboard
- **User Role Required**: Any Role
- **Screens Involved**: `SCR-10` Expense Ledger (`expense_screen.dart`), `AddExpenseDialog`
- **Step-by-Step Instructions**:
  1. Click **Expenses** (`SCR-10`) on the sidebar or bottom bar.
  2. Click the floating action button **+ Add Expense**.
  3. The `AddExpenseDialog` appears.
  4. Select or type the **Expense Category / Title** (e.g. `Electricity Bill`, `Shop Rent`, `Tea / Refreshments`, `Packaging`).
  5. Enter the **Amount** spent (e.g. `Rs. 1,200`).
  6. Select the **Expense Date** (defaults to today).
  7. (Optional) Enter remarks in **Notes** (e.g. "Monthly snacks for staff").
  8. Click **Save Expense**.
  9. `ExpenseDao.addExpenseWithCashCut` executes:
      - Inserts record into `expenses`.
      - Automatically inserts a corresponding Cash Out entry into `cash_entries` (`type = 'out'`, `source = 'expense'`).
      - Reduces net cash drawer balance in `CashBookDao`.
      - Posts DR Operating Expense, CR Cash in double-entry bookkeeping.
  10. Expense list and period totals update immediately via `ExpenseProvider`.
- **Database Tables Mutated**: `expenses`, `cash_entries`, `journal_entries`, `journal_lines`.
- **Final Result**: Operating expense logged and cash in hand decreased accurately.

---

## Workflow WF-11: Moving Funds between Cash Drawer and Bank

- **Starting Screen**: `SCR-11` Cash Book Register
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-11` (Cash Book), `SCR-13` (Account Transfer Dialog)
- **Step-by-Step Instructions**:
  1. Navigate to **Cash Book** (`SCR-11`).
  2. Click the **Transfer Funds** button on the top action bar.
  3. The `AccountTransferDialog` (`SCR-13`) opens.
  4. Select the **Transfer Type**:
     - `Cash to Bank` (Depositing daily cash sales into bank).
     - `Bank to Cash` (Withdrawing cash from ATM for office use).
     - `Bank to Bank` (Transferring between corporate accounts).
  5. Select the **Source** account and **Destination** bank account.
  6. Enter the **Transfer Amount** (e.g. `Rs. 150,000`).
  7. (Optional) Enter transaction note or bank slip reference.
  8. Click **Submit Transfer**.
  9. `CashBookDao.recordTransfer` executes inside SQLite transaction:
      - Deducts funds from source (reduces cash drawer or debits source bank).
      - Credits destination bank account (`bank_accounts.balance = balance + amount`).
      - Records audit rows in `bank_transactions` and `cash_entries`.
      - Posts balancing double-entry transfer entries.
  10. Dialog closes; Cash Book summary cards refresh to show new cash-in-hand and bank balances.
- **Database Tables Mutated**: `bank_accounts`, `bank_transactions`, `cash_entries`, `journal_entries`, `journal_lines`.
- **Final Result**: Inter-account liquidity transfer recorded with complete audit trail.

---

## Workflow WF-12: Direct Pass-Through Sales (Brokerage / Drop-Shipping)

- **Starting Screen**: `SCR-14` Direct Sales Dashboard
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-14` (Direct Sales), `SCR-15` (Direct Sales Form)
- **Step-by-Step Instructions**:
  1. Click **Direct Sales** (`SCR-14`) on the sidebar.
  2. Click **+ New Direct Sale**.
  3. The `DirectSalesForm` (`SCR-15`) modal appears.
  4. Select the sourcing **Supplier** (the party delivering the goods).
  5. Select the target **Customer** (the buyer receiving the goods).
  6. Under Items, select the **Product**, enter **Quantity** (e.g. `500`), enter **Supplier Buying Rate** (e.g. `Rs. 100`), and enter **Customer Selling Rate** (e.g. `Rs. 125`).
  7. The form calculates:
     - $\text{Total Supplier Cost} = 500 \times 100 = \text{Rs. } 50,000$
     - $\text{Total Customer Sale} = 500 \times 125 = \text{Rs. } 62,500$
     - $\text{Net Brokerage Margin / Profit} = \text{Rs. } 12,500$
  8. Click **Save Deal**.
  9. `DirectSalesDao.insert` executes:
      - Inserts record into `direct_sales`.
      - Adds `Rs. 50,000` to supplier's credit balance in `parties.balance`.
      - Adds `Rs. 62,500` to customer's debit balance in `parties.balance`.
      - Physical warehouse stock is NOT touched (zero warehouse inventory impact).
  10. Deal appears on the Direct Sales Dashboard with margin analytics.
- **Database Tables Mutated**: `direct_sales`, `parties`.
- **Final Result**: Pass-through brokerage sale recorded without tying up warehouse inventory.

---

## Workflow WF-13: Advance Stock Reservation & Fulfill Delivery

- **Starting Screen**: `SCR-04` Invoicing
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-04` (Invoicing), `SCR-16` (Reserved Sales), `SCR-17` (Completed Reserved)
- **Step-by-Step Instructions**:
  1. On Wholesale Invoicing (`SCR-04`), create a sale bill for a customer.
  2. Toggle sale mode to **Reserved Sale** (`sale_mode = 'RESERVED'`).
  3. The system locks the products in `products.reserved_qty` without allocating physical batch IDs yet (`batch_id = NULL`).
  4. Save the transaction. It is flagged as `sale_status = 'RESERVED'`.
  5. When the customer requests delivery of the locked goods, navigate to **Reserved Sales** (`SCR-16`).
  6. Locate the pending order in the reserved list.
  7. Click the **Release / Deliver** button.
  8. In the modal, select which physical **Stock Batch** to fulfill the delivery from.
  9. Confirm delivery date and click **Confirm Release**.
  10. `TransactionDao.releaseReservedItem` executes:
      - Links the selected batch ID to `transaction_items.batch_id`.
      - Deducts physical inventory from `stock_batches.remaining_qty`.
      - Decrements `products.reserved_qty` and reconciles `products.stock`.
      - If all items in the invoice are fulfilled, marks `sale_status = 'COMPLETED'`.
  11. The fulfilled order automatically moves from `SCR-16` to `SCR-17` Completed Reserved archive.
- **Database Tables Mutated**: `transactions`, `transaction_items`, `stock_batches`, `products`.
- **Final Result**: Order reserved in advance, stock held, and inventory depleted upon delivery.

---

## Workflow WF-14: Managing Personal Loans (Qarza)

- **Starting Screen**: `SCR-24` Qarza Dashboard
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-24` (Qarza Dashboard), `SCR-25` (Qarza Detail Screen)
- **Step-by-Step Instructions**:
  1. Click **Qarza** (`SCR-24`) on the sidebar.
  2. To register a borrower/lender, click **+ Add Person**.
  3. Enter Name, Phone, and choose Type (**You will get / Receivable** or **You will give / Payable**).
  4. Click Save.
  5. Click on the person's card to open `SCR-25` Qarza Detail Screen.
  6. Click **Quick Entry** to record a loan movement.
  7. Choose Action:
     - `GIVE`: Lending money (reduces cash drawer, increases loan receivable).
     - `RETURN`: Receiving repayment of loan given (increases cash drawer, decreases loan receivable).
     - `TAKE`: Borrowing money (increases cash drawer, increases loan liability).
     - `REPAY`: Repaying borrowed money (reduces cash drawer, decreases loan liability).
  8. Enter Amount (e.g. `Rs. 50,000`), Date, Payment Method (Cash/Bank), and Notes.
  9. Click **Submit**.
  10. `QarzaDao.insertTransaction` executes:
      - Inserts record into `qarza_transactions`.
      - Updates `qarza_persons.balance`.
      - Syncs with `cash_entries` or `bank_transactions` to maintain exact cash-in-hand accounting.
  11. Click **Print Statement** to generate a formal loan audit slip via `QarzaPdfService`.
- **Database Tables Mutated**: `qarza_persons`, `qarza_transactions`, `cash_entries`, `bank_transactions`.
- **Final Result**: Personal/business loans tracked separately from commercial customer/supplier trade.

---

## Workflow WF-15: Warehouse Stock Audit & Zero-Out Adjustment

- **Starting Screen**: `SCR-07` Products Management
- **User Role Required**: `SUPER_ADMIN` or `BRANCH_ADMIN`
- **Screens Involved**: `SCR-07` (Products), `SCR-36` (Batch Inventory Audit)
- **Step-by-Step Instructions**:
  1. On the Products screen (`SCR-07`), locate a product where physical inventory count differs from database stock (e.g. physical count shows 42 units, database shows 50 units).
  2. Click the **Adjust Stock** icon on the product card.
  3. The Stock Adjustment modal opens.
  4. Choose adjustment type:
     - `Reduce Stock`: To subtract missing/damaged units (enter `8`).
     - `Add Stock`: To add found/unrecorded stock.
     - `Zero-Out Inventory`: To immediately flush remaining stock to zero across all active batches.
  5. Enter mandatory **Reason / Note** (e.g. "Physical stock discrepancy found during monthly warehouse audit").
  6. Click **Confirm Adjustment**.
  7. `StockAdjustmentDao.adjustStockCustom` executes:
      - Adjusts `stock_batches.remaining_qty` in LIFO/FIFO order.
      - Updates `products.stock`.
      - Inserts permanent audit row into `stock_adjustments` recording product ID, quantity changed, previous stock, new stock, reason, timestamp, and user.
  8. Product badge refreshes to display updated stock level 42.
  9. Historical discrepancy log can be audited anytime on `SCR-36` Batch Audit Screen.
- **Database Tables Mutated**: `stock_adjustments`, `stock_batches`, `products`.
- **Final Result**: Inventory reconciled to physical reality with compliant audit history.

---

## Workflow WF-16: Staff Onboarding & Remote Security Lockout

- **Starting Screen**: `SCR-37` Settings
- **User Role Required**: `SUPER_ADMIN`
- **Screens Involved**: `SCR-37` (Settings), `SCR-39` (Staff Management), `SCR-01` (Staff Terminal)
- **Step-by-Step Instructions**:
  1. Navigate to **Settings** (`SCR-37`) -> **Staff Management** (`SCR-39`).
  2. Click **+ Add Staff**.
  3. Enter the employee's Email, Full Name, and select Role (`SALESMAN` or `BRANCH_ADMIN`).
  4. Select the assigned Business Branch.
  5. Set initial password and click **Create Staff Account**.
  6. System creates the Supabase Auth user and saves the profile in `users`.
  7. The salesman logs in on their mobile terminal using the credentials. Their sidebar automatically hides administrative modules (Products, Cash Book, Reports, Settings).
  8. **Remote Lockout Scenario**: If the employee is terminated or terminal is lost:
     - Administrator opens `SCR-39` Staff Management.
     - Toggles the employee's status switch from Active to **Blocked** (`is_blocked = 1`).
     - Supabase updates `users.is_blocked = 1` and broadcasts change via Postgres Realtime.
     - The staff member's device receives the event via `UserDao.startSecurityWatcher()` within seconds.
     - The staff application immediately locks down, clears session, and evicts the user to the Login screen with message: `"Account blocked by administrator"`.
- **Database Tables Mutated**: `users` (Local & Supabase Remote).
- **Final Result**: Immediate staff provisioning and zero-latency remote termination.

---

## Workflow WF-17: Cloud Backup, Multi-Device Sync & Disaster Recovery

- **Starting Screen**: `SCR-37` Settings
- **User Role Required**: `SUPER_ADMIN`
- **Screens Involved**: `SCR-37` (Settings), `SCR-01` (New Device Login)
- **Step-by-Step Instructions**:
  1. **Daily Auto-Sync**: The application automatically syncs modified rows whenever internet connectivity is detected or every 1 hour via background `Workmanager`.
  2. **Manual Force Sync**: To ensure all recent bills are uploaded before switching terminals, go to **Settings** (`SCR-37`) and click **Sync Now**.
  3. The sidebar cloud icon spins and displays real-time percentage progress. All local rows with `is_synced = 0` are pushed to Supabase PostgreSQL.
  4. **Disaster Recovery / New Device Setup**:
     - Take a new computer or replacement phone.
     - Install application and open `SCR-01` Login Screen.
     - Enter existing cloud administrator email and password.
     - The app detects that the cloud contains an active business database and sets mode to `AuthMode.restore`.
     - Click **Restore from Cloud**.
     - `CloudSyncService.restoreAllFromCloud()` wipes the blank local SQLite database, downloads all 31 tables in foreign key order, resolves UUIDs to local IDs, and rebuilds indices.
     - Terminal redirects to Dashboard with 100% of products, transactions, ledgers, and balances restored.
- **Database Tables Synchronized**: 31 relational tables.
- **Final Result**: Complete data resilience, multi-terminal parity, and instant disaster recovery.

