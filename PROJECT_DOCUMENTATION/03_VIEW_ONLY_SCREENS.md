# 03. Category A: Information & View-Only Screens

This document provides exhaustive technical and functional documentation for all 21 Category A (Information / View-Only) screens. While these screens may host navigation triggers, date filters, and PDF export buttons, their core purpose is data aggregation, accounting visualization, and reporting.

---

## Screen SCR-02: Analytics Dashboard

### 1. Metadata
- **Screen ID**: `SCR-02`
- **Screen Name**: Analytics Dashboard
- **Source Code Location**: `lib/presentation/screens/dashboard/dashboard_screen.dart`
- **Screen Purpose**: Central operational command center providing real-time KPI metrics, stock valuation, liquidity status, 7-day revenue charts, period summaries, and recent transaction feeds.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`. (Note: Salesmen see restricted financial figures; Profit requires secret password if configured).
- **Navigation Path**: Initial landing post-login via `AppRoutes.dashboard` (`/dashboard`), or sidebar/bottom bar item.

### 2. Information Displayed & Calculation Logic
| Field Name | Description | Source | Calculation / Derivation Logic | Static/Dynamic |
|---|---|---|---|---|
| `totalProducts` | Count of catalog products | `DashboardDao.totalProducts` | `SELECT COUNT(*) FROM products WHERE business_id = ? AND is_deleted = 0` | Dynamic |
| `totalReceivable` | Inbound customer debts | `DashboardDao.totalReceivable` | `SELECT SUM(balance) FROM parties WHERE business_id = ? AND type = 'customer' AND balance > 0` | Dynamic |
| `totalPayable` | Outbound supplier obligations | `DashboardDao.totalPayable` | `SELECT SUM(balance) FROM parties WHERE business_id = ? AND type = 'supplier' AND balance > 0` | Dynamic |
| `totalStockValue` | Warehouse stock inventory valuation | `DashboardDao.totalStockValue` | $\sum (\text{remaining\_qty} \times \text{purchase\_rate})$ across non-deleted `stock_batches` | Dynamic |
| `cashInHand` | Current drawer cash liquidity | `DashboardDao.cashInHand` | $\sum \text{Cash In} - \sum \text{Cash Out}$ from `cash_entries` | Dynamic |
| `todaysSales` | Gross revenue for today | `DashboardDao.todaysSales` | $\sum \text{total}$ from `transactions` where `type = 'sale'` and date matches today | Dynamic |
| `todaysPurchases`| Gross procurement for today | `DashboardDao.todaysPurchases` | $\sum \text{total}$ from `transactions` where `type = 'purchase'` and date matches today | Dynamic |
| `dailySales` | 7-day revenue trend | `DashboardDao.getDailySales` | Aggregated daily sales sums for the past 7 calendar days | Dynamic |
| `businessStats` | Period financial summary | `DashboardDao.getBusinessStats` | Sales total, purchase total, operational expenses, and Net Profit: $\text{Profit} = \text{Sales} - (\text{COGS} + \text{Expenses})$ | Dynamic |

### 3. Sections & UI Components
1. **Header Bar**: Business name display, cloud sync status indicator icon, language selector, and active user greeting.
2. **Key Metric Cards (`_StatsGrid`)**: 4 primary stat cards (Total Stock Value, Cash in Hand, Total Receivable, Total Payable).
3. **Period Summary Tabs (`_PeriodSummaryCards`)**: Toggle between Today, This Week, This Month, and All Time. Displays Sales, Purchases, Expenses, and Net Profit.
4. **Profit Reveal Control**: If `InvoiceTemplateConfig.requirePasswordForProfit` is active, Net Profit is masked (`****`). Clicking calls `_toggleProfitVisibility()`, prompting for admin secret code.
5. **Sales Performance Chart**: Line/Bar chart rendered via `fl_chart` plotting revenue over the past 7 days.
6. **Recent Transactions Feed (`_RecentSection`)**: Expandable lists of recent Sales and Purchases with search and date filter.

### 4. Interactive Elements & Actions
| Button / Element | Location | Purpose | Function Called | Result |
|---|---|---|---|---|
| Stock Card | Top Grid | Quick navigation to inventory | `Navigator.pushNamed(AppRoutes.products)` | Opens Products screen |
| Receivable Card | Top Grid | Quick navigation to debtors | `Navigator.pushNamed(AppRoutes.parties)` | Opens Party List filtered to Customers |
| Payable Card | Top Grid | Quick navigation to creditors | `Navigator.pushNamed(AppRoutes.parties)` | Opens Party List filtered to Suppliers |
| Period Tabs | Middle Section | Filter financial performance | `setState(() => _selectedPeriod = p)` | Reloads stats for selected timeframe |
| Profit Card | Period Grid | Reveal confidential profit | `_toggleProfitVisibility()` | Shows `AppSecretPasswordDialog`; unmasks profit |
| View Receipt | Recent Row | Print/View invoice PDF | `PdfService.generateInvoicePdf(...)` | Opens PDF preview modal |
| Edit Transaction | Recent Row | Modify historic bill | `Navigator.pushNamed(AppRoutes.transactionEdit)` | Navigates to edit screen |
| Delete Transaction| Recent Row | Delete erroneous record | `TransactionService.deleteTransaction(id)` | Prompts secret PIN, reverses stock/khata |

### 5. UI States & User Workflow
- **Loading State**: Displays centralized `CircularProgressIndicator` while DAO queries execute asynchronously.
- **Empty State**: Metric cards show `Rs. 0.00`; Recent transactions feed displays `"No recent transactions found"`.
- **Workflow**: User logs in -> Dashboard queries SQLite database -> Aggregates cards and charts -> User monitors cash in hand and receivables -> Clicks on an overdue debtor to view khata.

---

## Screen SCR-09: Party Ledger & Statement Screen

### 1. Metadata
- **Screen ID**: `SCR-09`
- **Screen Name**: Party Ledger & Statement Screen
- **Source Code Location**: `lib/presentation/screens/PartyLedger/party_ledger_screen.dart`
- **Screen Purpose**: Detailed running account ledger (Khata) for a specific customer or supplier.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`.
- **Navigation Path**: Navigated from Party List (`SCR-08`) by tapping any party card or clicking "View Ledger".

