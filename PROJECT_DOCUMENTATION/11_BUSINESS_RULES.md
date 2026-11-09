# 11. Business Rules, Calculation Formulas & Status Transitions

This document provides a mathematical and logical specification of all business rules, pricing formulas, stock movement algorithms, accounting constraints, and entity lifecycle transitions implemented across the software.

---

## 1. Inventory & Cost Rate Resolution Rules

### 1.1. Multi-Tier Cost Rate Resolution Algorithm
When an item is sold, the system must determine the accurate unit Cost of Goods Sold (COGS) to calculate inventory value reduction, gross trading margins, and investor profit splits.

Implemented in `lib/services/transaction_service.dart: _resolveItemCostRate(txn, productId, batchId)`:

```mermaid
flowchart TD
    Start["Item Sold (productId, batchId)"] --> CheckBatch{"Is batchId provided<br>& purchase_rate > 0?"}
    CheckBatch -- Yes --> UseBatchRate["Use batch purchase_rate"]
    CheckBatch -- No --> CheckProductCost{"Is products.cost_price > 0?"}
    
    CheckProductCost -- Yes --> UseProductCost["Use products.cost_price"]
    CheckProductCost -- No --> CheckLatestBatch{"Does product have an earlier<br>batch with purchase_rate > 0?"}
    
    CheckLatestBatch -- Yes --> UseLatestBatch["Use latest batch purchase_rate"]
    CheckLatestBatch -- No --> CheckLatestBill{"Does product appear in historic<br>purchase transaction_items?"}
    
    CheckLatestBill -- Yes --> UseLatestBill["Use latest purchase price"]
    CheckLatestBill -- No --> FallbackZero["Fallback: Cost Rate = 0.0<br>(Warning logged)"]
```

### 1.2. Stock Deduction & Multi-Batch Depletion
- **Purchase Inflow**: Creates a new row in `stock_batches` with `initial_qty = Qty`, `remaining_qty = Qty`, and `purchase_rate = Rate`. Increments `products.stock = products.stock + Qty`.
- **Sale Outflow**: Deducts units directly from the selected batch:
  $$\text{remaining\_qty}_{\text{new}} = \text{ROUND}(\text{remaining\_qty}_{\text{old}} - \text{QtySold}, 4)$$
  Deducts from cached total:
  $$\text{products.stock}_{\text{new}} = \text{ROUND}(\text{products.stock}_{\text{old}} - \text{QtySold}, 4)$$
- **Return Inflow**: Restores returned quantities back into the latest active batch for that product:
  $$\text{remaining\_qty}_{\text{new}} = \text{ROUND}(\text{remaining\_qty}_{\text{old}} + \text{QtyReturned}, 4)$$

### 1.3. Bill of Materials (BOM) Raw Material Consumption Rule
- If product $P$ is marked as a manufactured assembly, it maintains component records in `product_materials`:
  $$\text{Material Consumed} = \text{QtySold} \times \text{product\_materials.quantity}$$
- Upon sale of $P$, the system iterates through all constituent raw materials and automatically deducts the calculated units from their respective inventory batches in `stock_batches`.
- Upon sale cancellation or return, `restoreMaterialsOnSaleReversal()` automatically replenishes the consumed raw material inventory.

---

## 2. Invoicing, Pricing & Charge Calculations

### 2.1. Line Item Calculations
For any line item $i$:
$$\text{Effective Price}_i = \begin{cases} \text{Price}_i \times \left(1.0 - \frac{\text{DiscountPercent}_i}{100.0}\right), & \text{if DiscountPercent}_i > 0 \\ \text{Price}_i, & \text{otherwise} \end{cases}$$

$$\text{Line Total}_i = \text{ROUND}(\text{Quantity}_i \times \text{Effective Price}_i, 4)$$

### 2.2. Master Bill Summary Formulas
$$\text{Items Subtotal} = \sum_{i=1}^{n} \text{Line Total}_i$$

$$\text{Charges Total} = \text{Transport} + \text{Labour} + \text{Other}$$

$$\text{Grand Total} = \text{Items Subtotal} + \text{Charges Total}$$

$$\text{Remaining Unpaid Credit} = \text{Grand Total} - \text{Paid Amount}$$

$$\text{Net Balance Payable} = \text{Previous Balance} + \text{Remaining Unpaid Credit}$$

