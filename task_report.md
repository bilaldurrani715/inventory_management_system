# Project Review & Development Roadmap

## Overview
The Inventory Management System is a Flutter-based application currently optimized for Desktop (Windows). It features a robust architecture with a local SQLite database, DAO pattern for data access, and a synchronization layer with Supabase.

## Section 1: What we have done

### 1. Core Architecture & Data Layer
- **Local Persistence**: Implemented using `sqflite_common_ffi` (for desktop).
- **Comprehensive Database Schema**: Includes tables for users, businesses, parties, products, transactions, stock batches, expenses, and accounting (journal entries).
- **DAO Pattern**: Clean separation of data access logic with dedicated DAOs for all major entities.
- **UUID-based Identity**: Every record uses a UUID for unique identification across devices, facilitating synchronization.

### 2. Key Modules & Screens
- **Dashboard**: High-level overview of business metrics.
- **Product Management**: Support for units, stock tracking, and cost/sale prices.
- **Transaction System**: Handles Sales (Direct/Reserved), Purchases, and Cash entries.
- **Financial Reporting**: 
    - Party Ledgers and Statements.
    - Cash Flow Reports.
    - Trial Balance.
    - Sales vs Purchase Analysis.
- **Expense Tracking**: Categorized expense management.
- **Authentication**: PIN-based local security.

### 3. Cloud Synchronization
- **Supabase Integration**: Setup for cloud storage and real-time potential.
- **Sync Service**: Implementation of push/pull mechanisms for 13+ tables.
- **Sync Tracking**: `is_synced` and `updated_at` flags for efficient delta syncing.

---

## Section 2: General Roadmap

### 1. Mobile Platform Support
- **Database Engine Adjustment**: Transition from `sqflite_common_ffi` to standard `sqflite` for Android/iOS.
- **Platform-Specific Logic**: Conditionally disable or adapt desktop-specific code (e.g., `window_manager`).
- **Responsive UI Refactoring**: Adjust existing wide-screen (desktop) layouts to work on vertical mobile screens using `LayoutBuilder` or `MediaQuery`.

### 2. Enhanced Synchronization
- **Background Sync**: Implement background workers for mobile to ensure data is synced without the app being front-and-center.
- **Real-time Updates**: Leverage Supabase Realtime for instant updates between Desktop and Mobile apps.
- **Shared State Management**: Ensure seamless transition between devices without losing current user context.

### 3. Mobile Features
- **Biometric Auth**: Add Fingerprint/FaceID support for mobile login.
- **Push Notifications**: Notify users on mobile regarding low stock or payment reminders.
- **Camera Integration**: Support for barcode/QR code scanning for product entry.

### 4. Polish & Optimization
- **Testing**: Comprehensive cross-platform testing to ensure data integrity between Desktop and Mobile.
- **Deployment**: CI/CD setup for generating APKs and Windows installers.

---

## Section 3: 10-Day Implementation Plan (Daily Tasks)

### Day 1: Foundation & Mobile Setup
- **Database**: Refactor `DatabaseHelper` to support both Desktop (`sqflite_common_ffi`) and Mobile (`sqflite`).
- **Platform Check**: Set up conditional logic to handle desktop-only features (like `window_manager`) only on relevant platforms.
- **Configuration**: Finalize Android/iOS project settings (manifest, icons, and permissions).

### Day 2: Mobile Auth & Secure Storage
- **Security**: Implement Biometric Auth (Fingerprint/FaceID) using `local_auth`.
- **Storage**: Migrate local PIN storage to `flutter_secure_storage` for mobile.
- **Validation**: Ensure login flow works seamlessly on mobile devices.

### Day 3: Responsive UI - Core Components
- **Layout**: Refactor `DashboardScreen` from a wide grid to a vertical, mobile-friendly list/card view.
- **Navigation**: Build a responsive Navigation Drawer or Bottom Navigation Bar for mobile users.

### Day 4: Responsive UI - Product & Transactions
- **Product List**: Convert wide tables to list-based views with collapsible cards for mobile.
- **Input Forms**: Optimize product and transaction entry forms (focus management, number-only keyboards).

### Day 5: Enhanced Sync - Background Sync
- **Service**: Integrate `workmanager` to trigger `CloudSyncService` in the background.
- **Reliability**: Ensure sync tasks resume correctly after connectivity is restored.

### Day 6: Enhanced Sync - Real-time Features
- **Realtime**: Implement Supabase Realtime listeners for Products and Stock tables to keep Mobile/Desktop in sync instantly.
- **Conflict Handling**: Add basic UI prompts for when local and remote data conflict (e.g., "Remote data is newer, update?").

### Day 7: Mobile Reporting & Sharing
- **Reports**: Optimize the PDF generation service for mobile sharing (WhatsApp, Email).
- **Visualization**: Adjust charts (`fl_chart`) on the dashboard to fit mobile screens comfortably.

### Day 8: UX Polish & Performance
- **Interaction**: Add "Pull to Refresh" for all list screens.
- **Speed**: Optimize list scrolling performance for large datasets on mobile devices.
- **Optimization**: Lazy-load images and data where applicable.

### Day 9: Cross-Platform Testing
- **Integrity**: Verify data sync between Windows app and Android device.
- **Edge Cases**: Test offline mode, intermittent connectivity, and sudden app closures during sync.

### Day 10: Build & Deployment Preparation
- **Android**: Generate a release-ready APK/AAB.
- **Windows**: Verify the latest MSIX installer build.
- **Assets**: Final check of app metadata, screenshots, and store assets.
