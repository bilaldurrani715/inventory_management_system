import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:sqflite_common/sqlite_api.dart';

class InvestorDao {
  static Future<List<Map<String, dynamic>>> getAll(int businessId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'investors',
      where: 'business_id = ? AND is_deleted = 0',
      whereArgs: [businessId],
      orderBy: 'name',
    );
  }

  static Future<Map<String, dynamic>> getOverallSummary(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final investorsRes = await db.rawQuery('''
      SELECT 
        COUNT(*) AS total_investors,
        ROUND(IFNULL(SUM(balance), 0), 2) AS total_balance
      FROM investors
      WHERE business_id = ? AND is_deleted = 0
    ''', [businessId]);

    final txRes = await db.rawQuery('''
      SELECT 
        ROUND(IFNULL(SUM(CASE WHEN it.type = 'DEPOSIT' THEN it.amount ELSE 0 END), 0), 2) AS total_deposited,
        ROUND(IFNULL(SUM(CASE WHEN it.type = 'WITHDRAWAL' THEN it.amount ELSE 0 END), 0), 2) AS total_withdrawn,
        ROUND(IFNULL(SUM(CASE WHEN it.type = 'PROFIT' THEN it.amount ELSE 0 END), 0), 2) AS total_profit,
        ROUND(IFNULL(SUM(CASE WHEN it.type = 'LOSS' THEN it.amount ELSE 0 END), 0), 2) AS total_loss,
        ROUND(IFNULL(SUM(CASE WHEN it.type = 'PROFIT' THEN it.amount WHEN it.type = 'LOSS' THEN -it.amount ELSE 0 END), 0), 2) AS net_profit
      FROM investor_transactions it
      JOIN investors i ON i.id = it.investor_id
      WHERE i.business_id = ? AND i.is_deleted = 0 AND it.is_deleted = 0
    ''', [businessId]);

    final inv = investorsRes.isNotEmpty ? investorsRes.first : {};
    final tx = txRes.isNotEmpty ? txRes.first : {};

    return {
      'total_investors': (inv['total_investors'] as num?)?.toInt() ?? 0,
      'total_balance': (inv['total_balance'] as num?)?.toDouble() ?? 0.0,
      'total_deposited': (tx['total_deposited'] as num?)?.toDouble() ?? 0.0,
      'total_withdrawn': (tx['total_withdrawn'] as num?)?.toDouble() ?? 0.0,
      'total_profit': (tx['total_profit'] as num?)?.toDouble() ?? 0.0,
      'total_loss': (tx['total_loss'] as num?)?.toDouble() ?? 0.0,
      'net_profit': (tx['net_profit'] as num?)?.toDouble() ?? 0.0,
    };
  }

  static Future<int> insertInvestor({
    required int businessId,
    required String name,
    String? phone,
    double initialBalance = 0.0,
  }) async {
    final investorId = await DatabaseHelper.instance.insertSync('investors', {
      'business_id': businessId,
      'name': name,
      'phone': phone,
      'balance': initialBalance,
    });

    if (initialBalance > 0) {
      await DatabaseHelper.instance.insertSync('investor_transactions', {
        'investor_id': investorId,
        'type': 'DEPOSIT',
        'amount': initialBalance,
        'transaction_date': DateTime.now().toIso8601String(),
        'note': 'Opening Balance',
      });
    }

    return investorId;
  }

  static Future<void> updateInvestor(int investorId, String name, String? phone) async {
    await DatabaseHelper.instance.updateSync(
      'investors',
      {'name': name, 'phone': phone},
      where: 'id = ?',
      whereArgs: [investorId],
    );
  }

  static Future<bool> deleteInvestor(int investorId) async {
    final db = await DatabaseHelper.instance.database;
    final txs = await db.rawQuery('SELECT COUNT(*) as count FROM investor_transactions WHERE investor_id = ? AND is_deleted = 0', [investorId]);
    if ((txs.first['count'] as int) > 0) return false;

    final batches = await db.rawQuery('SELECT COUNT(*) as count FROM stock_batches WHERE investor_id = ? AND is_deleted = 0', [investorId]);
    if ((batches.first['count'] as int) > 0) return false;

    await DatabaseHelper.instance.deleteSync('investors', where: 'id = ?', whereArgs: [investorId]);
    return true;
  }

  static Future<void> addTransaction({
    DatabaseExecutor? db,
    required int investorId,
    required String type, // DEPOSIT, WITHDRAWAL, PROFIT, LOSS
    required double amount,
    String? note,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    Future<void> executeTx(DatabaseExecutor txn) async {
      await DatabaseHelper.instance.insertSync('investor_transactions', {
        'investor_id': investorId,
        'type': type,
        'amount': amount,
        'transaction_date': DateTime.now().toIso8601String(),
        'note': note,
      }, executor: txn);

      // Update balance
      double balanceChange = 0.0;
      if (type == 'DEPOSIT' || type == 'PROFIT') {
        balanceChange = amount;
      } else if (type == 'WITHDRAWAL' || type == 'LOSS') {
        balanceChange = -amount;
      }

      await txn.rawUpdate('''
        UPDATE investors 
        SET balance = ROUND(balance + ?, 4),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
      ''', [balanceChange, DateTime.now().toIso8601String(), investorId]);
    }

    if (db == null) {
      await (executor as Database).transaction((txn) async {
        await executeTx(txn);
      });
    } else {
      await executeTx(executor);
    }
  }

  static Future<List<Map<String, dynamic>>> getLedger(int investorId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.query(
      'investor_transactions',
      where: 'investor_id = ? AND is_deleted = 0',
      whereArgs: [investorId],
      orderBy: 'transaction_date ASC',
    );
  }

  static Future<Map<String, dynamic>?> getInvestorById(int investorId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'investors',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [investorId],
      limit: 1,
    );
    return res.isNotEmpty ? res.first : null;
  }

  /// Fetch financial summary metrics for an investor within an optional date range
  static Future<Map<String, dynamic>> getInvestorSummary(
    int investorId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final investor = await getInvestorById(investorId);
    final currentBalance = (investor?['balance'] as num?)?.toDouble() ?? 0.0;

    String whereClause = 'investor_id = ? AND is_deleted = 0';
    List<dynamic> whereArgs = [investorId];

    if (startDate != null) {
      whereClause += ' AND transaction_date >= ?';
      whereArgs.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      whereClause += ' AND transaction_date <= ?';
      whereArgs.add(endDate.toIso8601String());
    }

    final txs = await db.query(
      'investor_transactions',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'transaction_date ASC',
    );

    double totalInvested = 0.0;
    double totalProfit = 0.0;
    double totalWithdrawal = 0.0;
    double totalLoss = 0.0;

    for (final tx in txs) {
      final type = tx['type']?.toString().toUpperCase();
      final amt = (tx['amount'] as num?)?.toDouble() ?? 0.0;

      if (type == 'DEPOSIT') {
        totalInvested += amt;
      } else if (type == 'PROFIT') {
        totalProfit += amt;
      } else if (type == 'WITHDRAWAL') {
        totalWithdrawal += amt;
      } else if (type == 'LOSS') {
        totalLoss += amt;
      }
    }

    // Calculate opening balance prior to startDate if filtered
    double priorBalance = 0.0;
    if (startDate != null) {
      final priorTxs = await db.query(
        'investor_transactions',
        where: 'investor_id = ? AND is_deleted = 0 AND transaction_date < ?',
        whereArgs: [investorId, startDate.toIso8601String()],
      );
      for (final tx in priorTxs) {
        final type = tx['type']?.toString().toUpperCase();
        final amt = (tx['amount'] as num?)?.toDouble() ?? 0.0;
        if (type == 'DEPOSIT' || type == 'PROFIT') {
          priorBalance += amt;
        } else if (type == 'WITHDRAWAL' || type == 'LOSS') {
          priorBalance -= amt;
        }
      }
    }

    final netPeriodChange = (totalInvested + totalProfit) - (totalWithdrawal + totalLoss);
    final periodClosingBalance = startDate != null ? (priorBalance + netPeriodChange) : currentBalance;

    return {
      'investor_name': investor?['name'] ?? '',
      'investor_phone': investor?['phone'] ?? '',
      'current_balance': currentBalance,
      'opening_balance': priorBalance,
      'closing_balance': periodClosingBalance,
      'total_invested': totalInvested,
      'total_profit': totalProfit,
      'total_withdrawal': totalWithdrawal,
      'total_loss': totalLoss,
      'net_balance': periodClosingBalance,
      'transaction_count': txs.length,
    };
  }

  /// Fetch date-filtered transactions with calculated running balance
  static Future<List<Map<String, dynamic>>> getInvestorTransactions(
    int investorId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String whereClause = 'investor_id = ? AND is_deleted = 0';
    List<dynamic> whereArgs = [investorId];

    if (startDate != null) {
      whereClause += ' AND transaction_date >= ?';
      whereArgs.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      whereClause += ' AND transaction_date <= ?';
      whereArgs.add(endDate.toIso8601String());
    }

    // Opening balance before start date
    double runningBalance = 0.0;
    if (startDate != null) {
      final priorTxs = await db.query(
        'investor_transactions',
        where: 'investor_id = ? AND is_deleted = 0 AND transaction_date < ?',
        whereArgs: [investorId, startDate.toIso8601String()],
        orderBy: 'transaction_date ASC',
      );
      for (final tx in priorTxs) {
        final type = tx['type']?.toString().toUpperCase();
        final amt = (tx['amount'] as num?)?.toDouble() ?? 0.0;
        if (type == 'DEPOSIT' || type == 'PROFIT') {
          runningBalance += amt;
        } else if (type == 'WITHDRAWAL' || type == 'LOSS') {
          runningBalance -= amt;
        }
      }
    }

    final txs = await db.query(
      'investor_transactions',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'transaction_date ASC',
    );

    final List<Map<String, dynamic>> result = [];
    for (final raw in txs) {
      final tx = Map<String, dynamic>.from(raw);
      final type = tx['type']?.toString().toUpperCase();
      final amt = (tx['amount'] as num?)?.toDouble() ?? 0.0;

      if (type == 'DEPOSIT' || type == 'PROFIT') {
        runningBalance += amt;
      } else if (type == 'WITHDRAWAL' || type == 'LOSS') {
        runningBalance -= amt;
      }

      tx['running_balance'] = runningBalance;
      result.add(tx);
    }

    return result;
  }

  /// Fetch product and stock batch breakdown linked to an investor
  static Future<List<Map<String, dynamic>>> getInvestorProductBreakdown(
    int investorId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final batches = await db.rawQuery('''
      SELECT 
        sb.id as batch_id,
        sb.container_no,
        sb.received_qty,
        sb.remaining_qty,
        sb.purchase_rate,
        sb.received_at,
        p.id as product_id,
        p.name as product_name,
        p.unit as unit
      FROM stock_batches sb
      JOIN products p ON p.id = sb.product_id
      WHERE sb.investor_id = ? AND sb.is_deleted = 0
      ORDER BY sb.id DESC
    ''', [investorId]);

    final List<Map<String, dynamic>> breakdown = [];

    // Also fetch all profit transactions for this investor in this period for accurate fallback/matching
    String profitTxQuery = '''
      SELECT amount, type, note 
      FROM investor_transactions 
      WHERE investor_id = ? AND is_deleted = 0 AND (type = 'PROFIT' OR type = 'LOSS')
    ''';
    List<dynamic> profitTxArgs = [investorId];
    if (startDate != null) {
      profitTxQuery += ' AND transaction_date >= ?';
      profitTxArgs.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      profitTxQuery += ' AND transaction_date <= ?';
      profitTxArgs.add(endDate.toIso8601String());
    }
    final profitTxs = await db.rawQuery(profitTxQuery, profitTxArgs);
    double totalRecordedProfit = 0.0;
    for (var ptx in profitTxs) {
      final amt = (ptx['amount'] as num?)?.toDouble() ?? 0.0;
      final type = ptx['type']?.toString().toUpperCase();
      if (type == 'PROFIT') {
        totalRecordedProfit += amt;
      } else if (type == 'LOSS') {
        totalRecordedProfit -= amt;
      }
    }

    for (final batch in batches) {
      final batchId = batch['batch_id'] as int;
      final productId = batch['product_id'] as int;
      final receivedQty = (batch['received_qty'] as num?)?.toDouble() ?? 0.0;
      final remainingQty = (batch['remaining_qty'] as num?)?.toDouble() ?? 0.0;
      final purchaseRate = (batch['purchase_rate'] as num?)?.toDouble() ?? 0.0;
      final totalInvestment = receivedQty * purchaseRate;
      final calculatedSoldQty = (receivedQty - remainingQty) > 0 ? (receivedQty - remainingQty) : 0.0;

      // Query actual sale transaction items for this batch or product
      String salesQuery = '''
        SELECT 
          ti.quantity,
          ti.base_quantity,
          ti.price,
          ti.cost_rate,
          t.transaction_date,
          t.created_at
        FROM transaction_items ti
        JOIN transactions t ON t.id = ti.transaction_id
        WHERE (ti.batch_id = ? OR (ti.batch_id IS NULL AND ti.product_id = ?))
          AND t.type = 'sale' 
          AND ti.is_deleted = 0 
          AND t.is_deleted = 0
      ''';
      List<dynamic> salesArgs = [batchId, productId];

      if (startDate != null) {
        salesQuery += ' AND COALESCE(t.transaction_date, t.created_at) >= ?';
        salesArgs.add(startDate.toIso8601String());
      }
      if (endDate != null) {
        salesQuery += ' AND COALESCE(t.transaction_date, t.created_at) <= ?';
        salesArgs.add(endDate.toIso8601String());
      }

      final salesItems = await db.rawQuery(salesQuery, salesArgs);

      double totalSoldQty = 0.0;
      double totalSalesRevenue = 0.0;
      double totalCostOfSold = 0.0;

      for (final item in salesItems) {
        final qty = (item['quantity'] as num?)?.toDouble() ?? 0.0;
        final baseQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
        final effectiveBaseQty = baseQty > 0 ? baseQty : qty;
        final price = (item['price'] as num?)?.toDouble() ?? 0.0;
        final cost = (item['cost_rate'] as num?)?.toDouble() ?? purchaseRate;
        final effectiveCost = cost > 0 ? cost : purchaseRate;

        totalSoldQty += effectiveBaseQty;
        totalSalesRevenue += (qty * price);
        totalCostOfSold += (effectiveBaseQty * effectiveCost);
      }

      if (totalSoldQty == 0 && calculatedSoldQty > 0) {
        totalSoldQty = calculatedSoldQty;
        totalCostOfSold = totalSoldQty * purchaseRate;
      }

      double realizedProfit = 0.0;
      if (totalSalesRevenue > 0) {
        realizedProfit = totalSalesRevenue - totalCostOfSold;
      } else if (totalSoldQty > 0) {
        // When sold via batch with profit transaction recorded in investor ledger
        if (totalRecordedProfit != 0 && batches.length == 1) {
          realizedProfit = totalRecordedProfit;
          totalSalesRevenue = totalCostOfSold + realizedProfit;
        } else if (totalRecordedProfit != 0) {
          // Proportionate or matched profit
          final double share = totalInvestment > 0 ? (totalCostOfSold / totalInvestment) : 1.0;
          realizedProfit = totalRecordedProfit * share;
          totalSalesRevenue = totalCostOfSold + realizedProfit;
        } else {
          realizedProfit = 0.0;
          totalSalesRevenue = totalCostOfSold;
        }
      }

      final remainingValue = remainingQty * purchaseRate;

      breakdown.add({
        'batch_id': batchId,
        'container_no': batch['container_no'] ?? '-',
        'product_id': batch['product_id'],
        'product_name': batch['product_name'] ?? 'Unknown Product',
        'unit': batch['unit'] ?? 'Unit',
        'received_at': batch['received_at'],
        'received_qty': receivedQty,
        'remaining_qty': remainingQty,
        'sold_qty': totalSoldQty,
        'purchase_rate': purchaseRate,
        'total_investment': totalInvestment,
        'sales_revenue': totalSalesRevenue,
        'realized_profit': realizedProfit,
        'remaining_value': remainingValue,
      });
    }

    return breakdown;
  }
}