### 2. Information Displayed & Calculation Logic
- **Party Profile**: Name, Phone Number, Business Address, Credit Limit, and Category (`customer` or `supplier`).
- **Financial Balance Metrics**:
  - `Opening Balance`: Static baseline imported or recorded at account creation.
  - `Total Debit`: $\sum \text{Debit entries}$ (Sales invoices, cash paid to suppliers, debit notes).
  - `Total Credit`: $\sum \text{Credit entries}$ (Customer payments, purchase bills, credit notes).
  - `Current Balance`: $\text{Opening Balance} + \text{Debits} - \text{Credits}$.
- **Chronological Ledger Table**:
  - Columns: Date/Time, Bill / Ref No, Type Badge (`Sale`, `Purchase`, `Payment In`, `Payment Out`, `Return`), Debit Amount, Credit Amount, Running Balance, Salesman Name, Note.

### 3. Interactive Elements & Actions
| Button / Element | Location | Purpose | Function Called | Result |
|---|---|---|---|---|
| Date Filter Button | App Bar / Header | Filter ledger entries | `showDateRangePicker(...)` | Filters transactions within range |
| Print Statement | Action Bar | Generate formal PDF statement | `PdfService.generatePartyStatement(...)` | Launches PDF print preview dialog |
| WhatsApp Share | Action Bar | Send statement to customer | `_showWhatsAppDialog()` | Opens WhatsApp with pre-filled ledger balance |
| Edit Party | Header Card | Update party details | `_showEditPartyDialog()` | Modal to edit name, phone, credit limit |
| Lump Sum Breakdown | Ledger Row | View bill allocation | `_showLumpSumBreakdownDialog(r)` | Shows which bills were cleared by payment |
| View Invoice | Ledger Row | View original bill PDF | `PdfService.generateInvoicePdf(...)` | Renders original thermal or standard invoice |
| Delete Entry | Ledger Row | Delete transaction | `_deleteTransaction(id)` | Prompts secret PIN; calls `TransactionService` |

---

## Screen SCR-11: Cash Book Register

