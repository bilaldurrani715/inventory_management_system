# 09. Cloud API, RPC & Realtime Synchronization Documentation

This document provides a comprehensive technical specification of all remote API integrations, Remote Procedure Calls (RPC), PostgreSQL Realtime change streams, and multi-tenant environment configurations powering the cloud synchronization engine.

---

## 1. Multi-Tenant Cloud Environments (`SupabaseConfig`)

The application supports 9 multi-tenant client environments via `SupabaseConfig.currentEnv`. Each environment isolates client database clusters, storage buckets, and auth pools:

| Environment Key | Owner / Tenant Name | Remote Supabase URL |
|---|---|---|
| `defaultEnv` (Active) | Admin / Production | `https://csvurtjvfolyugdnznmw.supabase.co` |
| `ibrahimEnv` | Ibrahim Traders | `https://tdhmnfhtwvzgjmwjqabq.supabase.co` |
| `shahNadirEnv` | Shah Nadir | `https://znlbgetagbzmjlkwmsww.supabase.co` |
| `najidEnv` | Najid Showroom | `https://tzjrfmcdgyxwaprydowt.supabase.co` |
| `greenfieldEnv` | Greenfield Energy | `https://lysycnaotwyofktluorn.supabase.co` |
| `masterAutosBannuEnv` | Master Autos Bannu | `https://joqnmdqevqwbzhdokppk.supabase.co` |
| `khanbazEnv` | Khanbaz Traders | `https://fvmqavihxvcrgoqtuzxj.supabase.co` |
| `sufyanAndBrothersEnv`| Sufyan and Brothers | `https://llhptiiijqvhusyjdvms.supabase.co` |
| `clientTestEnv` | Client Staging / Test | `https://hhmjgeckkcsqqmyudryq.supabase.co` |

---

## 2. Supabase Authentication Endpoints

### 2.1. Email & Password Sign In
- **Method**: `Supabase.instance.client.auth.signInWithPassword()`
- **HTTP Endpoint**: `POST /auth/v1/token?grant_type=password`
- **Request Headers**:
  - `apikey`: `<anon_key>`
  - `Content-Type`: `application/json`
- **Request Body**:
  ```json
  {
    "email": "admin@ibrahimtraders.com",
    "password": "SecurePassword123"
  }
  ```
- **Response Structure (200 OK)**:
  ```json
  {
    "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "token_type": "bearer",
    "expires_in": 3600,
    "refresh_token": "...",
    "user": {
      "id": "e8d7c2a1-4321-4f9a-9e8b-123456789abc",
      "email": "admin@ibrahimtraders.com",
      "created_at": "2026-01-15T08:30:00Z"
    }
  }
  ```
- **Calling Screens**: `SCR-01` (`login_screen.dart: _submit()`).

### 2.2. Super Admin Initial Sign Up
- **Method**: `Supabase.instance.client.auth.signUp()`
- **HTTP Endpoint**: `POST /auth/v1/signup`
- **Calling Screen**: `SCR-01` (Only permitted when RPC `check_has_super_admin` returns `false`).

### 2.3. Password Recovery Dispatch
- **Method**: `Supabase.instance.client.auth.resetPasswordForEmail()`
- **HTTP Endpoint**: `POST /auth/v1/recover`
- **Request Body**: `{"email": "user@example.com"}`
- **Behavior**: Sends password reset magic link or token to user's registered inbox.

---

## 3. Remote Procedure Calls (RPC)

### 3.1. `check_has_super_admin`
- **Purpose**: Verifies whether an existing Super Admin account is registered in the cloud database cluster.
- **Calling Screen**: `SCR-01` (`_checkIfSuperAdminExists()`).
- **HTTP Method**: `POST /rest/v1/rpc/check_has_super_admin`
- **Headers**: `apikey: <anon_key>`, `Authorization: Bearer <token>`
- **Request Body**: `{}`
- **Response (200 OK)**:
  ```json
  true
  ```
- **Business Logic**:
  - Returns `true` if a non-deleted row with `role = 'SUPER_ADMIN'` exists in `users`.
  - If `true`, public registration is immediately locked down; unauthorized users attempting signup are rejected with:
    `"Access Denied: A Super Admin is already configured for this system. Only pre-registered staff accounts can access the application."`
  - If `false`, the first registering account is provisioned as `SUPER_ADMIN`.

---

## 4. Cloud Database Synchronization APIs (`CloudSyncService`)

The synchronization engine interacts with Supabase REST endpoints for 31 mirrored tables:

