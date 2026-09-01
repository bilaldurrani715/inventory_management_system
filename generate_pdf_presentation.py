import os
import subprocess
import shutil

html_content = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>Inventory & Financial Management System - Client Presentation</title>
<style>
  @import url('https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@300;400;500;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap');

  @page {
    size: A4 portrait;
    margin: 12mm 14mm 14mm 14mm;
    @bottom-right {
      content: counter(page);
    }
  }

  * {
    box-sizing: border-box;
    -webkit-print-color-adjust: exact !important;
    print-color-adjust: exact !important;
  }

  body {
    font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
    color: #1e293b;
    background: #ffffff;
    line-height: 1.5;
    font-size: 11pt;
    margin: 0;
    padding: 0;
  }

  .page-break {
    page-break-before: always;
  }

  .no-break {
    page-break-inside: avoid;
  }

  /* COVER PAGE */
  .cover-page {
    min-height: 250mm;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
    padding: 20mm 10mm 10mm 10mm;
    background: radial-gradient(circle at top right, #eff6ff 0%, #ffffff 60%);
    border: 1px solid #e2e8f0;
    border-radius: 16px;
    position: relative;
    overflow: hidden;
  }

  .cover-page::before {
    content: "";
    position: absolute;
    top: 0;
    left: 0;
    right: 0;
    height: 8px;
    background: linear-gradient(90deg, #1152d4, #2563eb, #3b82f6, #60a5fa);
  }

  .badge-enterprise {
    display: inline-block;
    background: #dbeafe;
    color: #1e40af;
    font-size: 9pt;
    font-weight: 700;
    text-transform: uppercase;
    letter-spacing: 1.5px;
    padding: 6px 14px;
    border-radius: 50px;
    margin-bottom: 20px;
    border: 1px solid #bfdbfe;
  }

  .cover-title {
    font-size: 28pt;
    font-weight: 800;
    color: #0f172a;
    line-height: 1.15;
    margin: 0 0 12px 0;
    letter-spacing: -0.5px;
  }

  .cover-title span {
    color: #1152d4;
  }

  .cover-subtitle {
    font-size: 13pt;
    color: #475569;
    font-weight: 400;
    max-width: 90%;
    margin-bottom: 30px;
    line-height: 1.5;
  }

  .cover-highlights {
    display: grid;
    grid-template-columns: repeat(2, 1fr);
    gap: 14px;
    margin: 25px 0;
  }

  .highlight-card {
    background: #f8fafc;
    border: 1px solid #e2e8f0;
    padding: 14px 18px;
    border-radius: 12px;
  }

  .highlight-card h4 {
    margin: 0 0 4px 0;
    color: #0f172a;
    font-size: 11pt;
    font-weight: 700;
    display: flex;
    align-items: center;
    gap: 8px;
  }

  .highlight-card p {
    margin: 0;
    font-size: 9pt;
    color: #64748b;
    line-height: 1.4;
  }

  .cover-meta {
    border-top: 1px solid #e2e8f0;
    padding-top: 18px;
    display: flex;
    justify-content: space-between;
    font-size: 9.5pt;
    color: #64748b;
  }

  .cover-meta strong {
    color: #0f172a;
  }

  /* HEADINGS */
  .section-header {
    display: flex;
    align-items: center;
    gap: 12px;
    border-bottom: 2px solid #e2e8f0;
    padding-bottom: 8px;
    margin-top: 24px;
    margin-bottom: 16px;
  }

  .section-number {
    background: #1152d4;
    color: #ffffff;
    font-weight: 800;
    font-size: 10pt;
    width: 28px;
    height: 28px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 8px;
  }

  h2 {
    font-size: 16pt;
    font-weight: 800;
    color: #0f172a;
    margin: 0;
    letter-spacing: -0.3px;
  }

  h3 {
    font-size: 12pt;
    font-weight: 700;
    color: #1e293b;
    margin: 14px 0 8px 0;
  }

  p {
    margin: 0 0 10px 0;
    font-size: 9.8pt;
    color: #334155;
    line-height: 1.5;
  }

  /* GRID CARDS */
  .grid-2 {
    display: grid;
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
    margin-bottom: 12px;
  }

  .grid-3 {
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    gap: 10px;
    margin-bottom: 12px;
  }

  .card {
    background: #ffffff;
    border: 1px solid #e2e8f0;
    border-radius: 10px;
    padding: 12px 14px;
    box-shadow: 0 1px 3px rgba(0,0,0,0.02);
  }

  .card.accent {
    background: #f8fafc;
    border-left: 4px solid #1152d4;
  }

  .card-title {
    font-size: 10.5pt;
    font-weight: 700;
    color: #0f172a;
    margin-bottom: 6px;
    display: flex;
    align-items: center;
    justify-content: space-between;
  }

  .card-pill {
    background: #e0e7ff;
    color: #3730a3;
    font-size: 7.5pt;
    font-weight: 700;
    padding: 2px 8px;
    border-radius: 12px;
    text-transform: uppercase;
  }

  .card-list {
    margin: 0;
    padding-left: 16px;
    font-size: 9pt;
    color: #475569;
  }

  .card-list li {
    margin-bottom: 4px;
    line-height: 1.35;
  }

  /* TABLES */
  table {
    width: 100%;
    border-collapse: collapse;
    margin: 12px 0 16px 0;
    font-size: 9pt;
  }

  th {
    background: #0f172a;
    color: #ffffff;
    text-align: left;
    padding: 8px 10px;
    font-weight: 600;
    font-size: 8.5pt;
    letter-spacing: 0.5px;
    text-transform: uppercase;
  }

  th:first-child {
    border-top-left-radius: 6px;
  }

  th:last-child {
    border-top-right-radius: 6px;
  }

  td {
    padding: 8px 10px;
    border-bottom: 1px solid #e2e8f0;
    color: #334155;
    vertical-align: top;
  }

  tr:nth-child(even) td {
    background: #f8fafc;
  }

  /* CALLOUT BOX */
  .callout {
    background: #eff6ff;
    border: 1px solid #bfdbfe;
    border-left: 4px solid #2563eb;
    padding: 12px 14px;
    border-radius: 8px;
    margin: 12px 0;
    font-size: 9.2pt;
    color: #1e40af;
  }

  .callout strong {
    color: #1e3a8a;
  }

  .callout-success {
    background: #f0fdf4;
    border: 1px solid #bbf7d0;
    border-left: 4px solid #16a34a;
    color: #166534;
  }

  .badge-tag {
    display: inline-block;
    font-size: 7.5pt;
    font-weight: 600;
    padding: 2px 7px;
    border-radius: 4px;
    margin-right: 4px;
    background: #f1f5f9;
    color: #475569;
    border: 1px solid #e2e8f0;
  }

  .badge-tag.blue { background: #dbeafe; color: #1e40af; border-color: #bfdbfe; }
  .badge-tag.green { background: #dcfce7; color: #166534; border-color: #bbf7d0; }
  .badge-tag.amber { background: #fef3c7; color: #92400e; border-color: #fde68a; }
  .badge-tag.purple { background: #f3e8ff; color: #6b21a8; border-color: #e9d5ff; }

  .flow-diagram {
    display: flex;
    align-items: center;
    justify-content: space-between;
    background: #f8fafc;
    border: 1px solid #e2e8f0;
    border-radius: 10px;
    padding: 14px;
    margin: 12px 0;
    gap: 8px;
  }

  .flow-step {
    flex: 1;
    text-align: center;
    background: #ffffff;
    border: 1px solid #cbd5e1;
    border-radius: 8px;
    padding: 8px 6px;
    font-size: 8.5pt;
    font-weight: 600;
    color: #0f172a;
  }

  .flow-step span {
    display: block;
    font-size: 7.5pt;
    color: #64748b;
    font-weight: normal;
    margin-top: 2px;
  }

  .flow-arrow {
    color: #94a3b8;
    font-weight: bold;
    font-size: 12pt;
  }

  .footer-banner {
    margin-top: 20px;
    padding-top: 10px;
    border-top: 1px solid #e2e8f0;
    display: flex;
    justify-content: space-between;
    font-size: 8pt;
    color: #94a3b8;
  }
</style>
</head>
<body>

<!-- PAGE 1: COVER PAGE -->
<div class="cover-page">
  <div>
    <div class="badge-enterprise">Enterprise Software Solution</div>
    <h1 class="cover-title">Inventory & Financial<br><span>Management System</span></h1>
    <div class="cover-subtitle">
      A High-Performance, Offline-First, Cloud-Synchronized ERP Solution Engineered for Wholesalers, Retailers, Distributors & Multi-Branch Enterprises.
    </div>

    <div class="cover-highlights">
      <div class="highlight-card">
        <h4>⚡ 100% Offline-First Billing</h4>
        <p>Zero downtime. Process high-velocity counter sales and invoices even during complete internet blackouts.</p>
      </div>
      <div class="highlight-card">
        <h4>☁️ Instant Cloud Synchronization</h4>
        <p>Bidirectional live sync with Supabase PostgreSQL cloud backend when connectivity restores.</p>
      </div>
      <div class="highlight-card">
        <h4>📦 Batch & Expiry Precision</h4>
        <p>Complete batch-level lifecycle tracking, expiry monitoring, audit movement logs, and stock valuation.</p>
      </div>
      <div class="highlight-card">
        <h4>📊 Double-Entry Financial Clarity</h4>
        <p>Automated party ledgers, multi-bank accounts, cash register, daily expenses, trial balance & P&L statements.</p>
      </div>
    </div>
  </div>

  <div>
    <div class="callout callout-success no-break">
      <strong>Client Ready Presentation Document:</strong> This comprehensive technical and functional brief details all system modules, operational workflows, business advantages, hardware compatibility, and deployment milestones.
    </div>

    <div class="cover-meta">
      <div><strong>Document:</strong> Client Presentation & Functional Guide</div>
      <div><strong>Platform:</strong> Windows Desktop, Android & iOS</div>
      <div><strong>Version:</strong> v1.0.0 (Build 31 Hardened Schema)</div>
      <div><strong>Status:</strong> Production Ready</div>
    </div>
  </div>
</div>

<div class="page-break"></div>

<!-- PAGE 2: EXECUTIVE SUMMARY & ARCHITECTURE -->
<div class="section-header">
  <div class="section-number">01</div>
  <h2>Executive Summary & System Architecture</h2>
</div>

<p>
  The <strong>Inventory Management System (IMS)</strong> is an enterprise-grade ERP and POS platform designed to eliminate revenue leaks, streamline multi-tiered billing, enforce strict stock control, and deliver real-time financial reporting for modern trading operations.
</p>

<h3>Core Engineering Architecture</h3>
<p>
  Built on a hardened <strong>Hybrid Architecture</strong> combining local high-speed embedded database storage with robust cloud synchronization.
</p>

<div class="grid-2 no-break">
  <div class="card accent">
    <div class="card-title">
      🖥️ High-Performance Local Engine
      <span class="card-pill">Zero Latency</span>
    </div>
    <ul class="card-list">
      <li><strong>Embedded SQLite:</strong> Native speed database (v31 schema) executing queries in under 5ms.</li>
      <li><strong>100% Offline Continuity:</strong> Store billing, inventory updates, and cash logging continue uninterrupted without internet.</li>
      <li><strong>Hardware Security:</strong> Secure PIN storage backed by OS keystore and Biometric authentication.</li>
    </ul>
  </div>

  <div class="card accent">
    <div class="card-title">
      ☁️ Cloud Replication & Multi-Device
      <span class="card-pill">Supabase Backend</span>
    </div>
    <ul class="card-list">
      <li><strong>Real-time Auto-Sync:</strong> Auto-triggers whenever network connection is detected or scheduled hourly via WorkManager.</li>
      <li><strong>Conflict Resolution:</strong> UUID-based primary keys and soft-delete architecture (<code>is_deleted</code>) ensure zero data collisions.</li>
      <li><strong>Multi-Branch Ready:</strong> Centralized administration with secure multi-terminal data aggregation.</li>
    </ul>
  </div>
</div>

<div class="flow-diagram no-break">
  <div class="flow-step">
    Local POS / Billing
    <span>High-Speed SQLite</span>
  </div>
  <div class="flow-arrow">➔</div>
  <div class="flow-step">
    Encrypted Change Queue
    <span>Delta Sync (is_synced=0)</span>
  </div>
  <div class="flow-arrow">➔</div>
  <div class="flow-step">
    Background Sync Service
    <span>WorkManager / Auto-Connect</span>
  </div>
  <div class="flow-arrow">➔</div>
  <div class="flow-step">
    Supabase Cloud DB
    <span>PostgreSQL + Realtime</span>
  </div>
</div>

<h3>Target Business Verticals</h3>
<div class="grid-3 no-break">
  <div class="card">
    <div class="card-title">Wholesale & FMCG</div>
    <p style="font-size: 8.5pt; color: #64748b; margin: 0;">Bulk quantity discounts, party credit ledgers, multi-unit conversions (cartons, packs, pcs), and delivery dispatch.</p>
  </div>
  <div class="card">
    <div class="card-title">Retail & Supermarkets</div>
    <p style="font-size: 8.5pt; color: #64748b; margin: 0;">High-speed barcode checkout, thermal 58/80mm receipts, direct counter sales, and cash drawer management.</p>
  </div>
  <div class="card">
    <div class="card-title">Pharma & Auto Parts</div>
    <p style="font-size: 8.5pt; color: #64748b; margin: 0;">Batch tracking, expiry dates, supplier linkages, item-level warranties, and custom technical specification fields.</p>
  </div>
</div>

<div class="page-break"></div>

<!-- PAGE 3: SALES, POS & BILLING ENGINE -->
<div class="section-header">
  <div class="section-number">02</div>
  <h2>Sales, Point of Sale (POS) & Billing Operations</h2>
</div>

<p>
  The transaction engine is built for maximum cashier efficiency, supporting multiple billing workflows from rapid counter checkout to long-term reserved orders and formal quotations.
</p>

<div class="grid-2 no-break">
  <div class="card">
    <div class="card-title">
      🛒 Direct Counter Sales (POS)
      <span class="badge-tag blue">Fast Checkout</span>
    </div>
    <ul class="card-list">
      <li>Rapid search by barcode scan, item SKU, or keyword.</li>
      <li>Instant cash receipt generation with automated change calculation.</li>
      <li>Direct deduction from stock batches with real-time stock warning.</li>
      <li>Automatic recording into the daily Cash Register.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">
      📋 Wholesale & Party Invoicing
      <span class="badge-tag green">Credit & Cash</span>
    </div>
    <ul class="card-list">
      <li>Customer balance lookups (Previous balance, Current total, Net payable).</li>
      <li>Line-item discounts (% or flat amount) and customizable tax/shipping charges.</li>
      <li>Multi-unit selection (PCS, KG, Box, Cartons, Bundles).</li>
      <li>Support for both Walk-In buyers and registered ledger accounts.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">
      📑 Quotations & Price Estimates
      <span class="badge-tag amber">Pro-Forma</span>
    </div>
    <ul class="card-list">
      <li>Generate formal PDF price quotations with validity periods.</li>
      <li>Print or share estimates via WhatsApp/SMS to customers.</li>
      <li><strong>One-Click Conversion:</strong> Instantly convert accepted quotations into confirmed sales invoices without retyping.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">
      📦 Reserved Sales / Layaway Orders
      <span class="badge-tag purple">Advance Orders</span>
    </div>
    <ul class="card-list">
      <li>Book products for clients with partial/advance payments.</li>
      <li>Locks inventory to prevent accidental double-selling.</li>
      <li>Track pending balances and fulfillment status until final delivery.</li>
      <li>Dedicated dashboard for active and completed reserved orders.</li>
    </ul>
  </div>
</div>

<h3>Transaction Modifiability & Audit Trail</h3>
<div class="card accent no-break">
  <div class="card-title">🔄 Full Reversal & Edit Engine with Ledger Integrity</div>
  <p style="font-size: 9pt; color: #475569; margin-bottom: 6px;">
    Unlike rigid POS tools, this system allows authorized administrators to edit or return transactions while preserving complete accounting correctness:
  </p>
  <div class="grid-3" style="margin-bottom: 0;">
    <div style="font-size: 8.5pt; color: #334155;">
      <strong>1. Inventory Auto-Restock:</strong> Returns and edits instantly restore or adjust original batch quantities.
    </div>
    <div style="font-size: 8.5pt; color: #334155;">
      <strong>2. Ledger Recalculation:</strong> Customer/Supplier balances automatically recalculate without manual journal entries.
    </div>
    <div style="font-size: 8.5pt; color: #334155;">
      <strong>3. Cash/Bank Reversal:</strong> Reverts cash entries and payment records to prevent financial discrepancies.
    </div>
  </div>
</div>

<div class="page-break"></div>

<!-- PAGE 4: INVENTORY & BATCH CONTROL -->
<div class="section-header">
  <div class="section-number">03</div>
  <h2>Intelligent Inventory & Batch Control</h2>
</div>

<p>
  Precision inventory management prevents dead stock, controls shrinkage, and ensures accurate margin tracking across complex multi-batch goods.
</p>

<div class="grid-2 no-break">
  <div class="card">
    <div class="card-title">📦 Multi-Batch Tracking & Expiry</div>
    <ul class="card-list">
      <li><strong>Batch Identifiers:</strong> Track unique batch numbers per product purchase.</li>
      <li><strong>Cost Segregation:</strong> Distinct purchase rates per batch ensure accurate profit margin calculations under fluctuating market prices.</li>
      <li><strong>Expiry Monitoring:</strong> Proactive alerts for near-expiry and expired stock batches.</li>
      <li><strong>Supplier Linkage:</strong> Trace every batch back to its original supplier for warranty/returns.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">🏭 Manufactured Goods & Assembly</div>
    <ul class="card-list">
      <li><strong>Manufacturing Flag:</strong> Designate items as purchased or manufactured.</li>
      <li><strong>Raw Material Consumption:</strong> Track components utilized in finished goods.</li>
      <li><strong>Unit Conversions:</strong> Define base units (e.g., 1 Box = 24 PCS) with automatic fractional calculation.</li>
      <li><strong>Custom Product Fields:</strong> Configurable parameters (Model, Engine #, Color, Size, Serial No).</li>
    </ul>
  </div>
</div>

<h3>Batch Movement & Audit Log</h3>
<table class="no-break">
  <thead>
    <tr>
      <th>Feature</th>
      <th>Operational Capability</th>
      <th>Business Impact</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Low Stock Alerts</strong></td>
      <td>User-defined threshold triggers visual warning when items drop below minimum buffer.</td>
      <td>Prevents stockouts and lost customer sales opportunities.</td>
    </tr>
    <tr>
      <td><strong>Batch Audit Screen</strong></td>
      <td>Audit trail showing every batch creation, sale deduction, return addition, and adjustment.</td>
      <td>Eliminates unexplained shrinkage and employee theft.</td>
    </tr>
    <tr>
      <td><strong>Stock Valuation</strong></td>
      <td>Real-time computation of total inventory asset value based on live batch purchase costs.</td>
      <td>Instant, accurate balance sheet asset numbers for owners.</td>
    </tr>
    <tr>
      <td><strong>Damage & Adjustments</strong></td>
      <td>Formal logging of broken, expired, or adjusted items with dedicated reason tags.</td>
      <td>Maintains exact physical-to-digital inventory match.</td>
    </tr>
  </tbody>
</table>

<div class="page-break"></div>

<!-- PAGE 5: PARTY LEDGERS, CASH & BANKING -->
<div class="section-header">
  <div class="section-number">04</div>
  <h2>Party Ledgers, Cash Book & Banking Engine</h2>
</div>

<p>
  Integrated double-entry accounting ensures complete financial visibility across receivables, payables, liquid cash, bank accounts, and external investor capital.
</p>

<div class="grid-2 no-break">
  <div class="card">
    <div class="card-title">👥 Customer & Supplier Ledgers</div>
    <ul class="card-list">
      <li><strong>Automated Running Balance:</strong> Real-time Debit/Credit ledger for every trade counterparty.</li>
      <li><strong>Phonebook Contact Sync:</strong> Import contacts directly into customer/supplier directory.</li>
      <li><strong>WhatsApp & SMS Sharing:</strong> Send instant digital invoices and ledger balance statements.</li>
      <li><strong>Party Outstanding Aging:</strong> Track overdue recoveries with aging bracket reports.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">💵 Daily Cash Book Register</div>
    <ul class="card-list">
      <li><strong>Opening / Closing Cash:</strong> Daily cash drawer reconciliation and variance checking.</li>
      <li><strong>Categorized Inflows & Outflows:</strong> Direct counter cash, customer payments, supplier payouts, and expenses.</li>
      <li><strong>Audit Verification:</strong> Prevents missing cash with timestamped entry logs.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">🏦 Multi-Bank Account Management</div>
    <ul class="card-list">
      <li><strong>Multiple Bank Accounts:</strong> Maintain separate balances for commercial banks (HBL, Meezan, etc.).</li>
      <li><strong>Bank Transfers & Deposits:</strong> Record inter-bank fund transfers and customer direct deposits.</li>
      <li><strong>Cheque Tracking:</strong> Monitor cheque issue dates, clearance status, and reversals.</li>
    </ul>
  </div>

  <div class="card">
    <div class="card-title">🤝 Investor & Capital Management</div>
    <ul class="card-list">
      <li><strong>Capital Accounts:</strong> Track equity infusions by business partners or silent investors.</li>
      <li><strong>Profit Distribution:</strong> Automated calculation and disbursement of profit-sharing dividends.</li>
      <li><strong>Investor Statements:</strong> Detailed statement of capital additions, withdrawals, and payouts.</li>
    </ul>
  </div>
</div>

<div class="callout no-break">
  <strong>Complete Accounting Integrity:</strong> Every sale, purchase, expense, and bank transfer updates the underlying ledger automatically. Business owners do not need to hire specialized accountants for daily entries.
</div>

<div class="page-break"></div>

<!-- PAGE 6: REPORTING & DOCUMENT PRINTING -->
<div class="section-header">
  <div class="section-number">05</div>
  <h2>Executive Reports & Professional Printing</h2>
</div>

<p>
  Empower executive decision-making with high-impact visual dashboards, standard accounting statements, and versatile multi-format receipt/invoice printing.
</p>

<div class="grid-2 no-break">
  <div class="card accent">
    <div class="card-title">📊 Executive Financial Reports</div>
    <ul class="card-list">
      <li><strong>Profit & Loss (P&L):</strong> Real-time calculation of Gross Profit, Operating Expenses, and Net Margins.</li>
      <li><strong>Trial Balance:</strong> Double-entry debit/credit reconciliation verifying mathematical accounting equilibrium.</li>
      <li><strong>Sales vs Purchase Analytics:</strong> Visual trend charts comparing revenue growth against inventory expenditure.</li>
      <li><strong>Cash Flow Statement:</strong> Total cash movements over selectable daily, weekly, or monthly periods.</li>
      <li><strong>Party Outstanding Report:</strong> Prioritized recovery list of clients with credit balances.</li>
    </ul>
  </div>

  <div class="card accent">
    <div class="card-title">🖨️ Universal Printing Engine</div>
    <ul class="card-list">
      <li><strong>Thermal POS Receipts:</strong> Optimized for standard 58mm and 80mm ESC/POS receipt printers.</li>
      <li><strong>A4 & Letter Formal Invoices:</strong> Crisp corporate invoice layouts with business logo, QR verification, and custom terms.</li>
      <li><strong>Multiple Template Designs:</strong> Standard, Modern Minimal, Classic Grid (Khanbaz), and Pharma Distributor formats.</li>
      <li><strong>Bilingual English & Urdu:</strong> Native Nastaliq Urdu rendering for local market convenience.</li>
    </ul>
  </div>
</div>

<h3>Multi-Staff Governance & Security Controls</h3>
<table class="no-break">
  <thead>
    <tr>
      <th>Security Tier</th>
      <th>Key Features & Permissions</th>
      <th>Access Level</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Administrator</strong></td>
      <td>Full access to Profit & Loss, Business Settings, Staff creation, Database reset, and Cloud Sync.</td>
      <td><span class="badge-tag purple">Full Access</span></td>
    </tr>
    <tr>
      <td><strong>Manager</strong></td>
      <td>Manage transactions, inventory batches, approve returns, manage party ledgers and view operational reports.</td>
      <td><span class="badge-tag blue">Operational</span></td>
    </tr>
    <tr>
      <td><strong>Cashier / Salesman</strong></td>
      <td>High-speed billing and receipt generation. Purchase costs and net business profit are hidden.</td>
      <td><span class="badge-tag green">Counter Billing</span></td>
    </tr>
    <tr>
      <td><strong>Secret PIN Protection</strong></td>
      <td>Optional master password requirement before revealing profit figures on the executive dashboard.</td>
      <td><span class="badge-tag amber">Privacy Guard</span></td>
    </tr>
  </tbody>
</table>

<div class="page-break"></div>

<!-- PAGE 7: CLIENT VALUE & DEPLOYMENT ROADMAP -->
<div class="section-header">
  <div class="section-number">06</div>
  <h2>Business Benefits & Implementation Roadmap</h2>
</div>

<h3>Measurable Return on Investment (ROI)</h3>
<div class="grid-2 no-break">
  <div class="card">
    <div class="card-title">⏱️ 75% Faster Counter Checkout</div>
    <p style="font-size: 8.8pt; color: #475569; margin: 0;">Barcode scanning, item shortcuts, and instant party ledger balance lookups drastically reduce customer queue times.</p>
  </div>
  <div class="card">
    <div class="card-title">🛡️ Zero Inventory Leakage</div>
    <p style="font-size: 8.8pt; color: #475569; margin: 0;">Multi-batch audit trails and staff role permissions prevent unauthorized stock write-offs and theft.</p>
  </div>
  <div class="card">
    <div class="card-title">📈 Accelerated Cash Recoveries</div>
    <p style="font-size: 8.8pt; color: #475569; margin: 0;">Automated party balance aging and WhatsApp statement sharing speed up customer receivables collection.</p>
  </div>
  <div class="card">
    <div class="card-title">🌐 100% Reliability Guarantee</div>
    <p style="font-size: 8.8pt; color: #475569; margin: 0;">Local database operation ensures zero store downtime during internet disruptions or cloud maintenance.</p>
  </div>
</div>

<h3>Hardware Compatibility Matrix</h3>
<div class="grid-3 no-break">
  <div class="card">
    <div class="card-title">🖨️ POS Printers</div>
    <p style="font-size: 8.2pt; color: #64748b; margin: 0;">Thermal 58mm / 80mm (USB, Bluetooth, Ethernet) & standard Laser/Inkjet A4 printers.</p>
  </div>
  <div class="card">
    <div class="card-title">📟 Barcode Scanners</div>
    <p style="font-size: 8.2pt; color: #64748b; margin: 0;">1D & 2D Handheld/Omnidirectional USB and Bluetooth barcode scanners.</p>
  </div>
  <div class="card">
    <div class="card-title">💻 Multi-Device Hardware</div>
    <p style="font-size: 8.2pt; color: #64748b; margin: 0;">Windows 10/11 Desktop PCs, Laptops, Android POS tablets, and mobile smartphones.</p>
  </div>
</div>

<h3>4-Phase Deployment Roadmap</h3>
<table class="no-break">
  <thead>
    <tr>
      <th>Phase</th>
      <th>Key Deliverables</th>
      <th>Estimated Timeline</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Phase 1: Setup & Configuration</strong></td>
      <td>App installation, Cloud database provisioning, Business profile & invoice template customization.</td>
      <td>Day 1 - 2</td>
    </tr>
    <tr>
      <td><strong>Phase 2: Master Data Migration</strong></td>
      <td>Importing existing product catalog, batch stock opening counts, customer/supplier ledgers, and bank balances.</td>
      <td>Day 3 - 4</td>
    </tr>
    <tr>
      <td><strong>Phase 3: Hardware & Staff Training</strong></td>
      <td>Connecting thermal printers & scanners; hands-on staff training for cashiers, managers, and admins.</td>
      <td>Day 5</td>
    </tr>
    <tr>
      <td><strong>Phase 4: Go-Live & Parallel Run</strong></td>
      <td>Store go-live with full billing operations, cloud sync monitoring, and executive sign-off.</td>
      <td>Day 6 onwards</td>
    </tr>
  </tbody>
</table>

<div class="footer-banner no-break">
  <div><strong>Prepared for Client Review</strong> | Inventory & Financial Management System</div>
  <div>Confidential & Proprietary</div>
</div>

</body>
</html>
"""

html_path = r"d:\RND projects\StudioProjects\inventory_management_system\client_presentation.html"
pdf_path = r"d:\RND projects\StudioProjects\inventory_management_system\Inventory_Management_System_Client_Presentation.pdf"
artifact_pdf_path = r"C:\Users\durrani\.gemini\antigravity-ide\brain\9161b4bd-1755-4883-b42b-0dc07d95cdc8\Inventory_Management_System_Client_Presentation.pdf"

with open(html_path, "w", encoding="utf-8") as f:
    f.write(html_content)

print("HTML written successfully.")

chrome_path = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
if not os.path.exists(chrome_path):
    chrome_path = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"

cmd = [
    chrome_path,
    "--headless",
    "--disable-gpu",
    "--no-pdf-header-footer",
    f"--print-to-pdf={pdf_path}",
    html_path
]

print("Executing:", " ".join(cmd))
res = subprocess.run(cmd, capture_output=True, text=True)
print("Output:", res.stdout, res.stderr)

if os.path.exists(pdf_path):
    size = os.path.getsize(pdf_path)
    print(f"PDF generated successfully: {pdf_path} ({size} bytes)")
    os.makedirs(os.path.dirname(artifact_pdf_path), exist_ok=True)
    shutil.copy(pdf_path, artifact_pdf_path)
    print(f"Copied to artifact directory: {artifact_pdf_path}")
else:
    print("PDF generation failed.")