### 1. Metadata
- **Screen ID**: `SCR-11`
- **Screen Name**: Cash Book Register
- **Source Code Location**: `lib/presentation/screens/Cash Book/cash_book_screen.dart`
- **Screen Purpose**: Real-time physical cash and bank liquidity tracking register.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`).
- **Navigation Path**: Sidebar -> "Cash Book" (`AppRoutes.cashBook`).

### 2. Information Displayed
- **Summary Header Cards**:
  - `Total Cash In`: Sum of all cash receipts for the selected period.
  - `Total Cash Out`: Sum of all cash disbursements for the selected period.
  - `Net Cash Balance`: Physical cash in drawer ($\text{In} - \text{Out}$).
  - `Bank Accounts Balance`: Clickable card aggregating liquid balances across all registered bank accounts.
- **Cash Movement Table**:
  - Columns: Date/Timestamp, Transaction Type, Source / Destination Entity, Description / Remarks, Payment Mode (`Cash`, `Bank`), Cash In (`+`), Cash Out (`-`), Net Running Cash.

### 3. Interactive Elements & Actions
| Button / Element | Location | Purpose | Function Called | Result |
|---|---|---|---|---|
| Date Range Filter | Header | Filter cash entries | `showDateRangePicker` | Reloads cash ledger entries |
| Flow Filter | Filter Bar | Show All / In Only / Out Only | `setState(() => _flowFilter = f)` | Toggles table row visibility |
| Bank Card Click | Summary Grid | View individual bank balances | `_showBankBreakdown(context)` | Modal with individual bank balances |
| Cash In Button | Bottom / Floating | Record manual cash inflow | Shows `CashInOutBottomSheet` (mode: In) | Opens Category B data entry sheet |
| Cash Out Button | Bottom / Floating | Record manual cash outflow | Shows `CashInOutBottomSheet` (mode: Out) | Opens Category B data entry sheet |
| Transfer Button | Action Bar | Transfer between cash & bank | Shows `AccountTransferDialog` | Opens Category B transfer modal |
| Export PDF | Header Action | Export Cash Book statement | `CashBookPdfService.generate(...)` | Launches printable PDF document |

---

## Screen SCR-14: Direct Sales Dashboard

### 1. Metadata
- **Screen ID**: `SCR-14`
- **Screen Name**: Direct Sales Dashboard
- **Source Code Location**: `lib/presentation/screens/Direct Sales/direct_sales_dashboard_screen.dart`
- **Screen Purpose**: Monitor pass-through brokerage, commission, and drop-shipping transactions.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Condition: `InvoiceTemplateConfig.showDirectSales = true`).
- **Navigation Path**: Sidebar -> "Direct Sales" (`AppRoutes.directSales`).

### 2. Information Displayed
- **KPI Cards**: Total Direct Deals Count, Total Supplier Purchase Cost, Total Customer Sale Value, Net Brokerage / Margin Profit ($\text{Total Sale} - \text{Total Buy}$).
- **Deals Table**: Date, Deal ID, Supplier Name, Customer Name, Products, Buy Amount, Sale Amount, Margin (Profit), Payment Status.

### 3. Interactive Elements & Actions
| Button / Element | Location | Purpose | Function Called | Result |
|---|---|---|---|---|
| New Direct Sale | Top Right FAB/Button | Record new brokerage sale | `showDialog(DirectSalesForm())` | Opens `SCR-15` Form modal |
| Edit Deal | Row Action | Edit transaction | `showDialog(DirectSalesForm(sale: s))` | Opens `SCR-15` in edit mode |
| Delete Deal | Row Action | Delete record | `dao.delete(id)` | Deletes deal and updates balances |
| Search Filter | Header | Filter by party or product | `_onSearchChanged(q)` | Filters table rows dynamically |

---

## Screen SCR-17: Completed Reserved Sales Screen

### 1. Metadata
- **Screen ID**: `SCR-17`
- **Screen Name**: Completed Reserved Sales Screen
- **Source Code Location**: `lib/presentation/screens/completed_reserved_sales_screen.dart`
- **Screen Purpose**: Historical archive of completed and fulfilled reserved stock orders.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reserved Sales Screen (`SCR-16`) -> "View Completed" button.

### 2. Information Displayed
- List of fully delivered reserved sales.
- Fields: Bill Number, Customer Name, Booking Date, Fulfilled/Delivered Date, Total Quantity, Total Bill Value, Status Badge (`COMPLETED`).
- Search bar to look up historical reserved bills by customer or invoice number.

---

## Screen SCR-20: Bank Transaction History Screen

### 1. Metadata
- **Screen ID**: `SCR-20`
- **Screen Name**: Bank Transaction History Screen
- **Source Code Location**: `lib/presentation/screens/bank/bank_transaction_history_screen.dart`
- **Screen Purpose**: Transactional ledger for a specific financial bank account.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Bank Accounts Screen (`SCR-19`) -> Tap on any bank account card.

### 2. Information Displayed
- **Account Summary Card**: Bank Name, Account Title, Account Number, Branch Code, Current Available Balance.
- **Transaction History List**:
  - Columns: Date & Time, Description, Type (`DEPOSIT`, `WITHDRAWAL`, `TRANSFER_IN`, `TRANSFER_OUT`), Amount, Running Balance After Transaction.
- **Empty State**: `"No transactions recorded for this bank account"`.

---

## Screen SCR-21: Bank Reconciliation Reports Screen

### 1. Metadata
- **Screen ID**: `SCR-21`
- **Screen Name**: Bank Reconciliation Reports Screen
- **Source Code Location**: `lib/presentation/screens/bank/bank_reports_screen.dart`
- **Screen Purpose**: Multi-bank liquidity audit and cross-account reconciliation report.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Bank Accounts Screen (`SCR-19`) -> "Bank Reports" icon button (`AppRoutes.bankReports`).

### 2. Information Displayed
- Aggregate Metrics: Total Deposits across all banks, Total Withdrawals, Net Liquid Bank Holdings.
- Bank Comparison Table: Bank Name, Account Number, Total Inflow, Total Outflow, Net Balance, Percentage of Total Liquidity.

---

## Screen SCR-23: Investor Ledger Screen

### 1. Metadata
- **Screen ID**: `SCR-23`
- **Screen Name**: Investor Ledger Screen
- **Source Code Location**: `lib/presentation/screens/investors/investors_screen.dart` (lines 634-757)
- **Screen Purpose**: Account ledger tracking capital contributions, profit distributions, loss adjustments, and withdrawals for a single capital investor.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Investors Screen (`SCR-22`) -> Tap on any investor card.

### 2. Information Displayed
- Investor Name, Contact Phone, Current Capital Equity Balance.
- Ledger Table: Date, Entry Type (`INVESTMENT`, `WITHDRAWAL`, `PROFIT`, `LOSS`), Amount, Net Balance, Notes / Batch Reference.
- Export Statement button to generate investor audit PDF.

---

## Screen SCR-26: Salesman List Screen

### 1. Metadata
- **Screen ID**: `SCR-26`
- **Screen Name**: Salesman List Screen
- **Source Code Location**: `lib/presentation/screens/salesman/salesman_list_screen.dart`
- **Screen Purpose**: Directory of field salesmen and distributors with aggregate revenue metrics.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Condition: `InvoiceTemplateConfig.showSalesmanInInvoice = true`).
- **Navigation Path**: Sidebar -> "Salesmen" (`AppRoutes.salesmen`).

### 2. Information Displayed
- Salesman Name (sourced from `users` table with role `SALESMAN`, `business_settings`, and past transactions).
- Invoices Count: Total sales bills generated under this salesman.
- Total Sales Generated: Cumulative gross volume sold.
- Average Ticket Size: $\text{Total Revenue} / \text{Invoices Count}$.
- Click on salesman navigates to `SCR-27`.

---

## Screen SCR-27: Salesman Detail & Performance Screen

### 1. Metadata
- **Screen ID**: `SCR-27`
- **Screen Name**: Salesman Detail & Performance Screen
- **Source Code Location**: `lib/presentation/screens/salesman/salesman_detail_screen.dart`
- **Screen Purpose**: In-depth sales breakdown by product and customer for an individual salesman.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Salesman List (`SCR-26`) -> Tap on salesman card (`AppRoutes.salesmanDetail`).

### 2. Information Displayed
- Salesman Name and Total Career Volume Header.
- **Tab 1: Product Breakdown**:
  - Columns: Product Name, Total Quantity Sold, Unit, Total Revenue Generated.
- **Tab 2: Customer Breakdown**:
  - Columns: Customer Name, Invoices Count, Total Sales Billed.
- **Action**: "Export Salesman Report" button calls `PdfService.generateSalesmanCustomerReportPdf` to print an official performance statement.

---

## Screen SCR-28: Reports Home Hub

### 1. Metadata
- **Screen ID**: `SCR-28`
- **Screen Name**: Reports Home Hub
- **Source Code Location**: `lib/presentation/screens/reports/reports_home_screen.dart`
- **Screen Purpose**: Unified launcher and directory for all management and accounting reports.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`).
- **Navigation Path**: Sidebar -> "Reports" (`AppRoutes.reports`).