### 4.1. Local Changes Upload (Push)
- **HTTP Method**: `POST /rest/v1/{table}?on_conflict=uuid`
- **Headers**:
  - `apikey`: `<anon_key>`
  - `Authorization`: `Bearer <user_token>`
  - `Prefer`: `resolution=merge-duplicates,return=minimal`
- **Sample Request Payload (`POST /rest/v1/transactions`)**:
  ```json
  [
    {
      "uuid": "7c9e6679-7425-40de-944b-e07fc1f90ae7",
      "business_uuid": "1b9d6bcd-bbfd-4b2d-9b5d-ab8dfbbd4bed",
      "party_uuid": "a3b8e2c4-5d6f-4a1e-8b9c-0d1e2f3a4b5c",
      "type": "sale",
      "bill_no": "INV-1045",
      "total": 107800.0,
      "salesman": "Rashid Khan",
      "sale_mode": "DIRECT",
      "sale_status": "COMPLETED",
      "transaction_date": "2026-11-05T18:00:00.000Z",
      "created_at": "2026-11-05T18:05:22.000Z",
      "updated_at": "2026-11-05T18:05:22.000Z",
      "is_deleted": 0
    }
  ]
  ```
- **Response (201 Created / 204 No Content)**: Successfully merged into PostgreSQL.

### 4.2. Remote Changes Download (Pull)
- **HTTP Method**: `GET /rest/v1/{table}?updated_at=gt.{lastSyncTimestamp}&order=updated_at.asc`
- **Headers**: `apikey: <anon_key>`, `Authorization: Bearer <user_token>`
- **Response**: Array of modified JSON records from Supabase.
- **Local Application**: Translates `business_uuid`, `party_uuid`, `product_uuid`, `batch_uuid` to local integer IDs using SQLite lookup tables, then upserts locally.

---

## 5. PostgreSQL Realtime WebSockets & Change Streams

### 5.1. Remote Kill Switch Stream (`app_control`)
- **Channel**: `supabase_realtime.public.app_control`
- **Subscription**:
  ```dart
  _realtimeChannel = client
      .channel('public:app_control')
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'app_control',
        callback: (payload) {
          final record = payload.newRecord;
          final isBlocked = record['is_active'] == false;
          statusNotifier.value = AppControlStatus(
            isBlocked: isBlocked,
            message: record['message'],
            contactNumber: record['contact_number'],
            contactName: record['contact_name'],
          );
        },
      )
      .subscribe();
  ```
- **Latency**: Sub-second ($\sim 250\text{ms}$).
- **Behavior**: Toggling `is_active = false` on Supabase dashboard locks down all connected client terminals in real-time.

### 5.2. Staff Realtime Security Watcher (`users`)
- **Channel**: `public_users_${user.id}`
- **Subscription**: Listens specifically to row updates where `uuid == currentUser.id`.
- **Payload Event**:
  ```json
  {
    "schema": "public",
    "table": "users",
    "commit_timestamp": "2026-11-05T18:15:00Z",
    "eventType": "UPDATE",
    "new": {
      "uuid": "e8d7c2a1-4321-4f9a-9e8b-123456789abc",
      "is_blocked": 1,
      "role": "SALESMAN"
    }
  }
  ```
- **Behavior**: Calls `UserDao.handleUserBlocked()`, immediately ejecting the staff user to `AppRoutes.login`.

---

## 6. Conflict Resolution & UUID Discovery Mapping

### 6.1. The UUID Discovery Problem
In a distributed offline-first system, Auto-Increment Primary Keys (`id`) vary across devices:
- Device A creates Customer "Altaf" with local `id = 15` and `uuid = 9a2f...`.
- Device B creates Customer "Bilal" with local `id = 15` and `uuid = 4b7c...`.
If raw integer IDs were synced directly, Device B would link Device A's invoices to Bilal instead of Altaf.

### 6.2. The Healing Algorithm
1. Every row has a global `uuid` generated via RFC4122 v4 (`Uuid().v4()`).
2. When uploading:
   - For every foreign key column defined in `_tableRelations` (e.g. `party_id`), the sync engine queries the referenced table (e.g. `parties`), extracts its `uuid`, and populates `party_uuid`.
   - The integer `party_id` is stripped from the cloud upload payload.
3. When downloading:
   - The sync engine reads `party_uuid`.
   - Queries local SQLite: `SELECT id FROM parties WHERE uuid = ?`.
   - If found, writes the local integer ID into `party_id`.
   - If not found, downloads the parent party row first, inserts it, and resolves the relationship.
4. **Conflict Resolution**: Implements Last-Write-Wins (LWW) based on ISO8601 string comparison of `updated_at`.

