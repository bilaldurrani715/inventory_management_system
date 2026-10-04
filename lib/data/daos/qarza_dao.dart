import 'package:inventory_management_system/data/database/database_helper.dart';

class QarzaDao {
  /// Fetch all active Qarza persons with their computed balances for the given business
  static Future<List<Map<String, dynamic>>> getAllPersons(
    int businessId, {
    String? filterType, // 'ALL', 'GIVEN', 'TAKEN'
    String? searchQuery,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String whereClause = 'p.business_id = ? AND p.is_deleted = 0';
    List<dynamic> whereArgs = [businessId];

    if (filterType != null && filterType != 'ALL') {
      if (filterType == 'GIVEN') {
        whereClause += " AND (p.type = 'GIVEN' OR p.type = 'BOTH')";
      } else if (filterType == 'TAKEN') {
        whereClause += " AND (p.type = 'TAKEN' OR p.type = 'BOTH')";
      }
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      whereClause += ' AND (p.name LIKE ? OR p.phone LIKE ?)';
      whereArgs.add('%${searchQuery.trim()}%');
      whereArgs.add('%${searchQuery.trim()}%');
    }

    final query = '''
      SELECT 
        p.*,
        COALESCE((
          SELECT SUM(t.amount) 
          FROM qarza_transactions t 
          WHERE t.person_id = p.id AND t.type = 'GIVEN' AND t.is_deleted = 0
        ), 0.0) AS total_given,
        COALESCE((
          SELECT SUM(t.amount) 
          FROM qarza_transactions t 
          WHERE t.person_id = p.id AND t.type = 'GIVEN_RETURN' AND t.is_deleted = 0
        ), 0.0) AS total_given_return,
        COALESCE((
          SELECT SUM(t.amount) 
          FROM qarza_transactions t 
          WHERE t.person_id = p.id AND t.type = 'TAKEN' AND t.is_deleted = 0
        ), 0.0) AS total_taken,
        COALESCE((
          SELECT SUM(t.amount) 
          FROM qarza_transactions t 
          WHERE t.person_id = p.id AND t.type = 'TAKEN_RETURN' AND t.is_deleted = 0
        ), 0.0) AS total_taken_return
      FROM qarza_persons p
      WHERE $whereClause
      ORDER BY p.name ASC
    ''';

    final results = await db.rawQuery(query, whereArgs);

    return results.map((row) {
      final map = Map<String, dynamic>.from(row);
      final totalGiven = (map['total_given'] as num?)?.toDouble() ?? 0.0;
      final totalGivenReturn = (map['total_given_return'] as num?)?.toDouble() ?? 0.0;
      final totalTaken = (map['total_taken'] as num?)?.toDouble() ?? 0.0;
      final totalTakenReturn = (map['total_taken_return'] as num?)?.toDouble() ?? 0.0;

      final netGiven = totalGiven - totalGivenReturn; // Receivable
      final netTaken = totalTaken - totalTakenReturn; // Payable

      map['net_given_balance'] = netGiven;
      map['net_taken_balance'] = netTaken;

      final type = map['type']?.toString().toUpperCase() ?? 'BOTH';
      if (type == 'GIVEN') {
        map['active_balance'] = netGiven;
      } else if (type == 'TAKEN') {
        map['active_balance'] = netTaken;
      } else {
        map['active_balance'] = netGiven - netTaken;
      }

      return map;
    }).toList();
  }

  /// Get single person by ID
  static Future<Map<String, dynamic>?> getPersonById(int personId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query(
      'qarza_persons',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: [personId],
      limit: 1,
    );
    if (res.isEmpty) return null;
    return res.first;
  }

  /// Get computed summary for a specific person
  static Future<Map<String, double>> getPersonSummary(int personId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT 
        COALESCE(SUM(CASE WHEN type = 'GIVEN' THEN amount ELSE 0 END), 0.0) AS total_given,
        COALESCE(SUM(CASE WHEN type = 'GIVEN_RETURN' THEN amount ELSE 0 END), 0.0) AS total_given_return,
        COALESCE(SUM(CASE WHEN type = 'TAKEN' THEN amount ELSE 0 END), 0.0) AS total_taken,
        COALESCE(SUM(CASE WHEN type = 'TAKEN_RETURN' THEN amount ELSE 0 END), 0.0) AS total_taken_return
      FROM qarza_transactions
      WHERE person_id = ? AND is_deleted = 0
    ''', [personId]);

    if (res.isEmpty) {
      return {
        'total_given': 0.0,
        'total_given_return': 0.0,
        'net_given': 0.0,
        'total_taken': 0.0,
        'total_taken_return': 0.0,
        'net_taken': 0.0,
      };
    }

    final row = res.first;
    final totalGiven = (row['total_given'] as num?)?.toDouble() ?? 0.0;
    final totalGivenReturn = (row['total_given_return'] as num?)?.toDouble() ?? 0.0;
    final totalTaken = (row['total_taken'] as num?)?.toDouble() ?? 0.0;
    final totalTakenReturn = (row['total_taken_return'] as num?)?.toDouble() ?? 0.0;

    return {
      'total_given': totalGiven,
      'total_given_return': totalGivenReturn,
      'net_given': totalGiven - totalGivenReturn,
      'total_taken': totalTaken,
      'total_taken_return': totalTakenReturn,
      'net_taken': totalTaken - totalTakenReturn,
    };
  }

  /// Insert new Qarza person with optional opening loan transaction
  static Future<int> insertPerson({
    required int businessId,
    required String name,
    String? phone,
    String? address,
    String type = 'BOTH', // 'GIVEN', 'TAKEN', 'BOTH'
    String? notes,
    double? initialAmount,
    String? initialType, // 'GIVEN' or 'TAKEN'
    String? initialDate,
    String? initialPaymentMethod,
    String? initialPaymentType,
    int? initialBankAccountId,
    String? initialBankName,
    String? initialAccountNumber,
    String? initialTransactionRef,
    String? initialNote,
  }) async {
    final personId = await DatabaseHelper.instance.insertSync('qarza_persons', {
      'business_id': businessId,
      'name': name.trim(),
      'phone': phone?.trim(),
      'address': address?.trim(),
      'type': type,
      'notes': notes?.trim(),
    });

    if (initialAmount != null && initialAmount > 0 && initialType != null) {
      final date = initialDate ?? DateTime.now().toIso8601String().split('T')[0];
      await insertTransaction(
        businessId: businessId,
        personId: personId,
        type: initialType,
        amount: initialAmount,
        date: date,
        paymentMethod: initialPaymentMethod ?? (initialPaymentType == 'bank' ? 'BANK' : 'CASH'),
        paymentType: initialPaymentType ?? 'cash',
        bankAccountId: initialBankAccountId,
        bankName: initialBankName,
        accountNumber: initialAccountNumber,
        transactionRef: initialTransactionRef,
        note: initialNote ?? 'Opening Balance / Initial Entry',
      );
    }

    return personId;
  }

  /// Update person details
  static Future<void> updatePerson(
    int personId, {
    required String name,
    String? phone,
    String? address,
    required String type,
    String? notes,
  }) async {
    await DatabaseHelper.instance.updateSync(
      'qarza_persons',
      {
        'name': name.trim(),
        'phone': phone?.trim(),
        'address': address?.trim(),
        'type': type,
        'notes': notes?.trim(),
      },
      where: 'id = ?',
      whereArgs: [personId],
    );
  }

  /// Soft delete person and their transactions
  static Future<void> deletePerson(int personId) async {
    final txs = await getTransactions(personId);
    for (final tx in txs) {
      final txId = tx['id'] as int?;
      if (txId != null) {
        await deleteTransaction(txId);
      }
    }
    await DatabaseHelper.instance.deleteSync(
      'qarza_persons',
      where: 'id = ?',
      whereArgs: [personId],
    );
  }

  /// Fetch all transactions for a person
  static Future<List<Map<String, dynamic>>> getTransactions(
    int personId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String whereClause = 'person_id = ? AND is_deleted = 0';
    List<dynamic> whereArgs = [personId];

    if (startDate != null) {
      whereClause += ' AND date >= ?';
      whereArgs.add(startDate.toIso8601String().split('T')[0]);
    }

    if (endDate != null) {
      whereClause += ' AND date <= ?';
      whereArgs.add(endDate.toIso8601String().split('T')[0]);
    }

    return await db.query(
      'qarza_transactions',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'date ASC, id ASC',
    );
  }

  /// Insert a new transaction (GIVEN, GIVEN_RETURN, TAKEN, TAKEN_RETURN)
  static Future<int> insertTransaction({
    required int businessId,
    required int personId,
    required String type, // 'GIVEN', 'GIVEN_RETURN', 'TAKEN', 'TAKEN_RETURN'
    required double amount,
    required String date,
    String paymentMethod = 'CASH',
    String paymentType = 'cash', // 'cash' | 'bank'
    int? bankAccountId,
    String? bankName,
    String? accountNumber,
    String? transactionRef,
    String? note,
  }) async {
    final isBank = paymentType.toLowerCase() == 'bank' || paymentMethod.toUpperCase() == 'BANK';
    final pType = isBank ? 'bank' : 'cash';
    final pMethod = isBank ? 'BANK' : 'CASH';

    final txId = await DatabaseHelper.instance.insertSync('qarza_transactions', {
      'business_id': businessId,
      'person_id': personId,
      'type': type,
      'amount': amount,
      'date': date,
      'payment_method': pMethod,
      'payment_type': pType,
      'bank_account_id': isBank ? bankAccountId : null,
      'bank_name': isBank ? bankName : null,
      'account_number': isBank ? accountNumber : null,
      'transaction_ref': isBank ? transactionRef : null,
      'note': note?.trim(),
    });

    if (isBank && bankAccountId != null) {
      final db = await DatabaseHelper.instance.database;
      final person = await getPersonById(personId);
      final personName = person?['name'] ?? 'Person #$personId';

      final bool isOutflow = type == 'GIVEN' || type == 'TAKEN_RETURN';
      final String bankTxType = isOutflow ? 'WITHDRAWAL' : 'DEPOSIT';

      String actionLabel = 'Loan';
      if (type == 'GIVEN') actionLabel = 'Loan Given to';
      if (type == 'GIVEN_RETURN') actionLabel = 'Loan Return from';
      if (type == 'TAKEN') actionLabel = 'Loan Taken from';
      if (type == 'TAKEN_RETURN') actionLabel = 'Loan Repaid to';

      await DatabaseHelper.instance.insertSync('bank_transactions', {
        'business_id': businessId,
        'account_id': bankAccountId,
        'type': bankTxType,
        'amount': amount,
        'transaction_date': date,
        'description': 'Qarza ($actionLabel $personName)${note != null && note.isNotEmpty ? ' - $note' : ''}',
        'created_at': DateTime.now().toIso8601String(),
      });

      final bankRes = await db.query('bank_accounts', where: 'id = ?', whereArgs: [bankAccountId], limit: 1);
      if (bankRes.isNotEmpty) {
        final currentBal = (bankRes.first['balance'] as num?)?.toDouble() ?? 0.0;
        final newBal = isOutflow ? (currentBal - amount) : (currentBal + amount);
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': newBal,
        }, where: 'id = ?', whereArgs: [bankAccountId]);
      }
    }

    return txId;
  }

  /// Update an existing transaction
  static Future<void> updateTransaction(
    int transactionId, {
    required String type,
    required double amount,
    required String date,
    String paymentMethod = 'CASH',
    String paymentType = 'cash',
    int? bankAccountId,
    String? bankName,
    String? accountNumber,
    String? transactionRef,
    String? note,
  }) async {
    final isBank = paymentType.toLowerCase() == 'bank' || paymentMethod.toUpperCase() == 'BANK';
    await DatabaseHelper.instance.updateSync(
      'qarza_transactions',
      {
        'type': type,
        'amount': amount,
        'date': date,
        'payment_method': isBank ? 'BANK' : 'CASH',
        'payment_type': isBank ? 'bank' : 'cash',
        'bank_account_id': isBank ? bankAccountId : null,
        'bank_name': isBank ? bankName : null,
        'account_number': isBank ? accountNumber : null,
        'transaction_ref': isBank ? transactionRef : null,
        'note': note?.trim(),
      },
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  /// Soft delete a transaction and revert bank balance if applicable
  static Future<void> deleteTransaction(int transactionId) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.query('qarza_transactions', where: 'id = ?', whereArgs: [transactionId], limit: 1);
    if (res.isNotEmpty) {
      final tx = res.first;
      final int? bankAccountId = tx['bank_account_id'] as int?;
      final double amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      final String type = tx['type']?.toString().toUpperCase() ?? '';

      if (bankAccountId != null && amount > 0) {
        final bool wasOutflow = type == 'GIVEN' || type == 'TAKEN_RETURN';
        final bankRes = await db.query('bank_accounts', where: 'id = ?', whereArgs: [bankAccountId], limit: 1);
        if (bankRes.isNotEmpty) {
          final currentBal = (bankRes.first['balance'] as num?)?.toDouble() ?? 0.0;
          // Reversal: if was outflow, add back; if was inflow, subtract
          final newBal = wasOutflow ? (currentBal + amount) : (currentBal - amount);
          await DatabaseHelper.instance.updateSync('bank_accounts', {
            'balance': newBal,
          }, where: 'id = ?', whereArgs: [bankAccountId]);
        }
      }
    }

    await DatabaseHelper.instance.deleteSync(
      'qarza_transactions',
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  /// Get overall business dashboard statistics for Qarza
  static Future<Map<String, double>> getOverallSummary(int businessId) async {
    final db = await DatabaseHelper.instance.database;

    final res = await db.rawQuery('''
      SELECT 
        COALESCE(SUM(CASE WHEN t.type = 'GIVEN' THEN t.amount ELSE 0 END), 0.0) AS total_given,
        COALESCE(SUM(CASE WHEN t.type = 'GIVEN_RETURN' THEN t.amount ELSE 0 END), 0.0) AS total_given_return,
        COALESCE(SUM(CASE WHEN t.type = 'TAKEN' THEN t.amount ELSE 0 END), 0.0) AS total_taken,
        COALESCE(SUM(CASE WHEN t.type = 'TAKEN_RETURN' THEN t.amount ELSE 0 END), 0.0) AS total_taken_return
      FROM qarza_transactions t
      JOIN qarza_persons p ON t.person_id = p.id
      WHERE p.business_id = ? AND t.is_deleted = 0 AND p.is_deleted = 0
    ''', [businessId]);

    if (res.isEmpty) {
      return {
        'total_given': 0.0,
        'total_given_return': 0.0,
        'net_given': 0.0,
        'total_taken': 0.0,
        'total_taken_return': 0.0,
        'net_taken': 0.0,
      };
    }

    final row = res.first;
    final totalGiven = (row['total_given'] as num?)?.toDouble() ?? 0.0;
    final totalGivenReturn = (row['total_given_return'] as num?)?.toDouble() ?? 0.0;
    final totalTaken = (row['total_taken'] as num?)?.toDouble() ?? 0.0;
    final totalTakenReturn = (row['total_taken_return'] as num?)?.toDouble() ?? 0.0;

    return {
      'total_given': totalGiven,
      'total_given_return': totalGivenReturn,
      'net_given': totalGiven - totalGivenReturn, // Total Receivable
      'total_taken': totalTaken,
      'total_taken_return': totalTakenReturn, // Total Payable
      'net_taken': totalTaken - totalTakenReturn,
    };
  }
}