### 2. Information Displayed (Navigation Cards Grid)
1. **Sales vs Purchase Report** -> Navigates to `SCR-29` (`AppRoutes.salesVsPurchaseReport`).
2. **Cash Flow Report** -> Navigates to `SCR-30` (`AppRoutes.cashFlowReport`).
3. **Party Outstanding Report** -> Navigates to `SCR-31` (`AppRoutes.partyOutstandingReport`).
4. **Trial Balance Report** -> Navigates to `SCR-32` (`AppRoutes.trialBalanceReport`).
5. **Supplier Batch Purchases Report** -> Navigates to `SCR-33` (`AppRoutes.supplierBatchReport`).
6. **Investor Report** -> Navigates to `SCR-34` (`AppRoutes.investorReport`).
7. **Party Statement Report** -> Navigates to `SCR-35` (`AppRoutes.partyStatementReport`).
8. **Batch Inventory Audit** -> Navigates to `SCR-36` (`AppRoutes.batchAudit`).

---

## Screen SCR-29: Sales vs Purchase Report Screen

### 1. Metadata
- **Screen ID**: `SCR-29`
- **Screen Name**: Sales vs Purchase Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/sales_vs_purchase_report_screen.dart`
- **Screen Purpose**: Comparative revenue vs procurement cost analysis across date ranges.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Sales vs Purchase".

### 2. Information Displayed
- Date filter controls: Today, This Week, This Month, Custom Date Range.
- KPI Cards: Total Sales Revenue, Total Purchase Spend, Gross Trading Margin ($\text{Sales} - \text{Purchases}$), Margin Ratio %.
- FlChart Bar Graph comparing monthly sales and purchase volumes.

---

## Screen SCR-30: Cash Flow Report Screen

### 1. Metadata
- **Screen ID**: `SCR-30`
- **Screen Name**: Cash Flow Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/cash_flow_report_screen.dart`
- **Screen Purpose**: Detailed audit of liquid cash inflows versus outflows.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Cash Flow".

