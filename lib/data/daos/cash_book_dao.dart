import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';

class CashBookDao {
  /// ==========================
  /// INTERNAL HELPERS
  /// ==========================
  static DateTime _startOfDay(DateTime d) {
    return DateTime(d.year, d.month, d.day);
  }

  static DateTime _endOfDay(DateTime d) {
    return DateTime(d.year, d.month, d.day, 23, 59, 59, 999);
  }

  /// ==========================
  /// SUMMARY (IN / OUT / BAL / CASH IN HAND / BANK)
  /// ==========================
  static Future<Map<String, dynamic>> getSummary({
    required int businessId,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['c.business_id = ?'];
    final args = <Object?>[businessId];

    if (from != null) {
      where.add('c.created_at >= ?');
      args.add(_startOfDay(from).toIso8601String());
    }

    if (to != null) {
      where.add('c.created_at <= ?');
      args.add(_endOfDay(to).toIso8601String());
    }

    final res = await db.rawQuery('''
      SELECT
        ROUND(IFNULL(SUM(CASE WHEN c.type = 'in' THEN c.amount END), 0), 4) AS cash_in,
        ROUND(IFNULL(SUM(CASE WHEN c.type = 'out' THEN c.amount END), 0), 4) AS cash_out
      FROM cash_entries c
      LEFT JOIN transactions t ON t.id = c.transaction_id
      WHERE c.is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
    ''', args);

    final cashIn = (res.first['cash_in'] as num).toDouble();
    final cashOut = (res.first['cash_out'] as num).toDouble();

    // 1. Current Cash In Hand (overall physical cash balance)
    final cashInHandRes = await db.rawQuery('''
      SELECT ROUND(IFNULL(SUM(
        CASE
          WHEN c.type = 'in' THEN c.amount
          WHEN c.type = 'out' THEN -c.amount
        END
      ), 0), 4) AS cash_in_hand
      FROM cash_entries c
      LEFT JOIN payment_details pd ON pd.id = c.payment_detail_id
      WHERE c.is_deleted = 0 AND c.business_id = ?
        AND (pd.payment_type = 'cash' OR pd.payment_type IS NULL)
    ''', [businessId]);
    final cashInHand = (cashInHandRes.first['cash_in_hand'] as num?)?.toDouble() ?? 0.0;

    // 2. Synchronize bank cash_entries into bank_transactions if any are missing
    try {
      final bankCashEntries = await db.rawQuery('''
        SELECT 
          c.id AS cash_entry_id,
          c.transaction_id,
          c.type AS flow_type,
          c.amount,
          c.created_at,
          c.source,
          pd.bank_name,
          pd.account,
          pd.transaction_ref,
          t.bill_no,
          p.name AS party_name
        FROM cash_entries c
        JOIN payment_details pd ON pd.id = c.payment_detail_id
        LEFT JOIN transactions t ON t.id = c.transaction_id
        LEFT JOIN parties p ON p.id = t.party_id
        WHERE c.is_deleted = 0 AND c.business_id = ? AND pd.payment_type = 'bank'
      ''', [businessId]);

      final allBankAccounts = await db.query(
        'bank_accounts',
        where: 'is_deleted = 0 AND business_id = ?',
        whereArgs: [businessId],
      );

      for (final ce in bankCashEntries) {
        final double amount = (ce['amount'] as num).toDouble();
        final String flowType = ce['flow_type']?.toString() ?? 'in';
        final String bankTxType = flowType == 'in' ? 'DEPOSIT' : 'WITHDRAWAL';
        final String? bName = ce['bank_name']?.toString();
        final String? bAcc = ce['account']?.toString();
        final String date = ce['created_at']?.toString() ?? DateTime.now().toIso8601String();
        final String billNo = ce['bill_no']?.toString() ?? '';
        final String party = ce['party_name']?.toString() ?? '';
        final String ref = ce['transaction_ref']?.toString() ?? '';

        Map<String, dynamic>? matchedAcc;
        if (bAcc != null && bAcc.isNotEmpty) {
          matchedAcc = allBankAccounts.firstWhere(
            (a) => a['account_number']?.toString() == bAcc,
            orElse: () => {},
          );
        }
        if ((matchedAcc == null || matchedAcc.isEmpty) && bName != null && bName.isNotEmpty) {
          matchedAcc = allBankAccounts.firstWhere(
            (a) => (a['bank_name']?.toString().toLowerCase() ?? '') == bName.toLowerCase(),
            orElse: () => {},
          );
        }
        if ((matchedAcc == null || matchedAcc.isEmpty) && allBankAccounts.isNotEmpty) {
          matchedAcc = allBankAccounts.first;
        }

        if (matchedAcc != null && matchedAcc.isNotEmpty) {
          final int accId = (matchedAcc['id'] as num).toInt();
          
          final existing = await db.query(
            'bank_transactions',
            where: 'account_id = ? AND amount = ? AND type = ? AND transaction_date = ? AND is_deleted = 0',
            whereArgs: [accId, amount, bankTxType, date],
            limit: 1,
          );

          if (existing.isEmpty) {
            String desc = '';
            if (billNo.isNotEmpty) desc = 'Bill #$billNo';
            if (party.isNotEmpty) desc = desc.isNotEmpty ? '$desc ($party)' : party;
            if (ref.isNotEmpty && desc.isEmpty) desc = ref;
            if (desc.isEmpty) desc = bankTxType == 'DEPOSIT' ? 'Deposit' : 'Withdrawal';

            await db.insert('bank_transactions', {
              'business_id': businessId,
              'account_id': accId,
              'type': bankTxType,
              'amount': amount,
              'transaction_date': date,
              'description': desc,
              'created_at': DateTime.now().toIso8601String(),
              'is_synced': 0,
              'is_deleted': 0,
            });
          }
        }
      }
    } catch (_) {}

    // 3. Load all reconciled bank accounts and total bank balance
    final bankAccounts = await BankAccountDao.getAllAccounts(businessId);
    final totalBankBalance = bankAccounts.fold<double>(
      0.0,
      (sum, acc) => sum + ((acc['balance'] as num?)?.toDouble() ?? 0.0),
    );

    return {
      'in': cashIn,
      'out': cashOut,
      'balance': cashIn - cashOut,
      'cash_in_hand': cashInHand,
      'bank_balance': totalBankBalance,
      'bank_accounts': bankAccounts,
    };
  }

  /// ==========================
  /// CASH ENTRIES (FILTERABLE)
  /// ==========================
  static Future<List<Map<String, dynamic>>> getEntries({
    required int businessId,
    String? type, // in | out
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await DatabaseHelper.instance.database;

    final where = <String>['ce.business_id = ?'];
    final args = <Object?>[businessId];

    if (type != null) {
      where.add('ce.type = ?');
      args.add(type);
    }

    if (from != null) {
      where.add('ce.created_at >= ?');
      args.add(_startOfDay(from).toIso8601String());
    }

    if (to != null) {
      where.add('ce.created_at <= ?');
      args.add(_endOfDay(to).toIso8601String());
    }

    final raw = await db.rawQuery('''
      SELECT
        ce.id,
        ce.voucher_id,
        ce.type,
        ce.amount,
        ce.created_at,
        ce.source,
        COALESCE(ce.note, pd.note) AS note,
        t.type AS transaction_type,
        t.bill_no,
        t.total AS bill_total,
        t.created_at AS bill_date,
        p.name AS party_name,
        pd.payment_type,
        pd.bank_name,
        pd.account,
        pd.transaction_ref
      FROM cash_entries ce
      LEFT JOIN transactions t ON t.id = ce.transaction_id
      LEFT JOIN parties p ON p.id = t.party_id
      LEFT JOIN payment_details pd ON pd.id = ce.payment_detail_id
      WHERE ce.is_deleted = 0 ${where.isNotEmpty ? 'AND ${where.join(' AND ')}' : ''}
      ORDER BY ce.created_at DESC
    ''', args);

    final List<Map<String, dynamic>> consolidated = [];
    final Map<String, Map<String, dynamic>> voucherGroups = {};

    for (final row in raw) {
      final String? voucherId = row['voucher_id'] as String?;
      if (voucherId != null && voucherId.isNotEmpty) {
        final double itemAmt = (row['amount'] as num?)?.toDouble() ?? 0.0;
        final double itemBillTotal = (row['bill_total'] as num?)?.toDouble() ?? 0.0;
        final String? itemBillNo = row['bill_no'] as String?;
        final dynamic itemBillDate = row['bill_date'] ?? row['created_at'];

        final billDisplay = itemBillNo ?? (itemBillTotal == 0 ? 'Advance / Excess' : 'Invoice #${row['id']}');

        if (!voucherGroups.containsKey(voucherId)) {
          final group = Map<String, dynamic>.from(row);
          group['is_lump_sum'] = true;
          group['amount'] = itemAmt;
          group['settlement_items'] = <Map<String, dynamic>>[
            {
              'bill_no': billDisplay,
              'paid_amount': itemAmt,
              'bill_total': itemBillTotal,
              'bill_date': itemBillDate,
            }
          ];
          voucherGroups[voucherId] = group;
          consolidated.add(group);
        } else {
          final group = voucherGroups[voucherId]!;
          group['amount'] = ((group['amount'] as num?)?.toDouble() ?? 0.0) + itemAmt;
          (group['settlement_items'] as List<Map<String, dynamic>>).add({
            'bill_no': billDisplay,
            'paid_amount': itemAmt,
            'bill_total': itemBillTotal,
            'bill_date': itemBillDate,
          });
        }
      } else {
        final single = Map<String, dynamic>.from(row);
        single['is_lump_sum'] = false;
        consolidated.add(single);
      }
    }

    return consolidated;
  }

  /// ==========================
  /// RECORD DIRECT ENTRY (OWN CASH / BANK)
  /// ==========================
  static Future<void> recordDirectEntry({
    required int businessId,
    required String type, // 'in' or 'out'
    required double amount,
    required bool isBank,
    Map<String, dynamic>? bankAccount,
    String? manualBankName,
    String? manualAccountNumber,
    String? note,
    DateTime? date,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final entryDate = (date ?? DateTime.now()).toIso8601String();

    await db.transaction((txn) async {
      final txId = await DatabaseHelper.instance.insertSync('transactions', {
        'business_id': businessId,
        'type': 'cash',
        'total': amount,
        'bill_no': note?.isNotEmpty == true ? note : (type == 'in' ? 'Direct Inflow' : 'Direct Outflow'),
        'created_at': entryDate,
        'transaction_date': entryDate,
      }, executor: txn);

      final pdId = await DatabaseHelper.instance.insertSync('payment_details', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_type': isBank ? 'bank' : 'cash',
        'bank_name': isBank ? (bankAccount != null ? bankAccount['bank_name'] : manualBankName) : null,
        'account': isBank ? (bankAccount != null ? bankAccount['account_number'] : manualAccountNumber) : null,
        'transaction_ref': note,
        'payment_date': entryDate,
        'created_at': now,
        'source': 'direct',
        'note': note,
      }, executor: txn);

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_detail_id': pdId,
        'type': type,
        'amount': amount,
        'created_at': entryDate,
        'source': 'direct',
        'note': note,
      }, executor: txn);

      if (isBank && bankAccount != null) {
        final int accountId = (bankAccount['id'] as num).toInt();
        final bankType = type == 'in' ? 'DEPOSIT' : 'WITHDRAWAL';
        
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': accountId,
          'type': bankType,
          'amount': amount,
          'transaction_date': entryDate,
          'description': note ?? (type == 'in' ? 'Direct Deposit' : 'Direct Withdrawal'),
          'created_at': now,
        }, executor: txn);

        final currentBalance = (bankAccount['balance'] as num?)?.toDouble() ?? 0.0;
        final newBalance = type == 'in' ? (currentBalance + amount) : (currentBalance - amount);
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': newBalance,
        }, where: 'id = ?', whereArgs: [accountId], executor: txn);
      }
    });
  }

  /// ==========================
  /// RECORD EXPENSE ENTRY (CASH / BANK)
  /// ==========================
  static Future<void> recordExpenseEntry({
    required int businessId,
    required String title,
    required String category,
    required double amount,
    required bool isBank,
    Map<String, dynamic>? bankAccount,
    String? manualBankName,
    String? manualAccountNumber,
    String? note,
    DateTime? date,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final entryDate = (date ?? DateTime.now()).toIso8601String();

    await db.transaction((txn) async {
      // 1. Insert into expenses table
      final expenseId = await DatabaseHelper.instance.insertSync('expenses', {
        'business_id': businessId,
        'title': title,
        'category': category,
        'amount': amount,
        'note': note,
        'expense_date': entryDate,
        'created_at': now,
      }, executor: txn);

      // 2. Insert into transactions
      final txId = await DatabaseHelper.instance.insertSync('transactions', {
        'business_id': businessId,
        'type': 'cash',
        'total': amount,
        'bill_no': '$title ($category)',
        'created_at': entryDate,
        'transaction_date': entryDate,
      }, executor: txn);

      // 3. Payment details & Cash entry
      final pdId = await DatabaseHelper.instance.insertSync('payment_details', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_type': isBank ? 'bank' : 'cash',
        'bank_name': isBank ? (bankAccount != null ? bankAccount['bank_name'] : manualBankName) : null,
        'account': isBank ? (bankAccount != null ? bankAccount['account_number'] : manualAccountNumber) : null,
        'transaction_ref': note,
        'payment_date': entryDate,
        'created_at': now,
        'source': 'expense',
        'note': note,
      }, executor: txn);

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_detail_id': pdId,
        'type': 'out',
        'amount': amount,
        'created_at': entryDate,
        'source': 'expense',
        'note': note,
      }, executor: txn);

      // 4. Cash ledger table (for expense sync legacy)
      await DatabaseHelper.instance.insertSync('cash_ledger', {
        'business_id': businessId,
        'type': 'OUT',
        'source': 'EXPENSE',
        'ref_id': expenseId,
        'amount': amount,
        'date': entryDate,
        'note': title,
        'created_at': now,
      }, executor: txn);

      // 5. If Bank, record bank transaction & update balance
      if (isBank && bankAccount != null) {
        final int accountId = (bankAccount['id'] as num).toInt();
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': accountId,
          'type': 'WITHDRAWAL',
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Expense: $title ($category)${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final currentBalance = (bankAccount['balance'] as num?)?.toDouble() ?? 0.0;
        final newBalance = currentBalance - amount;
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': newBalance,
        }, where: 'id = ?', whereArgs: [accountId], executor: txn);
      }
    });
  }

  /// ==========================
  /// RECORD INVESTOR ENTRY (DEPOSIT / PAYOUT)
  /// ==========================
  static Future<void> recordInvestorEntry({
    required int businessId,
    required int investorId,
    required String investorName,
    required String type, // 'in' (deposit) or 'out' (payout/return)
    required double amount,
    required bool isBank,
    Map<String, dynamic>? bankAccount,
    String? manualBankName,
    String? manualAccountNumber,
    String? note,
    DateTime? date,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final entryDate = (date ?? DateTime.now()).toIso8601String();
    final invType = type == 'in' ? 'DEPOSIT' : 'PAYOUT';

    await db.transaction((txn) async {
      // 1. Insert into investor_transactions
      await DatabaseHelper.instance.insertSync('investor_transactions', {
        'business_id': businessId,
        'investor_id': investorId,
        'type': invType,
        'amount': amount,
        'transaction_date': entryDate,
        'note': note,
        'created_at': now,
      }, executor: txn);

      // Update investor running balance
      final double balanceChange = type == 'in' ? amount : -amount;
      await txn.rawUpdate('''
        UPDATE investors 
        SET balance = ROUND(balance + ?, 4),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
      ''', [balanceChange, now, investorId]);

      // 2. Record in transactions & cash_entries
      final txId = await DatabaseHelper.instance.insertSync('transactions', {
        'business_id': businessId,
        'type': 'cash',
        'total': amount,
        'bill_no': '$investorName (${type == 'in' ? 'Deposit' : 'Return'})',
        'created_at': entryDate,
        'transaction_date': entryDate,
      }, executor: txn);

      final pdId = await DatabaseHelper.instance.insertSync('payment_details', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_type': isBank ? 'bank' : 'cash',
        'bank_name': isBank ? (bankAccount != null ? bankAccount['bank_name'] : manualBankName) : null,
        'account': isBank ? (bankAccount != null ? bankAccount['account_number'] : manualAccountNumber) : null,
        'transaction_ref': note,
        'payment_date': entryDate,
        'created_at': now,
        'source': 'investor',
        'note': note,
      }, executor: txn);

      await DatabaseHelper.instance.insertSync('cash_entries', {
        'business_id': businessId,
        'transaction_id': txId,
        'payment_detail_id': pdId,
        'type': type,
        'amount': amount,
        'created_at': entryDate,
        'source': 'investor',
        'note': note,
      }, executor: txn);

      // 3. If Bank, update bank account
      if (isBank && bankAccount != null) {
        final int accountId = (bankAccount['id'] as num).toInt();
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': accountId,
          'type': invType,
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Investor ${type == 'in' ? 'Deposit' : 'Payout'}: $investorName${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final currentBalance = (bankAccount['balance'] as num?)?.toDouble() ?? 0.0;
        final newBalance = type == 'in' ? (currentBalance + amount) : (currentBalance - amount);
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': newBalance,
        }, where: 'id = ?', whereArgs: [accountId], executor: txn);
      }
    });
  }

  /// ==========================
  /// RECORD PARTY SETTLEMENT (CUSTOMER / SUPPLIER)
  /// ==========================
  static Future<void> recordPartyEntry({
    required int businessId,
    required int partyId,
    required String partyName,
    required bool isCustomer,
    required double amount,
    required bool isBank,
    Map<String, dynamic>? bankAccount,
    String? manualBankName,
    String? manualAccountNumber,
    String? note,
    DateTime? date,
  }) async {
    // Settle in party ledger (updates balance, FIFO bills / advance, cash_entries, payment_details)
    await PartyDao.settleAmount(
      partyId: partyId,
      amount: amount,
      isCustomer: isCustomer,
      paymentType: isBank ? 'bank' : 'cash',
      paymentDate: date,
      bankName: isBank ? (bankAccount != null ? bankAccount['bank_name'] : manualBankName) : null,
      account: isBank ? (bankAccount != null ? bankAccount['account_number'] : manualAccountNumber) : null,
      ref: note,
      bankAccountId: isBank && bankAccount != null ? (bankAccount['id'] as num).toInt() : null,
      note: note,
    );
  }

  /// ==========================
  /// RECORD ACCOUNT TRANSFER (CASH <-> BANK, BANK <-> BANK)
  /// ==========================
  static Future<void> recordTransfer({
    required int businessId,
    required String transferType, // 'cash_to_bank' | 'bank_to_cash' | 'bank_to_bank'
    required double amount,
    int? fromBankAccountId,
    int? toBankAccountId,
    String? note,
    DateTime? date,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final now = DateTime.now().toIso8601String();
    final entryDate = (date ?? DateTime.now()).toIso8601String();

    await db.transaction((txn) async {
      if (transferType == 'cash_to_bank') {
        if (toBankAccountId == null) throw Exception('Target bank account is required');

        final bankRes = await txn.query(
          'bank_accounts',
          where: 'id = ? AND is_deleted = 0',
          whereArgs: [toBankAccountId],
          limit: 1,
        );
        final bankName = bankRes.isNotEmpty ? (bankRes.first['bank_name'] as String? ?? 'Bank') : 'Bank';
        final bankAccNo = bankRes.isNotEmpty ? (bankRes.first['account_number'] as String? ?? '') : '';

        // 1. Transaction & Cash Entry (Physical cash goes OUT)
        final txId = await DatabaseHelper.instance.insertSync('transactions', {
          'business_id': businessId,
          'type': 'cash',
          'total': amount,
          'bill_no': 'Transfer: Cash -> $bankName',
          'created_at': entryDate,
          'transaction_date': entryDate,
        }, executor: txn);

        final pdId = await DatabaseHelper.instance.insertSync('payment_details', {
          'business_id': businessId,
          'transaction_id': txId,
          'payment_type': 'cash',
          'bank_name': bankName,
          'account': bankAccNo,
          'transaction_ref': note ?? 'Deposit to $bankName ($bankAccNo)',
          'payment_date': entryDate,
          'created_at': now,
          'source': 'transfer',
          'note': note,
        }, executor: txn);

        await DatabaseHelper.instance.insertSync('cash_entries', {
          'business_id': businessId,
          'transaction_id': txId,
          'payment_detail_id': pdId,
          'type': 'out',
          'amount': amount,
          'created_at': entryDate,
          'source': 'transfer',
          'note': note,
        }, executor: txn);

        // 2. Bank Transaction & Balance Update (Bank receives DEPOSIT)
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': toBankAccountId,
          'type': 'DEPOSIT',
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Cash Deposit from Cash in Hand${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final currentBal = bankRes.isNotEmpty ? ((bankRes.first['balance'] as num?)?.toDouble() ?? 0.0) : 0.0;
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': currentBal + amount,
        }, where: 'id = ?', whereArgs: [toBankAccountId], executor: txn);

      } else if (transferType == 'bank_to_cash') {
        if (fromBankAccountId == null) throw Exception('Source bank account is required');

        final bankRes = await txn.query(
          'bank_accounts',
          where: 'id = ? AND is_deleted = 0',
          whereArgs: [fromBankAccountId],
          limit: 1,
        );
        final bankName = bankRes.isNotEmpty ? (bankRes.first['bank_name'] as String? ?? 'Bank') : 'Bank';
        final bankAccNo = bankRes.isNotEmpty ? (bankRes.first['account_number'] as String? ?? '') : '';

        // 1. Transaction & Cash Entry (Physical cash comes IN)
        final txId = await DatabaseHelper.instance.insertSync('transactions', {
          'business_id': businessId,
          'type': 'cash',
          'total': amount,
          'bill_no': 'Transfer: $bankName -> Cash',
          'created_at': entryDate,
          'transaction_date': entryDate,
        }, executor: txn);

        final pdId = await DatabaseHelper.instance.insertSync('payment_details', {
          'business_id': businessId,
          'transaction_id': txId,
          'payment_type': 'cash',
          'bank_name': bankName,
          'account': bankAccNo,
          'transaction_ref': note ?? 'Withdrawal from $bankName ($bankAccNo)',
          'payment_date': entryDate,
          'created_at': now,
          'source': 'transfer',
          'note': note,
        }, executor: txn);

        await DatabaseHelper.instance.insertSync('cash_entries', {
          'business_id': businessId,
          'transaction_id': txId,
          'payment_detail_id': pdId,
          'type': 'in',
          'amount': amount,
          'created_at': entryDate,
          'source': 'transfer',
          'note': note,
        }, executor: txn);

        // 2. Bank Transaction & Balance Update (Bank records WITHDRAWAL)
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': fromBankAccountId,
          'type': 'WITHDRAWAL',
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Cash Withdrawal to Cash in Hand${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final currentBal = bankRes.isNotEmpty ? ((bankRes.first['balance'] as num?)?.toDouble() ?? 0.0) : 0.0;
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': currentBal - amount,
        }, where: 'id = ?', whereArgs: [fromBankAccountId], executor: txn);

      } else if (transferType == 'bank_to_bank') {
        if (fromBankAccountId == null || toBankAccountId == null) {
          throw Exception('Both source and destination bank accounts are required');
        }
        if (fromBankAccountId == toBankAccountId) {
          throw Exception('Source and destination bank accounts cannot be the same');
        }

        final fromRes = await txn.query(
          'bank_accounts',
          where: 'id = ? AND is_deleted = 0',
          whereArgs: [fromBankAccountId],
          limit: 1,
        );
        final toRes = await txn.query(
          'bank_accounts',
          where: 'id = ? AND is_deleted = 0',
          whereArgs: [toBankAccountId],
          limit: 1,
        );

        final fromName = fromRes.isNotEmpty ? (fromRes.first['bank_name'] as String? ?? 'Bank A') : 'Bank A';
        final toName = toRes.isNotEmpty ? (toRes.first['bank_name'] as String? ?? 'Bank B') : 'Bank B';

        // 1. From Bank (WITHDRAWAL)
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': fromBankAccountId,
          'type': 'WITHDRAWAL',
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Transfer to $toName${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final fromBal = fromRes.isNotEmpty ? ((fromRes.first['balance'] as num?)?.toDouble() ?? 0.0) : 0.0;
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': fromBal - amount,
        }, where: 'id = ?', whereArgs: [fromBankAccountId], executor: txn);

        // 2. To Bank (DEPOSIT)
        await DatabaseHelper.instance.insertSync('bank_transactions', {
          'business_id': businessId,
          'account_id': toBankAccountId,
          'type': 'DEPOSIT',
          'amount': amount,
          'transaction_date': entryDate,
          'description': 'Transfer from $fromName${note != null && note.isNotEmpty ? ' - $note' : ''}',
          'created_at': now,
        }, executor: txn);

        final toBal = toRes.isNotEmpty ? ((toRes.first['balance'] as num?)?.toDouble() ?? 0.0) : 0.0;
        await DatabaseHelper.instance.updateSync('bank_accounts', {
          'balance': toBal + amount,
        }, where: 'id = ?', whereArgs: [toBankAccountId], executor: txn);
      }
    });
  }
}
