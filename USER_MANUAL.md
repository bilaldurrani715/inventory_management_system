# 📋 Inventory Management System - User Manual

Welcome to your comprehensive guide for the Inventory Management System. This manual is designed to help business owners and staff manage daily operations efficiently, from tracking stock to settling debts (Khata).

---

## 1. Getting Started

### First-Run Setup
The first time you open the app on a new device, you will be greeted with a **Welcome Screen**. You have two choices:
-   **Create New Database**: Start fresh by entering a business name and a secure password.
-   **Restore from Cloud**: Use your existing cloud password to download all your data from Supabase.

### Dashboard Overview
The Dashboard is your control center. It shows:
-   **Total Assets**: The value of your current stock and cash in hand.
    -   **Receivable**: Money your customers owe you (Inbound).
    -   **Payable**: Money you owe your suppliers (Outbound).
-   **Sales Performance**: A 7-day chart showing your revenue trends.
-   **Quick Stats**: Quick glance at today's sales and purchases.

---

## 2. Managing Inventory (Products)

### Adding Products
Before you can record sales, you must add products:
1.  Go to the **Products** screen.
2.  Add a product name, base unit (e.g., PCS, KG), and default selling price.
3.  **Stock level** starts at 0 and increases automatically when you record a **Purchase Transaction**.

### Batch & Stock Management
The app uses "Batch Management" to track items from different suppliers or delivery containers.
-   **Stock Tracking**: When you purchase items, the app creates a "Batch". This tracks exactly how much is left from that specific delivery.
-   **Low Stock Alerts**: Products with less than 20 units are highlighted in **Yellow** (Low Stock), while items with 0 are highlighted in **Red** (Out of Stock).

---

## 3. Khata & Parties (Customers/Suppliers)

### Managing Parties
"Parties" are the people you do business with.
-   **Customers**: People you sell to.
-   **Suppliers**: People you buy from.

### Settlement (Paying & Receiving)
To settle a debt:
1.  Go to the **Parties** list.
2.  Click **Receive** (for customers) or **Pay** (for suppliers).
3.  You can record payment against a **specific bill** or as a **Lump Sum** (no bill).
4.  Choose between **Cash** or **Bank** payment modes.

---

## 4. Recording Transactions

### Sales & Purchases
1.  Click **New Transaction**.
2.  Choose a **Party** and the **Transaction Type** (Sale or Purchase).
3.  Add items and specify the price.
4.  **Charges**: You can add extra costs like Labour or Transport. These are added to the total bill amount.
5.  **Payment**: Record how much you received/paid upfront. Any remaining amount is automatically added to the party's balance.

### Direct vs. Reserved Sales
-   **Direct Sale**: Used for immediate delivery. Stock is deducted immediately.
-   **Reserved Sale**: Used for orders where the product is set aside but not yet delivered. The stock is "Locked" so it cannot be sold to others.
    -   *To complete a reservation, go to **Reserved Stock** and click **Release**.*

---

## 5. Financials & Reports

### Cash Book
Track every rupee that enters or leaves your business. The Cash Book logs:
-   Payments received from customers.
-   Payments made to suppliers.
-   Manual cash adjustments.

### Expenses
Log daily operational costs like Rent, Tea, or Loading.
-   View a **Daily Overview** to see where money is being spent.
-   Total expenses are automatically factored into your overall balance.

### Reports
-   **Party Statement**: A detailed history of every transaction and payment for a specific customer or supplier.
-   **Trial Balance**: A summary of all Asset, Liability, Income, and Expense accounts to verify your business's health.
-   **Sales vs Purchase**: A comparison to see if your inventory is moving profitably.

---

## 6. Cloud Sync & Multi-Device Use

The app is built to work across your Laptop and Mobile phone.

### How to Sync
-   **Auto-Sync**: The app periodically saves changes to the cloud in the background.
-   **Manual Refresh**: Swipe down (Pull to Refresh) on any list screen to force an update from the cloud.
-   **Sync Indicator**: Check the sidebar for the cloud icon.
    -   🟢 **Cloud Backed Up**: Everything is safe.
    -   🟠 **Changes Pending**: Updates are waiting to be uploaded.

---

## 💡 Efficiency Tips for Power Users
1.  **Use Search Everywhere**: Instead of scrolling, use the search bars in Products and Parties to find names instantly.
2.  **Verify Bill Numbers**: Always enter the supplier's bill number when purchasing. It makes searching much easier later.
3.  **Check Reserved Stock Weekly**: Ensure you don't have "dead" stock locked in old reservations that were never completed.