---

## 3. Khata & Ledger Accounting Rules

### 3.1. Party Balance Update Rule
The running balance in `parties.balance` represents customer debt (receivable) or supplier dues (payable):

- **Customer Sale**:
  $$\text{balance}_{\text{new}} = \text{balance}_{\text{old}} + (\text{Grand Total} - \text{Paid Amount})$$
- **Customer Payment Received**:
  $$\text{balance}_{\text{new}} = \text{balance}_{\text{old}} - \text{Payment Amount}$$
- **Customer Sale Return**:
  $$\text{balance}_{\text{new}} = \text{balance}_{\text{old}} - \text{Return Credit Amount}$$
- **Supplier Purchase**:
  $$\text{balance}_{\text{new}} = \text{balance}_{\text{old}} + (\text{Grand Total} - \text{Paid Amount})$$
- **Supplier Payment Made**:
  $$\text{balance}_{\text{new}} = \text{balance}_{\text{old}} - \text{Payment Amount}$$

### 3.2. Full Ledger Reconciliation Formula
In `PartyDao.reconcileBalance(partyId)`, the system validates that stored balance matches raw transactional history:
$$\text{Reconciled Balance} = \text{Opening Balance} + \sum \text{Invoiced Sales} - \sum \text{Payments Received} - \sum \text{Sales Returns}$$

### 3.3. Debt Aging Classification
In `ReportDao.partyOutstandingTable`:
- **Current (0–30 Days)**: Invoices dated within the last 30 calendar days.
- **Overdue (31–60 Days)**: Invoices dated between 31 and 60 days ago.
- **Non-Performing / Critical (60+ Days)**: Invoices unpaid after 60 days.

---

## 4. Double-Entry Bookkeeping Equilibrium Invariant

Implemented in `lib/services/journal_service.dart`:
$$\left| \sum \text{Debits} - \sum \text{Credits} \right| \le 0.0001$$

The application enforces this strict mathematical invariant prior to persisting any journal entry. Any transaction where total debits do not match total credits causes an immediate runtime exception, triggering an automatic rollback of all associated SQLite operations.

### Standard Accounting Mappings:
| Business Event | Debit Account | Credit Account |
|---|---|---|
| **Cash Sale** | `Cash` (Asset $\uparrow$) | `Sales` (Income $\uparrow$) |
| **Credit Sale** | `Party Accounts Receivable` (Asset $\uparrow$) | `Sales` (Income $\uparrow$) |
| **Cash Purchase** | `Purchases` (Expense $\uparrow$) | `Cash` (Asset $\downarrow$) |
| **Credit Purchase** | `Purchases` (Expense $\uparrow$) | `Party Accounts Payable` (Liability $\uparrow$) |
| **Expense Payment** | `Operating Expenses` (Expense $\uparrow$) | `Cash` / `Bank` (Asset $\downarrow$) |
| **Customer Recovery**| `Cash` / `Bank` (Asset $\uparrow$) | `Party Accounts Receivable` (Asset $\downarrow$) |
| **Supplier Payment** | `Party Accounts Payable` (Liability $\downarrow$) | `Cash` / `Bank` (Asset $\downarrow$) |
| **Account Transfer** | `Destination Bank` (Asset $\uparrow$) | `Source Cash/Bank` (Asset $\downarrow$) |

---

## 5. Specialty Module Calculations

### 5.1. Direct Sales (Brokerage) Margin Formula
For pass-through drop-shipping sales in `direct_sales_dao.dart`:
$$\text{Total Buy} = \sum (\text{Quantity} \times \text{Buy Rate})$$
$$\text{Total Sale} = \sum (\text{Quantity} \times \text{Sale Rate})$$
$$\text{Brokerage Profit / Margin} = \text{Total Sale} - \text{Total Buy}$$
- Supplier is credited with $\text{Total Buy}$.
- Customer is debited with $\text{Total Sale}$.
- Warehouse inventory is unaffected.

### 5.2. Investor Profit & Loss Sharing
In `TransactionService._recordInvestorProfitLoss`:
- If an inventory batch is linked to `investor_id`:
  $$\text{Cost} = \text{QtySold} \times \text{stock\_batches.purchase\_rate}$$
  $$\text{Revenue} = \text{QtySold} \times \text{Selling Price}$$
  $$\text{Net Investor Result} = \text{Revenue} - \text{Cost}$$
