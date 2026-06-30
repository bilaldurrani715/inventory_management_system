# 🛠️ Inventory Management System - Technical Reference

This document provides a deep-dive into the technical architecture, data flow, and synchronization engine of the application.

---

## 1. System Architecture

The application uses an **Offline-First Hybrid Architecture**. 
-   **Local Storage**: SQLite (via `sqflite`) for all operational data.
-   **Cloud Remote**: Supabase (PostgreSQL) for cross-device persistence and recovery.
-   **Middleware**: Custom `CloudSyncService` that orchestrates data movement between Local and Remote.

### Tech Stack
-   **Frontend**: Flutter (Cross-platform)
-   **Database**: SQLite (Local) + Supabase (Remote)
-   **Auth**: Custom password-based encryption + Supabase Auth for cloud bucket access.
-   **Sync Platform**: REST API (via `supabase_flutter`)

---

## 2. The Cloud Sync Engine (A to Z)

The most critical part of the system is the synchronization logic, which allows multiple devices to work on the same data without conflicts.

### UUID Discovery Mapping
Unlike traditional systems that rely on Auto-Increment IDs (which vary between devices), this app uses **UUIDs (Universally Unique Identifiers)** as the Source of Truth.
1.  Every row has a `id` (Local Row ID) and a `uuid` (Global ID).
2.  When syncing, the app looks at the `uuid`.
3.  If it finds a record in the cloud with the same `uuid` but a DIFFERENT `id` (e.g., from another phone), it automatically "heals" the relationship by mapping the cloud UUID back to the local `id`.

### Sync Flags (The `$_syncColumns` pattern)
Every syncable table contains:
-   `uuid`: The global constant ID.
-   `is_synced`: `0` if modified locally, `1` if confirmed by the cloud.
-   `updated_at`: The last modification timestamp used for conflict resolution (Last-Write-Wins).
-   `is_deleted`: Soft-delete flag (records are never truly removed from the database to maintain audit trails).

---

## 3. Core Logic (Services & DAOs)

### Transaction Orchestration (`TransactionService`)
Complex business logic is grouped in **Services**. For example, saving a single sale involves:
1.  Validating stock availability across batches.
2.  Inserting the `transactions` header.
3.  Deducting stock from `stock_batches` and updating the `products` cache.
4.  Handling `transaction_charges` (Freight/Labour).
5.  Creating accounting entries (Journal Lines/Ledger).
6.  Updating `party_balance`.

### Data Access Objects (DAOs)
DAOs provide a clean API for database operations.
-   **`PartyDao`**: Handles Khata logic, including debt aging and settlement.
-   **`ProductDao`**: Optimized queries for stock aggregation across multiple batches using sub-queries.
-   **`DashboardDao`**: Complex aggregations for real-time charts (Sales/Purchases/Cash-flow).

---

## 4. State Management

The app uses a hybrid approach:
-   **Stateless/Stateful Widgets**: Used for simple UI state.
-   **Provider**: Used for global or module-specific state (e.g., `ExpenseProvider`).
-   **ValueListenable**: Used in `CloudSyncService` to provide real-time status updates (Syncing %, Error messages) to the Sidebar without rebuilding the entire UI.

---

## 5. Security & Persistence

### Startup Protection
The app prevents unauthorized access by checking for a `password` in `app_settings` before showing any business data.
-   **Local PIN**: Highly secured on mobile devices using hardware-backed storage.
-   **Encryption**: Sensitive keys are never saved in plain text.

### Database Recovery
Restore flow uses a "Force Override" strategy:
1.  Authenticated Supabase connection brings down all tables.
2.  Local database is wiped and reconstructed from cloud JSON.
3.  Relationships are re-linked using the UUID Mapping described in Section 2.

---

## 6. Troubleshooting & Common Sync Errors

### PGRST204: Missing Column
-   **Cause**: The cloud schema in Supabase is outdated.
-   **Fix**: Run the latest `supabase_schema.sql` in the Supabase SQL Editor.

### Auth Loop / Restore Failed
-   **Cause**: Unstable internet during the initial handshake.
-   **Fix**: The app now includes retry logic. Ensure you have a stable 3G/4G/WiFi connection during the "Restore" process.

### Silent Sync Failure (is_synced = 0)
-   **Check**: Open the debug console. The app now logs the exact table and row that failed to upload.
-   **Common Reason**: A null value in a column that Supabase expects to be "NOT NULL".