### 2. Information Displayed
- Inflow Breakdown: Customer Cash Recoveries, Cash Sales, Investor Injections, Qarza Collected.
- Outflow Breakdown: Supplier Payments, Cash Purchases, Operational Expenses, Investor Payouts, Qarza Repaid.
- Net Operating Cash Flow: $\sum \text{Inflows} - \sum \text{Outflows}$.
- Visual timeline curve of cash liquidity.

---

## Screen SCR-31: Party Outstanding / Debt Aging Report Screen

### 1. Metadata
- **Screen ID**: `SCR-31`
- **Screen Name**: Party Outstanding / Debt Aging Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/party_outstanding_report_screen.dart`
- **Screen Purpose**: Credit recovery management and debt aging report.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Party Outstanding".

### 2. Information Displayed
- Aggregate Metrics: Total Customer Debt (Receivables), Total Supplier Dues (Payables), Net Credit Exposure.
- Debt Aging Brackets:
  - Current (0 - 30 days)
  - Overdue (31 - 60 days)
  - Critical / Non-Performing (60+ days overdue)
- Outstanding Parties Table: Party Name, Phone, Account Type, Last Payment Date, Overdue Days, Balance Amount.
- Action: "Export Recovery List" to print or export debt collection sheets.

---

## Screen SCR-32: Trial Balance Report Screen

### 1. Metadata
- **Screen ID**: `SCR-32`
- **Screen Name**: Trial Balance Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/trial_balance_report.dart`
- **Screen Purpose**: Formal double-entry bookkeeping trial balance verifying mathematical ledger equilibrium.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Trial Balance".

### 2. Information Displayed
- Trial Balance Ledger Table:
  - Account Code / ID, Account Name, Account Classification (`Asset`, `Liability`, `Income`, `Expense`), Total Debit, Total Credit.
- Accounting Verification Footer:
  - Total Debits ($\sum \text{DR}$)
  - Total Credits ($\sum \text{CR}$)
  - Equilibrium Badge: Green `"Balanced"` if $|\text{Total DR} - \text{Total CR}| \le 0.0001$; Red `"Unbalanced Discrepancy"` if mismatched.
