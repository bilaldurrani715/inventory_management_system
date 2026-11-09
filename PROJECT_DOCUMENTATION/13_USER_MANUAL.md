# 13. End-User Operation Manual

Welcome to the comprehensive operational user guide for the **Inventory Management System (IMS)**. This guide is written in clear, non-technical language to train store managers, billing cashiers, warehouse supervisors, and accountants on how to operate every screen and feature in the software.

---

## Table of Contents
1. [Initial Setup & Signing In](#1-initial-setup--signing-in)
2. [Navigating the Dashboard](#2-navigating-the-dashboard)
3. [Managing Products & Warehouse Inventory](#3-managing-products--warehouse-inventory)
4. [Managing Customers, Suppliers & Khata Debts](#4-managing-customers-suppliers--khata-debts)
5. [Retail Counter Point of Sale (POS)](#5-retail-counter-point-of-sale-pos)
6. [Wholesale Billing & Invoicing](#6-wholesale-billing--invoicing)
7. [Processing Product Returns](#7-processing-product-returns)
8. [Daily Expenses & Cash Drawer (Cash Book)](#8-daily-expenses--cash-drawer-cash-book)
9. [Managing Bank Accounts & Transfers](#9-managing-bank-accounts--transfers)
10. [Direct Pass-Through Sales (Brokerage)](#10-direct-pass-through-sales-brokerage)
11. [Personal Loans (Qarza) Management](#11-personal-loans-qarza-management)
12. [Financial Reports & Statements](#12-financial-reports--statements)
13. [Staff & Security Settings](#13-staff--security-settings)

---

## 1. Initial Setup & Signing In

### Screen: Authentication & Login (`SCR-01`)
- **Purpose**: Secures your business data with cloud email authentication, a local numeric PIN, and biometric fingerprint unlock.
- **How to Access**: Opens automatically whenever you launch the app.
- **Screen Overview**: Shows input fields for Email/Password or a 4-6 digit Security PIN, along with a Biometric scanner button.
- **How to Use**:
  1. If opening for the first time: Type your administrator email and a secure password ($\ge 6$ characters). Click **Sign Up**.
  2. The app will ask you to create a **4 to 6 digit security PIN** (for quick everyday access without needing to type your email password). Enter your PIN, confirm it, and click **Set PIN**.
  3. Enter your business store name (e.g. "Ibrahim Traders") and click **Start**.
  4. On everyday opening: Simply enter your 4-6 digit PIN or place your thumb on your phone's fingerprint scanner to unlock.
- **Available Actions**:
  - `Sign In / Unlock`: Opens your business dashboard.
  - `Forgot Password`: Sends a password recovery link to your email.
  - `Restore from Cloud`: If using a new computer or replacement phone, enter your existing email and password and click this button to restore all your products, bills, and customers from the cloud.
- **Important Notes**: Never share your 4-6 digit PIN with unauthorized staff.

---

## 2. Navigating the Dashboard

### Screen: Analytics Dashboard (`SCR-02`)
- **Purpose**: Gives you an instant high-level overview of your business health, cash liquidity, customer debts, and sales trends.
- **How to Access**: Left sidebar or bottom navigation bar -> Tap **Dashboard**.
- **Screen Overview**:
  - **Top Key Metric Cards**: Total Stock Value, Cash in Hand, Total Receivable (Money customers owe you), and Total Payable (Money you owe suppliers).
  - **Period Summary Tabs**: Buttons for `Today`, `This Week`, `This Month`, and `All Time` showing Sales, Purchases, Expenses, and Net Profit.
  - **7-Day Sales Trend**: A visual chart showing how your sales are growing over the past week.
  - **Recent Transactions Feed**: Live lists of recent sale and purchase bills with quick print and edit buttons.
- **Available Actions**:
  - `Tap Stock Card`: Jumps directly to your inventory product list.
  - `Tap Receivable Card`: Jumps to your customer list to collect debts.
  - `Tap Payable Card`: Jumps to your supplier list to pay bills.
  - `Tap Profit Card`: If protected by password, prompts you for your secret PIN before revealing your net profit.
  - `Recent Bill Print`: Click the printer icon next to any recent sale to print a duplicate receipt.
- **Related Screens**: Products (`SCR-07`), Parties (`SCR-08`), Invoicing (`SCR-04`).

---

## 3. Managing Products & Warehouse Inventory

### Screen: Products Management (`SCR-07`)
- **Purpose**: Create items, monitor warehouse stock quantities, set selling prices, and perform inventory stock audits.
- **How to Access**: Left sidebar -> Tap **Products**.
- **How to Add a New Product**:
  1. Click the blue **+ Add Product** button.
  2. Enter the **Product Name** (e.g. "Super Basmati Rice 25kg").
  3. Select the **Unit** (e.g. `BAG`, `PCS`, `KG`, `BOX`).
  4. Enter your default **Sale Price** (e.g. `Rs. 5,500`) and your **Cost Price** (e.g. `Rs. 4,800`).
  5. Enter your starting **Initial Stock** if you already have stock on your warehouse shelf (e.g. `50`).
  6. (Optional) Scan the product's barcode with your scanner.
  7. Click **Save Product**.
- **Stock Color Warnings**:
  - 🟢 **Green (In Stock)**: Healthy inventory levels ($> 20$ units).
  - 🟡 **Yellow (Low Stock Alert)**: Stock is running low ($\le 20$ units). Time to order from supplier.
  - 🔴 **Red (Out of Stock)**: 0 units remaining. Cannot be sold until replenished.
- **How to Adjust Stock (Warehouse Audit)**:
  1. If physical count does not match the app (e.g. 2 bags were damaged or found missing), click the **Adjust Stock** icon on the product.
  2. Select **Reduce Stock** or **Add Stock**, enter the quantity (e.g. `2`), and type the reason (e.g. "Water damage in warehouse").
  3. Click **Confirm**. The app corrects the stock level and writes an entry into your permanent audit log.
- **Available Actions**:
  - `Search Bar`: Type any letters or scan a barcode to find items in milliseconds.
  - `Stock Filter`: Filter by All Items, Low Stock, or Out of Stock.
  - `Eye Icon (Secret Details)`: Prompts for secret password to view supplier purchase rates, batches, and profit margins.

---

## 4. Managing Customers, Suppliers & Khata Debts

### Screen: Party Management (`SCR-08`) & Party Ledger (`SCR-09`)
- **Purpose**: Keep an organized Khata of all people you do business with, track debts, record payments, and send statements via WhatsApp.
- **How to Access**: Left sidebar -> Tap **Parties**.
- **How to Add a Customer or Supplier**:
  1. Click **+ Add Party** (or the blue `+` button).
  2. Choose whether this person is a **Customer** or **Supplier**.
  3. Type their **Name** and **Phone Number** (or click the **Import from Contacts** icon to select their number straight from your mobile address book).
  4. (Optional) Enter their shop address and opening debt balance.
  5. Click **Save**.
- **How to Collect Money from a Customer**:
  1. In the Customers tab, locate the customer's card (e.g. Haji Kareem owes `Rs. 45,000`).
  2. Click the green **Receive** button.
  3. Choose whether they are paying against **All Bills (Account Payment)** or a specific invoice.
  4. Enter the amount received (e.g. `Rs. 30,000`).
  5. Choose whether they paid in **Cash** or **Bank Transfer**.
  6. Click **Save Payment**. The customer's debt drops immediately to `Rs. 15,000` and cash in hand increases.
- **How to Send a Khata Statement on WhatsApp**:
  1. Tap on the customer's name to open their **Ledger** (`SCR-09`).
  2. Tap the **WhatsApp** icon at the top right.
  3. The app writes a professional Urdu/English message showing their previous balance, recent payments, and current balance, and opens WhatsApp ready to send.
  4. You can also click **Print Statement** to print a formal paper statement with your company header.

---

## 5. Retail Counter Point of Sale (POS)

### Screen: Retail POS Checkout (`SCR-03`)
- **Purpose**: Fast counter sales for grocery stores, pharmacies, and retail shops where items are scanned with barcodes and receipts are printed immediately.
- **How to Access**: Left sidebar or bottom bar -> Tap **POS**.
- **How to Make a Sale**:
  1. The barcode input is already highlighted. Scan the item's barcode with your scanner (or tap the product on the screen).
  2. The item pops into your cart with quantity 1.
  3. Scan again or tap `+` to increase quantity.
  4. Customer gives you money. Type what they handed you into **Tendered Amount** (e.g. Total is `Rs. 1,450`, customer gives `Rs. 2,000`).
  5. The screen immediately displays **Change to Return: Rs. 550**.
  6. Click the large green **Charge / Print Slip** button.
  7. Your thermal printer instantly prints the receipt, the cash drawer opens, stock is deducted, and the cart clears ready for the next customer.

---

## 6. Wholesale Billing & Invoicing

### Screen: Wholesale Invoicing (`SCR-04`)
- **Purpose**: Creating commercial wholesale bills, trade distribution invoices, and recording supplier purchases with credit tracking.
- **How to Access**: Left sidebar -> Tap **New Transaction**.
- **How to Create a Wholesale Sale Bill**:
  1. Ensure the top toggle is set to **Sale**.
  2. Select your **Customer** from the dropdown. Their old balance will appear on screen.
  3. (Optional) Select the booking **Salesman**.
  4. Under Items, select your **Product**.
  5. Select which warehouse **Stock Batch** to fulfill from.
  6. Enter the **Quantity** (e.g. `20`) and verify the **Rate** (e.g. `Rs. 5,500`).
  7. (Optional) Enter line discount % (e.g. `2%`).
  8. Click **+ Add Item** to add more products to the bill.
  9. (Optional) Under Charges, enter any freight or labour costs (e.g. Transport `Rs. 1,500`).
  10. Under Payment, enter how much cash the customer is paying today in **Paid Amount** (e.g. `Rs. 50,000`). Any unpaid balance will automatically be added to the customer's Khata credit.
  11. Click **Save & Print**.
  12. The app saves the bill, deducts warehouse stock, updates the customer's Khata, and opens the printable invoice preview.
- **How to Record a Purchase from a Supplier**:
  1. Toggle the top switch to **Purchase**.
  2. Select your **Supplier** and type their external invoice number in **Bill No**.
  3. Add the items and purchase rates negotiated.
  4. Enter advance payment (if any) and click **Save**. Stock is increased and supplier balance updated.

---

## 7. Processing Product Returns

### Screen: Product Returns Tab (`SCR-05`)
- **Purpose**: Return damaged or unwanted goods from customers, or return items back to suppliers.
- **How to Access**: In **New Transaction** (`SCR-04`), click the **Returns** segment on the top toggle.
- **How to Process a Customer Return**:
  1. Select **Sale Return**.
  2. Type the original bill number in **Original Bill No** (e.g. `INV-1045`) and click the Search icon.
  3. The items from that bill appear on screen showing what was originally purchased and original rates.
  4. In the **Return Qty** field, enter how many units the customer brought back (e.g. `2`).
  5. Choose whether to give the customer cash back or credit their Khata account.
  6. Click **Submit Return**.
  7. The app safely puts the 2 units back into your warehouse inventory, deducts the invoice amount from the customer's debt, and logs the return.

---

## 8. Daily Expenses & Cash Drawer (Cash Book)

### Screen: Cash Book (`SCR-11`) & Expenses (`SCR-10`)
- **Purpose**: Track every single rupee entering or leaving your shop drawer.
- **How to Access**: Left sidebar -> Tap **Cash Book** or **Expenses**.
- **How to Log Daily Expenses (Tea, Rent, Bills)**:
  1. Go to **Expenses** (`SCR-10`) and click **+ Add Expense**.
  2. Choose or type the category (e.g. `Electricity`, `Tea / Snacks`, `Shop Rent`).
  3. Enter the amount (e.g. `Rs. 500`) and click **Save**.
  4. The expense is logged, and that Rs. 500 is automatically subtracted from your cash drawer.
- **How to Use Cash Book**:
  - The Cash Book screen displays **Total Cash In**, **Total Cash Out**, and **Net Cash in Drawer**.
  - If you need to manually add cash (e.g. owner capital injection), click the green **Cash In** button.
  - If you need to take out personal cash drawings, click the red **Cash Out** button.

---

## 9. Managing Bank Accounts & Transfers

### Screen: Bank Accounts (`SCR-19`) & Account Transfer (`SCR-13`)
- **Purpose**: Manage multiple corporate bank accounts (Meezan, HBL, UBL) and move funds between your shop drawer and bank.
- **How to Add a Bank Account**:
  1. Go to **Bank Accounts** (`SCR-19`) and click **+ Add Bank**.
  2. Enter the Bank Name, Account Title, and Account Number.
  3. Enter starting balance and click **Save**.
- **How to Deposit Shop Cash into Bank**:
  1. In Cash Book (`SCR-11`), click **Transfer Funds**.
  2. Select **Cash to Bank**.
  3. Choose the destination bank account and type the amount deposited (e.g. `Rs. 100,000`).
  4. Click **Submit Transfer**.
  5. The app automatically subtracts Rs. 100,000 from your physical cash drawer and adds Rs. 100,000 to your bank account balance.

---

## 10. Direct Pass-Through Sales (Brokerage)

### Screen: Direct Sales Dashboard (`SCR-14`) & Form (`SCR-15`)
- **Purpose**: For brokerage and drop-shipping deals where goods move directly from a supplier to a customer without touching your warehouse stock.
- **How to Use**:
  1. Go to **Direct Sales** (`SCR-14`) and click **+ New Direct Sale**.
  2. Select the **Supplier** providing the goods.
  3. Select the **Customer** buying the goods.
  4. Select the **Product**, quantity (e.g. `1,000`), buying price from supplier (e.g. `Rs. 50`), and selling price to customer (e.g. `Rs. 65`).
  5. The screen displays your **Brokerage Margin Profit**: $1,000 \times (65 - 50) = \text{Rs. } 15,000$.
  6. Click **Save Deal**.
  7. The supplier is credited Rs. 50,000, customer is debited Rs. 65,000, and your profit is recorded without affecting warehouse inventory.

---

## 11. Personal Loans (Qarza) Management

### Screen: Qarza Dashboard (`SCR-24`) & Person Detail (`SCR-25`)
- **Purpose**: Track personal and business loans given to friends, partners, or staff separate from commercial customer sales.
- **How to Use**:
  1. Go to **Qarza** (`SCR-24`).
  2. Click **+ Add Person**, enter name and phone, and choose whether **You will get money back** (Receivable) or **You will give money** (Payable).
  3. To record loan activity, tap the person's card and click **Quick Entry**:
     - Choose `GIVE` to lend money.
     - Choose `RETURN` when they pay you back.
     - Choose `TAKE` when you borrow money.
     - Choose `REPAY` when you return borrowed money.
  4. Enter amount and payment mode (Cash/Bank).
  5. Click **Print Statement** to generate a paper statement of the loan.

---

## 12. Financial Reports & Statements

### Screen: Reports Home Hub (`SCR-28`)
- **Purpose**: Access official business statements, tax audits, and profitability reports.
- **Available Reports**:
  - **Sales vs Purchase**: Compares what you sold against what you bought to verify gross profitability.
  - **Cash Flow Report**: Visual graph showing all money entering and leaving your business over time.
  - **Party Outstanding Report**: Complete list of all debtors who owe you money, broken down by aging (0-30 days, 31-60 days, 60+ days overdue).
  - **Trial Balance**: Formal double-entry accounting statement showing all Assets, Liabilities, Incomes, and Expenses to verify books are perfectly balanced.
  - **Supplier Batch Report**: Shows exactly how much stock remains from each supplier's delivery batch.
  - **Party Statement**: Generate and print official account statements for any customer over custom date ranges.

---

## 13. Staff & Security Settings

### Screen: Settings (`SCR-37`), Business Settings (`SCR-38`) & Staff (`SCR-39`)
- **How to Change Language**: In Settings, select **English** or **Urdu** from the dropdown. The entire app switches immediately.
- **How to Add a Salesman or Staff Member**:
  1. Go to **Staff Management** (`SCR-39`) and click **+ Add Staff**.
  2. Enter their email, name, and choose role (`SALESMAN` or `BRANCH_ADMIN`).
  3. The salesman can now log in on their mobile terminal. Their terminal automatically hides profit, cash book, and settings.
- **How to Immediately Block a Terminated Employee**:
  1. In Staff Management, locate the employee.
  2. Toggle their status switch from Active to **Blocked**.
  3. Within seconds, the employee's phone screen locks down and evicts them back to the login screen.
- **How to Sync Data**:
  - The app automatically syncs in the background when connected to WiFi or mobile data.
  - To force an immediate backup, tap the cloud icon in the top header or click **Sync Now** in Settings.

