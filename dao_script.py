import sys

path = r'd:\RND projects\StudioProjects\inventory_management_system\lib\data\daos\dashboard_dao.dart'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

start_marker = "  static Future<Map<String, dynamic>> getBusinessStats(int businessId) async {"
end_marker = "    };\n  }"

start_idx = content.find(start_marker)
if start_idx == -1:
    print("Could not find start marker")
    sys.exit(1)

end_idx = content.find(end_marker, start_idx)
if end_idx == -1:
    print("Could not find end marker")
    sys.exit(1)
    
end_idx += len(end_marker)

new_func = """  static Future<Map<String, dynamic>> getBusinessStats(int businessId, {DateTime? startDate, DateTime? endDate}) async {
    final db = await DatabaseHelper.instance.database;

    String dateFilter = '';
    List<dynamic> dateArgs = [];
    if (startDate != null && endDate != null) {
      dateFilter = ' AND created_at >= ? AND created_at <= ?';
      final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);
      final start = DateTime(startDate.year, startDate.month, startDate.day);
      dateArgs = [start.toIso8601String(), end.toIso8601String()];
    }

    // 1. Products
    final productsRes = await db.rawQuery(
      'SELECT COUNT(*) as c FROM products WHERE is_deleted = 0 AND business_id = ?',
      [businessId],
    );
    final products = (productsRes.first['c'] as num?)?.toInt() ?? 0;

    // 2. Customers
    final customersRes = await db.rawQuery(
      "SELECT COUNT(*) as c FROM parties WHERE type = 'customer' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final customers = (customersRes.first['c'] as num?)?.toInt() ?? 0;

    // 3. Suppliers
    final suppliersRes = await db.rawQuery(
      "SELECT COUNT(*) as c FROM parties WHERE type = 'supplier' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final suppliers = (suppliersRes.first['c'] as num?)?.toInt() ?? 0;

    // 4. Inventory Value
    final stockRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(sb.remaining_qty * sb.purchase_rate), 0), 4) AS total
      FROM stock_batches sb
      JOIN products p ON p.id = sb.product_id
      WHERE sb.is_deleted = 0 AND p.business_id = ?
    ''', [businessId]);
    final inventoryValue = (stockRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 5. Sales (Flow)
    final salesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'sale' AND is_deleted = 0 AND business_id = ?$dateFilter",
      [businessId, ...dateArgs],
    );
    final sales = (salesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 6. Purchases (Flow)
    final purchasesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'purchase' AND is_deleted = 0 AND business_id = ?$dateFilter",
      [businessId, ...dateArgs],
    );
    final purchases = (purchasesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 7. Receivable
    final cashInRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(c.amount),0), 4) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'in' AND t.is_deleted = 0 AND c.is_deleted = 0 AND t.business_id = ?
    ''', [businessId]);
    final cashIn = (cashInRes.first['total'] as num?)?.toDouble() ?? 0.0;
    
    final allSalesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'sale' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final allSales = (allSalesRes.first['total'] as num?)?.toDouble() ?? 0.0;
    final receivable = allSales - cashIn;

    // 8. Payable
    final cashOutRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(c.amount),0), 4) total
      FROM cash_entries c
      JOIN transactions t ON t.id = c.transaction_id
      WHERE c.type = 'out' AND t.is_deleted = 0 AND c.is_deleted = 0 AND t.business_id = ?
    ''', [businessId]);
    final cashOut = (cashOutRes.first['total'] as num?)?.toDouble() ?? 0.0;
    
    final allPurchasesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(total), 0), 4) as total FROM transactions WHERE type = 'purchase' AND is_deleted = 0 AND business_id = ?",
      [businessId],
    );
    final allPurchases = (allPurchasesRes.first['total'] as num?)?.toDouble() ?? 0.0;
    final payable = allPurchases - cashOut;

    // 9. Expenses (Flow)
    final expensesRes = await db.rawQuery(
      "SELECT ROUND(IFNULL(SUM(amount), 0), 4) as total FROM expenses WHERE is_deleted = 0 AND business_id = ?$dateFilter",
      [businessId, ...dateArgs],
    );
    final expenses = (expensesRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 10. Cash Balance
    final cashBalanceRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(
        CASE WHEN type = 'IN' THEN amount WHEN type = 'OUT' THEN -amount END
      ), 0), 4) as balance
      FROM cash_ledger
      WHERE is_deleted = 0 AND business_id = ?
    ''', [businessId]);
    final cashBalance = (cashBalanceRes.first['balance'] as num?)?.toDouble() ?? 0.0;

    // 11. COGS (Flow)
    String cogsFilter = '';
    if (startDate != null && endDate != null) {
      cogsFilter = ' AND t.created_at >= ? AND t.created_at <= ?';
    }
    final cogsRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(ti.quantity * sb.purchase_rate), 0), 4) as cogs
      FROM transaction_items ti
      JOIN transactions t ON t.id = ti.transaction_id
      LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
      WHERE t.type = 'sale' AND t.is_deleted = 0 AND t.business_id = ?$cogsFilter
    ''', [businessId, ...dateArgs]);
    final cogs = (cogsRes.first['cogs'] as num?)?.toDouble() ?? 0.0;

    return {
      'products': products,
      'customers': customers,
      'suppliers': suppliers,
      'inventory_value': inventoryValue,
      'sales': sales,
      'purchases': purchases,
      'receivable': receivable,
      'payable': payable,
      'expenses': expenses,
      'cash_balance': cashBalance,
      'cogs': cogs,
    };
  }"""

new_content = content[:start_idx] + new_func + content[end_idx:]

with open(path, 'w', encoding='utf-8') as f:
    f.write(new_content)

print("Updated dashboard_dao.dart successfully")