- Print Trial Balance PDF button.

---

## Screen SCR-33: Supplier Batch Purchases Report Screen

### 1. Metadata
- **Screen ID**: `SCR-33`
- **Screen Name**: Supplier Batch Purchases Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/supplier_batch_report_screen.dart`
- **Screen Purpose**: Track performance, remaining stock, and profitability of stock batches acquired from a supplier.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Supplier Batch Report".

### 2. Information Displayed
- Supplier selector dropdown and date range picker.
- Batches Table: Batch Code, Product Name, Purchase Date, Initial Qty, Sold Qty, Remaining Qty, Purchase Rate, Current Batch Value, Realized Revenue.

---

## Screen SCR-34: Investor Audit Report Screen

### 1. Metadata
- **Screen ID**: `SCR-34`
- **Screen Name**: Investor Audit Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/investor_report_screen.dart`
- **Screen Purpose**: Comprehensive audit statement of invested capital, batch allocations, and profit share splits.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Investor Report" (or from `SCR-22`).

### 2. Information Displayed
- Investor selector and date filter.
- Financial Metrics: Total Capital Injected, Batches Financed, Inventory Sold from Funded Batches, Total Profit Earned, Total Capital Withdrawn, Net Current Equity.
- Export to official investor PDF statement.

---

## Screen SCR-35: Party Statement Report Screen

### 1. Metadata
- **Screen ID**: `SCR-35`
- **Screen Name**: Party Statement Report Screen
- **Source Code Location**: `lib/presentation/screens/reports/party_statement_screen.dart`
- **Screen Purpose**: Generate printable official Statements of Account for any customer or supplier.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Party Statement".

### 2. Information Displayed
- Party Search & Selector dropdown.
- Date Range Selector (From Date - To Date).
- Real-time Statement Preview: Business Letterhead, Customer Details, Opening Balance, Chronological Ledger Lines, Total Invoiced, Total Paid, Closing Balance.
- "Print / Export PDF" button invoking `PdfService`.

---

## Screen SCR-36: Batch Inventory Audit Screen

### 1. Metadata
- **Screen ID**: `SCR-36`
- **Screen Name**: Batch Inventory Audit Screen
- **Source Code Location**: `lib/presentation/screens/reports/batch_audit_screen.dart`
- **Screen Purpose**: Warehouse discrepancy audit and batch stock verification.
- **Access Roles**: `SUPER_ADMIN`, `BRANCH_ADMIN`.
- **Navigation Path**: Reports Hub (`SCR-28`) -> "Batch Audit".

### 2. Information Displayed
- List of all physical batches: Batch ID, Product Name, Date Created, Initial Quantity Received, Current System Remaining Quantity, Physical Adjustment History, Zero-Out Status.

---

## Screen SCR-40: User Profile Screen

### 1. Metadata
- **Screen ID**: `SCR-40`
- **Screen Name**: User Profile Screen
- **Source Code Location**: `lib/presentation/screens/settings/profile_screen.dart`
- **Screen Purpose**: Display active user account information, assigned role, branch association, and session devices.
- **Access Roles**: All Roles (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`).
- **Navigation Path**: Settings Screen (`SCR-37`) -> Tap user profile header.

### 2. Information Displayed
- User Name, Email, Phone Number.
- Security Role Badge (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`).
- Assigned Business Branch ID and Name.
- Account Created Date, Last Cloud Sync Timestamp.

---

## Screen SCR-41: App Control Barrier (Remote Kill Switch) Overlay

### 1. Metadata
- **Screen ID**: `SCR-41`
- **Screen Name**: App Control Barrier (Remote Kill Switch)
- **Source Code Location**: `lib/presentation/widgets/app_control_barrier.dart`
- **Screen Purpose**: High-security modal barrier enforcing remote license suspension or client account lockout.
- **Access Roles**: Activated system-wide when `app_control.is_active = false` in Supabase.
- **Navigation Path**: Root Builder Overlay wrapping `MaterialApp` in `main.dart`.

### 2. Information Displayed
- Suspension Icon (Red Shield / Lock).
- Custom Administrative Suspension Message (e.g. `"This application license has been suspended. Please contact the administrator to restore access."`).
- Administrator Contact Name.
- Administrator Contact Phone Number with direct "Call Administrator" button invoking `url_launcher`.
- Re-check Status button querying Supabase real-time status.