- If $\text{Net Investor Result} > 0$: Records `PROFIT` in `investor_transactions`, increasing investor capital.
- If $\text{Net Investor Result} < 0$: Records `LOSS` in `investor_transactions`, reducing investor capital.

### 5.3. Personal Loan (Qarza) Accounting
- `GIVE`: Lending funds $\to$ Decreases cash/bank; increases `qarza_persons.balance` (Receivable).
- `RETURN`: Receiving repayment $\to$ Increases cash/bank; decreases `qarza_persons.balance`.
- `TAKE`: Borrowing funds $\to$ Increases cash/bank; increases `qarza_persons.balance` (Payable).
- `REPAY`: Repaying debt $\to$ Decreases cash/bank; decreases `qarza_persons.balance`.

---

## 6. Entity Lifecycle & Status Transitions

### 6.1. Reserved Order Lifecycle
```mermaid
stateDiagram-v2
    [*] --> RESERVED: Invoicing Screen (sale_mode = 'RESERVED')
    note right of RESERVED
      Stock locked in products.reserved_qty
      batch_id IS NULL in transaction_items
    end note

    RESERVED --> PARTIALLY_DELIVERED: Release some line items
    PARTIALLY_DELIVERED --> COMPLETED: Release remaining line items
    RESERVED --> COMPLETED: Release all line items
    note right of COMPLETED
      batch_id allocated in transaction_items
      Stock deducted from stock_batches
      Moved to completed_reserved_sales_screen
    end note

    RESERVED --> CANCELLED_DELETED: Delete reserved order
    CANCELLED_DELETED --> [*]: Stock reservation unlocked
```

### 6.2. User Account Status Lifecycle
```mermaid
stateDiagram-v2
    [*] --> PROVISIONED: Super Admin creates user in Staff Screen
    PROVISIONED --> ACTIVE: User logs in & creates PIN
    ACTIVE --> BLOCKED: Admin toggles is_blocked = 1
    note right of BLOCKED
      Security Watcher detects event
      Session evicted within 10 seconds
    end note
    BLOCKED --> ACTIVE: Admin toggles is_blocked = 0
    ACTIVE --> SOFT_DELETED: Admin clicks Delete User (is_deleted = 1)
    BLOCKED --> SOFT_DELETED: Admin clicks Delete User (is_deleted = 1)
```

---

## 7. Implementation Completeness Audit

| Business Rule | Status | Implementation Details |
|---|---|---|
| **Multi-Tier Cost Rate Resolution** | **Implemented** | Verified in `TransactionService._resolveItemCostRate`. |
| **Batch Inventory Depletion** | **Implemented** | Verified in `TransactionService` and `StockBatchDao`. |
| **BOM Raw Material Deduction** | **Implemented** | Verified in `ProductMaterialsDao.deductMaterialsOnSale`. |
| **Line Item Effective Discount** | **Implemented** | Verified in `transaction_screen.dart` and `transaction_edit_screen.dart`. |
| **Party Balance Khata Update** | **Implemented** | Verified in `PartyDao.updateBalance` and `TransactionService`. |
| **Balanced Double-Entry Journal Posting** | **Implemented** | Verified in `JournalService.post`. |
| **Debt Aging Brackets (30/60 Days)** | **Implemented** | Verified in `ReportDao.partyOutstandingTable`. |
| **Brokerage Margin Calculation** | **Implemented** | Verified in `DirectSalesDao`. |
| **Investor Profit/Loss Split** | **Implemented** | Verified in `TransactionService._recordInvestorProfitLoss`. |
| **Qarza Cash Reconciliation** | **Implemented** | Verified in `QarzaDao.insertTransaction`. |
| **Reserved Order Batch Allocation** | **Implemented** | Verified in `TransactionDao.releaseReservedItem`. |
| **Physical Stock Count Discrepancy Audit**| **Implemented** | Verified in `StockAdjustmentDao.adjustStockCustom`. |
| **Automated FIFO Batch Depletion** | **Partially Implemented** | `StockBatchDao.deductFIFO` exists but is commented out; user currently selects active batch manually or defaults to earliest non-empty batch. |
| **Automatic Tiered Customer Pricing** | **Not Implemented** | A single default `sale_price` is stored per product; custom customer pricing tiers are entered manually during billing. |

