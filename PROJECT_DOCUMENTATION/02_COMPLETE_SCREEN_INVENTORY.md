# 02. Complete Screen Inventory

This document provides a comprehensive inventory of every screen, page, tab, and full modal interface discovered in the codebase. Each screen is assigned a unique tracking ID, classified into **Category A (View-Only / Information)** or **Category B (Data Entry / Data Management)**, and mapped to its exact source code file, route path, access controls, and navigation flow.

---

## 1. Screen Master Inventory Table

| Screen ID | Screen Name | Category | Source Code File | Route / Navigation Path | Access Roles |
|---|---|---|---|---|---|
| **SCR-01** | Authentication & Login Screen | Category B | `lib/presentation/screens/auth/login_screen.dart` | `AppRoutes.login` (`/login`) | Unauthenticated / All Roles |
| **SCR-02** | Analytics Dashboard | Category A | `lib/presentation/screens/dashboard/dashboard_screen.dart` | `AppRoutes.dashboard` (`/dashboard`) | All Roles (`SUPER_ADMIN`, `BRANCH_ADMIN`, `SALESMAN`) |
| **SCR-03** | Retail Point of Sale (POS) | Category B | `lib/presentation/screens/pos/retail_pos_screen.dart` | `AppRoutes.pos` (`/pos`) | All Roles |
| **SCR-04** | Wholesale Invoicing (Sale/Purchase) | Category B | `lib/presentation/screens/transactions/transaction_screen.dart` | `AppRoutes.transaction` (`/transaction`) | All Roles |
| **SCR-05** | Transaction Returns Processing Tab | Category B | `lib/presentation/screens/transaction_return_screen.dart` | Embedded tab in `transaction_screen.dart` | All Roles |
| **SCR-06** | Transaction Edit Screen | Category B | `lib/presentation/screens/transaction_edit_screen.dart` | `AppRoutes.transactionEdit` (`/transaction-edit`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Secret Code Required) |
| **SCR-07** | Product Management Screen | Category B | `lib/presentation/screens/products/products_screen.dart` | `AppRoutes.products` (`/products`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`) |
| **SCR-08** | Party Management (Customers & Suppliers) | Category B | `lib/presentation/screens/PartyLedger/party_list_screen.dart` | `AppRoutes.parties` (`/parties`) | All Roles |
| **SCR-09** | Party Ledger & Statement Screen | Category A | `lib/presentation/screens/PartyLedger/party_ledger_screen.dart` | `AppRoutes.partyLedger` (`/party-ledger`) | All Roles |
| **SCR-10** | Business Expense Ledger | Category B | `lib/presentation/screens/Expense/expense_screen.dart` | `AppRoutes.expenses` (`/expenses`) | All Roles |
| **SCR-11** | Cash Book Register | Category A | `lib/presentation/screens/Cash Book/cash_book_screen.dart` | `AppRoutes.cashBook` (`/cash-book`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`) |
| **SCR-12** | Cash In / Out Entry Modal | Category B | `lib/presentation/screens/Cash Book/widgets/cash_in_out_bottom_sheet.dart` | Modal from `cash_book_screen.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-13** | Account Fund Transfer Dialog | Category B | `lib/presentation/screens/Cash Book/widgets/account_transfer_dialog.dart` | Modal from `cash_book_screen.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-14** | Direct Sales Dashboard | Category A | `lib/presentation/screens/Direct Sales/direct_sales_dashboard_screen.dart` | `AppRoutes.directSales` (`/direct-sales`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Flag: `showDirectSales`) |
| **SCR-15** | Direct Sales Entry Form | Category B | `lib/presentation/screens/Direct Sales/direct_sale_form.dart` | Modal / Dialog from `direct_sales_dashboard_screen.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-16** | Reserved Sales Screen | Category B | `lib/presentation/screens/reserved_sales.dart` | `AppRoutes.reservedSales` (`/reserved-sales`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Flag: `kAllowReserveStock`) |
| **SCR-17** | Completed Reserved Sales Screen | Category A | `lib/presentation/screens/completed_reserved_sales_screen.dart` | Pushed via `MaterialPageRoute` from `reserved_sales.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-18** | Quotation / Estimate Builder | Category B | `lib/presentation/screens/quotation/quotation_screen.dart` | `AppRoutes.quotation` (`/quotation`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`) |
| **SCR-19** | Bank Accounts Management Screen | Category B | `lib/presentation/screens/bank/bank_accounts_screen.dart` | `AppRoutes.bankAccounts` (`/bank-accounts`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`) |
| **SCR-20** | Bank Transaction History Screen | Category A | `lib/presentation/screens/bank/bank_transaction_history_screen.dart` | Pushed via `MaterialPageRoute` from `bank_accounts_screen.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-21** | Bank Reconciliation Reports Screen | Category A | `lib/presentation/screens/bank/bank_reports_screen.dart` | `AppRoutes.bankReports` (`/bank-reports`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-22** | Investors Management Screen | Category B | `lib/presentation/screens/investors/investors_screen.dart` | `AppRoutes.investors` (`/investors`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Flag: `showInvestors`) |
| **SCR-23** | Investor Ledger Screen | Category A | `lib/presentation/screens/investors/investors_screen.dart` (lines 634-757) | Pushed via `MaterialPageRoute` from `investors_screen.dart` | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-24** | Qarza (Loans) Dashboard Screen | Category B | `lib/presentation/screens/qarza/qarza_dashboard_screen.dart` | `AppRoutes.qarzaHome` (`/qarza`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Flag: `showQarza`) |
| **SCR-25** | Qarza (Loans) Detail & Ledger Screen | Category B | `lib/presentation/screens/qarza/qarza_detail_screen.dart` | `AppRoutes.qarzaDetail` (`/qarza-detail`) or Pushed | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-26** | Salesman List Screen | Category A | `lib/presentation/screens/salesman/salesman_list_screen.dart` | `AppRoutes.salesmen` (`/salesmen`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-27** | Salesman Detail & Performance Screen | Category A | `lib/presentation/screens/salesman/salesman_detail_screen.dart` | `AppRoutes.salesmanDetail` (`/salesman-detail`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-28** | Reports Home Hub | Category A | `lib/presentation/screens/reports/reports_home_screen.dart` | `AppRoutes.reports` (`/reports`) | `SUPER_ADMIN`, `BRANCH_ADMIN` (Hidden from `SALESMAN`) |
| **SCR-29** | Sales vs Purchase Report Screen | Category A | `lib/presentation/screens/reports/sales_vs_purchase_report_screen.dart` | `AppRoutes.salesVsPurchaseReport` (`/reports/sales-vs-purchase`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-30** | Cash Flow Report Screen | Category A | `lib/presentation/screens/reports/cash_flow_report_screen.dart` | `AppRoutes.cashFlowReport` (`/reports/cash-flow`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-31** | Party Outstanding / Debt Aging Report | Category A | `lib/presentation/screens/reports/party_outstanding_report_screen.dart` | `AppRoutes.partyOutstandingReport` (`/reports/party-outstanding`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-32** | Trial Balance Report Screen | Category A | `lib/presentation/screens/reports/trial_balance_report.dart` | `AppRoutes.trialBalanceReport` (`/reports/trial-balance`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-33** | Supplier Batch Purchases Report | Category A | `lib/presentation/screens/reports/supplier_batch_report_screen.dart` | `AppRoutes.supplierBatchReport` (`/reports/supplier-batch`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-34** | Investor Audit Report Screen | Category A | `lib/presentation/screens/reports/investor_report_screen.dart` | `AppRoutes.investorReport` (`/reports/investor-report`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-35** | Party Statement Report Screen | Category A | `lib/presentation/screens/reports/party_statement_screen.dart` | `AppRoutes.partyStatementReport` (`/party-statement-screen`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-36** | Batch Inventory Audit Screen | Category A | `lib/presentation/screens/reports/batch_audit_screen.dart` | `AppRoutes.batchAudit` (`/batch-audit`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-37** | Application Settings Screen | Category B | `lib/presentation/screens/settings/settings_screen.dart` | `AppRoutes.settings` (`/settings`) | All Roles (Features restricted by role) |
| **SCR-38** | Business Settings & Branches Screen | Category B | `lib/presentation/screens/settings/business_settings_screen.dart` | `AppRoutes.businessSettings` (`/business-settings`) | `SUPER_ADMIN` only |
| **SCR-39** | Staff Management Screen | Category B | `lib/presentation/screens/settings/staff_screen.dart` | `AppRoutes.staff` (`/staff`) | `SUPER_ADMIN`, `BRANCH_ADMIN` |
| **SCR-40** | User Profile Screen | Category A | `lib/presentation/screens/settings/profile_screen.dart` | Pushed via `MaterialPageRoute` from `settings_screen.dart` | All Roles |
| **SCR-41** | App Control Barrier (Remote Kill Switch) | Category A | `lib/presentation/widgets/app_control_barrier.dart` | Root Builder Overlay (Global) | System Enforced / Suspended State |

---

## 2. Categorization Breakdown

### Category A: Information / View-Only Screens (21 Screens)
These screens display reports, analytics, transaction histories, ledgers, and statement audits. While they may offer navigation buttons or trigger print/export actions, their primary function is the presentation of existing business data:
1. `SCR-02`: Analytics Dashboard
2. `SCR-09`: Party Ledger & Statement Screen
3. `SCR-11`: Cash Book Register
4. `SCR-14`: Direct Sales Dashboard
5. `SCR-17`: Completed Reserved Sales Screen
6. `SCR-20`: Bank Transaction History Screen
7. `SCR-21`: Bank Reconciliation Reports Screen
8. `SCR-23`: Investor Ledger Screen
9. `SCR-26`: Salesman List Screen
10. `SCR-27`: Salesman Detail & Performance Screen
11. `SCR-28`: Reports Home Hub
12. `SCR-29`: Sales vs Purchase Report Screen
13. `SCR-30`: Cash Flow Report Screen
14. `SCR-31`: Party Outstanding / Debt Aging Report
15. `SCR-32`: Trial Balance Report Screen
16. `SCR-33`: Supplier Batch Purchases Report
17. `SCR-34`: Investor Audit Report Screen
18. `SCR-35`: Party Statement Report Screen
19. `SCR-36`: Batch Inventory Audit Screen
20. `SCR-40`: User Profile Screen
21. `SCR-41`: App Control Barrier (Remote Kill Switch) Overlay

### Category B: Data Entry / Data Management Screens (20 Screens)
These screens accept user input, validate business rules, modify local SQLite tables, insert transactions, adjust stocks, create entities, or update settings:
1. `SCR-01`: Authentication & Login Screen (Cloud Auth, PIN Setup, Biometrics, Restore)
2. `SCR-03`: Retail Point of Sale (POS) Checkout
3. `SCR-04`: Wholesale Invoicing (New Sale / New Purchase)
4. `SCR-05`: Transaction Returns Processing Tab
5. `SCR-06`: Transaction Edit Screen
6. `SCR-07`: Product Management Screen (Add Product, Add Stock, Stock Adjustment modals)
7. `SCR-08`: Party Management Screen (Add Customer/Supplier, Payment Settlement modals)
8. `SCR-10`: Business Expense Ledger (Add Expense modal)
9. `SCR-12`: Cash In / Out Entry Modal
10. `SCR-13`: Account Fund Transfer Dialog
11. `SCR-15`: Direct Sales Entry Form
12. `SCR-16`: Reserved Sales Screen (Release/Deliver Stock modal)
13. `SCR-18`: Quotation / Estimate Builder
14. `SCR-19`: Bank Accounts Management Screen (Add/Edit Bank Account modal)
15. `SCR-22`: Investors Management Screen (Add Investor, Capital/Profit Transaction modals)
16. `SCR-24`: Qarza (Loans) Dashboard Screen (Add Person, Quick Entry modals)
17. `SCR-25`: Qarza (Loans) Detail & Ledger Screen (Add Loan / Repayment modals)
18. `SCR-37`: Application Settings Screen (Language, Cloud Sync, Template preferences)
19. `SCR-38`: Business Settings & Branches Screen (Branding, Branch profile, Reset DB)
20. `SCR-39`: Staff Management Screen (Create Staff, Role assignment, Block/Unblock)

---

## 3. Navigation Hierarchy & Route Tree

```mermaid
flowchart TD
    Login["SCR-01: Login Screen"] -->|Authenticate| Dashboard["SCR-02: Dashboard"]
    
    Dashboard --> POS["SCR-03: Retail POS"]
    Dashboard --> Wholesale["SCR-04: Wholesale Invoicing"]
    Wholesale --> ReturnsTab["SCR-05: Returns Processing Tab"]
    
    Dashboard --> Products["SCR-07: Products Management"]
    Dashboard --> Parties["SCR-08: Party Management"]
    Parties --> PartyLedger["SCR-09: Party Ledger"]
    PartyLedger --> TxEdit["SCR-06: Transaction Edit Screen"]
    
    Dashboard --> Expenses["SCR-10: Expense Ledger"]
    Dashboard --> CashBook["SCR-11: Cash Book"]
    CashBook --> CashInOut["SCR-12: Cash In/Out Sheet"]
    CashBook --> Transfer["SCR-13: Account Transfer"]
    
    Dashboard --> DirectSales["SCR-14: Direct Sales Hub"]
    DirectSales --> DirectForm["SCR-15: Direct Sales Form"]
    
    Dashboard --> Reserved["SCR-16: Reserved Sales"]
    Reserved --> CompletedRes["SCR-17: Completed Reserved Sales"]
    
    Dashboard --> Quotation["SCR-18: Quotation Builder"]
    Dashboard --> Bank["SCR-19: Bank Accounts"]
    Bank --> BankHistory["SCR-20: Bank History"]
    Bank --> BankReports["SCR-21: Bank Reports"]
    
    Dashboard --> Investors["SCR-22: Investors Hub"]
    Investors --> InvLedger["SCR-23: Investor Ledger"]
    
    Dashboard --> Qarza["SCR-24: Qarza Loans"]
    Qarza --> QarzaDetail["SCR-25: Qarza Person Detail"]
    
    Dashboard --> Salesmen["SCR-26: Salesman List"]
    Salesmen --> SalesmanDetail["SCR-27: Salesman Detail"]
    
    Dashboard --> ReportsHub["SCR-28: Reports Home Hub"]
    ReportsHub --> RepSalesPurch["SCR-29: Sales vs Purchase"]
    ReportsHub --> RepCashFlow["SCR-30: Cash Flow"]
    ReportsHub --> RepOutstanding["SCR-31: Party Outstanding"]
    ReportsHub --> RepTrialBal["SCR-32: Trial Balance"]
    ReportsHub --> RepSupplierBatch["SCR-33: Supplier Batch"]
    ReportsHub --> RepInvAudit["SCR-34: Investor Report"]
    ReportsHub --> RepPartyStmt["SCR-35: Party Statement"]
    ReportsHub --> RepBatchAudit["SCR-36: Batch Audit"]
    
    Dashboard --> Settings["SCR-37: Settings Screen"]
    Settings --> BusinessSettings["SCR-38: Business Settings"]
    Settings --> Staff["SCR-39: Staff Management"]
    Settings --> Profile["SCR-40: User Profile"]
```

