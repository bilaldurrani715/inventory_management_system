import 'package:intl/intl.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/data/models/edit_item_row.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/product_materials_dao.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';

class TransactionDao {
  /// ==============================
  /// CREATE TRANSACTION
  /// ==============================
  static Future<int> createTransaction({
    DatabaseExecutor? db,
    required int businessId,
    int? partyId,
    required String type,
    required double total,
    double discount = 0.0,
    double discountPercent = 0.0,
    String? billNo,
    String? salesman,
    String? vehicleNo,
    String saleMode = 'DIRECT',
    String saleStatus = 'COMPLETED',
    DateTime? transactionDate,
    int isReturn = 0,
    String saleChannel = 'WHOLESALE',
    String? customerDetails,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return DatabaseHelper.instance.insertSync('transactions', {
      'business_id': businessId,
      'party_id': partyId,
      'type': type,
      'total': total,
      'discount': discount,
      'discount_percent': discountPercent,
      'bill_no': billNo,
      'salesman': salesman,
      'vehicle_no': vehicleNo,
      'sale_mode': saleMode,
      'sale_status': saleStatus,
      'sale_channel': saleChannel,
      'customer_details': customerDetails,
      'transaction_date': transactionDate?.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
      'is_return': isReturn,
    }, executor: executor);
  }

  static Future<List<Map<String, dynamic>>> fetchInvoiceItemsFromBatch(
    int transactionId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.rawQuery(
      '''
    SELECT 
      ti.quantity,
      ti.base_quantity,
      ti.sale_unit,
      ti.base_unit,
      ti.price,
      ti.product_id,
      ti.serial_no,
      ti.custom_attributes,
      p.name as product_name,
      sb.container_no,
      sb.vehicle_no,
      sb.purchase_rate,
      sb.supplier_id
    FROM transaction_items ti
    LEFT JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE ti.transaction_id = ? AND ti.is_deleted = 0
  ''',
      [transactionId],
    );

    return result;
  }

  Future<List<Map<String, dynamic>>> fetchBills({
    required int partyId,
    String? fromDate,
    String? toDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String where = 'party_id = ?';
    List<dynamic> args = [partyId];

    if (fromDate != null && toDate != null) {
      where +=
          ' AND date(COALESCE(transaction_date, created_at)) BETWEEN date(?) AND date(?)';
      args.addAll([fromDate, toDate]);
    }

    return await db.rawQuery('''
    SELECT 
      id,
      bill_no,
      type,
      total,
      discount,
      discount_percent,
      salesman,
      customer_details,
      COALESCE(transaction_date, created_at) as created_at
    FROM transactions
    WHERE $where AND is_deleted = 0
    ORDER BY datetime(COALESCE(transaction_date, created_at)) ASC
  ''', args);
  }

  static Future<List<Map<String, dynamic>>> getTransactionCharges(
    int transactionId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return db.query(
      'transaction_charges',
      where: 'transaction_id = ? AND (is_deleted = 0 OR is_deleted IS NULL)',
      whereArgs: [transactionId],
    );
  }

  static Future<List<Map<String, dynamic>>> fetchBillItems(
    int transactionId,
  ) async {
    final db = await DatabaseHelper.instance.database;

    return await db.rawQuery(
      '''
    SELECT 
      p.name as product_name,
      p.unit as product_unit,
      p.sub_unit as product_sub_unit,
      i.quantity,
      i.base_quantity,
      i.sale_unit,
      i.base_unit,
      i.price,
      i.product_id,
      i.serial_no,
      i.custom_attributes,
      sb.container_no
    FROM transaction_items i
    LEFT JOIN products p ON p.id = i.product_id
    LEFT JOIN stock_batches sb ON sb.id = i.batch_id
    WHERE i.transaction_id = ? AND i.is_deleted = 0
  ''',
      [transactionId],
    );
  }

  Future<Map<String, dynamic>?> fetchPaymentDetail(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    final result = await db.query(
      'payment_details',
      where: 'transaction_id = ?',
      whereArgs: [transactionId],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  static DateTime _parseDateSafe(dynamic raw) {
    if (raw == null) return DateTime.fromMillisecondsSinceEpoch(0);
    final str = raw.toString().trim();
    if (str.isEmpty) return DateTime.fromMillisecondsSinceEpoch(0);
    return DateTime.tryParse(str)?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  static String _calendarDayKey(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  static Future<List<Map<String, dynamic>>> fetchPartyLedger({
    required int partyId,
    required String partyType,
  }) async {
    final db = await DatabaseHelper.instance.database;

    // 🔹 Real invoices / bills (sale / purchase)
    final txRaw = await db.rawQuery(
      '''
    SELECT 
      t.id,
      t.bill_no,
      t.type,
      t.total,
      t.discount,
      t.discount_percent,
      t.is_return,
      t.salesman,
      t.vehicle_no,
      t.customer_details,
      COALESCE(t.transaction_date, t.created_at) as created_at,
      t.created_at as actual_created_at,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'labour') AS labour_charge,
      (SELECT IFNULL(SUM(amount), 0) FROM transaction_charges WHERE transaction_id = t.id AND charge_type = 'transport') AS transport_charge,
      'transaction' as entry_type
    FROM transactions t
    WHERE t.party_id = ?
      AND t.type IN ('sale','purchase')
      AND t.is_deleted = 0
  ''',
      [partyId],
    );

    final tx = txRaw.map((r) => Map<String, dynamic>.from(r)).toList();

    // 🔹 Payments from cash_entries (consolidating lump sum vouchers)
    final cashRaw = await db.rawQuery(
      '''
  SELECT 
  ce.transaction_id as id,
  ce.id as cash_entry_id,
  ce.voucher_id,
  ce.source,
  t.bill_no,
  t.total as bill_total,
  COALESCE(t.transaction_date, t.created_at) as bill_date,
  ce.type,
  ce.amount as total,
  COALESCE(pd.payment_date, ce.created_at) as payment_date,
  ce.created_at as actual_created_at,
  pd.payment_type,
  pd.bank_name,
  pd.account,
  pd.transaction_ref,
  COALESCE(ce.note, pd.note) as note,

  'cash' as entry_type

FROM cash_entries ce

LEFT JOIN transactions t 
  ON t.id = ce.transaction_id

LEFT JOIN payment_details pd 
  ON pd.id = ce.payment_detail_id

WHERE t.party_id = ?
  AND ce.is_deleted = 0
  AND t.is_deleted = 0
''',
      [partyId],
    );

    final List<Map<String, dynamic>> cash = [];
    final Map<String, Map<String, dynamic>> voucherGroups = {};

    for (final row in cashRaw) {
      final String? voucherId = row['voucher_id'] as String?;
      if (voucherId != null && voucherId.isNotEmpty) {
        final double itemAmt = (row['total'] as num?)?.toDouble() ?? 0.0;
        final double itemBillTotal = (row['bill_total'] as num?)?.toDouble() ?? 0.0;
        final String? itemBillNo = row['bill_no'] as String?;
        final dynamic itemBillDate = row['bill_date'] ?? row['payment_date'];
        final int? itemTxId = (row['id'] as num?)?.toInt();

        final billDisplay = (itemBillNo != null && itemBillNo.trim().isNotEmpty)
            ? itemBillNo.trim()
            : (itemBillTotal == 0 ? 'Advance / Excess' : 'Invoice #$itemTxId');

        if (!voucherGroups.containsKey(voucherId)) {
          final group = Map<String, dynamic>.from(row);
          group['is_lump_sum'] = true;
          group['total'] = itemAmt;
          group['settlement_items'] = <Map<String, dynamic>>[
            {
              'transaction_id': itemTxId,
              'bill_no': billDisplay,
              'paid_amount': itemAmt,
              'bill_total': itemBillTotal,
              'bill_date': itemBillDate,
            }
          ];
          voucherGroups[voucherId] = group;
          cash.add(group);
        } else {
          final group = voucherGroups[voucherId]!;
          group['total'] = ((group['total'] as num?)?.toDouble() ?? 0.0) + itemAmt;
          (group['settlement_items'] as List<Map<String, dynamic>>).add({
            'transaction_id': itemTxId,
            'bill_no': billDisplay,
            'paid_amount': itemAmt,
            'bill_total': itemBillTotal,
            'bill_date': itemBillDate,
          });
        }
      } else {
        final single = Map<String, dynamic>.from(row);
        single['is_lump_sum'] = false;
        cash.add(single);
      }
    }

    for (final group in voucherGroups.values) {
      final items = group['settlement_items'] as List<Map<String, dynamic>>;
      final billNums = items
          .map((it) => it['bill_no']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      group['settled_bill_numbers'] = billNums;
      if (billNums.length == 1) {
        final b = billNums.first;
        group['bill_no'] = b == 'Advance / Excess' ? 'Advance' : b;
      } else if (billNums.length > 1) {
        group['bill_no'] = billNums
            .map((b) => b == 'Advance / Excess' ? 'Adv' : '#$b')
            .join(', ');
      } else {
        group['bill_no'] = 'On Account';
      }
    }

    // Build map of invoice date/sort times so same-day payments never sort before the invoice they settle
    final Map<int, DateTime> txEffectiveTime = {};
    final List<Map<String, dynamic>> openingEntries = [];
    final List<Map<String, dynamic>> regularEntries = [];

    for (final t in tx) {
      if (t['bill_no'] == 'Opening Balance') {
        openingEntries.add(t);
        continue;
      }
      DateTime eff = _parseDateSafe(t['created_at']);
      final DateTime actual = _parseDateSafe(t['actual_created_at']);
      if (eff.hour == 0 && eff.minute == 0 && eff.second == 0 && _calendarDayKey(eff) == _calendarDayKey(actual)) {
        eff = actual;
      }
      t['_sort_dt'] = eff;
      t['_sort_day'] = _calendarDayKey(eff);
      final int? txId = (t['id'] as num?)?.toInt();
      if (txId != null) {
        txEffectiveTime[txId] = eff;
      }
      regularEntries.add(t);
    }

    for (final c in cash) {
      DateTime eff = _parseDateSafe(c['payment_date'] ?? c['actual_created_at']);
      final DateTime actual = _parseDateSafe(c['actual_created_at']);
      final String dayKey = _calendarDayKey(eff);
      if (eff.hour == 0 && eff.minute == 0 && eff.second == 0 && dayKey == _calendarDayKey(actual)) {
        eff = actual;
      }

      // Ensure same-day payment against an invoice sorts right after that invoice
      final linkedIds = <int>[];
      if (c['is_lump_sum'] == true && c['settlement_items'] is List) {
        for (final it in (c['settlement_items'] as List)) {
          final tid = (it['transaction_id'] as num?)?.toInt();
          if (tid != null) linkedIds.add(tid);
        }
      } else {
        final tid = (c['id'] as num?)?.toInt();
        if (tid != null) linkedIds.add(tid);
      }

      for (final tid in linkedIds) {
        final invDt = txEffectiveTime[tid];
        if (invDt != null && _calendarDayKey(invDt) == dayKey && !eff.isAfter(invDt)) {
          eff = invDt.add(const Duration(milliseconds: 1));
        }
      }

      c['_sort_dt'] = eff;
      c['_sort_day'] = dayKey;
      regularEntries.add(c);
    }

    // Sort OLDEST -> NEWEST deterministically
    regularEntries.sort((a, b) {
      final dayCmp = (a['_sort_day'] as String).compareTo(b['_sort_day'] as String);
      if (dayCmp != 0) return dayCmp;

      final dtA = a['_sort_dt'] as DateTime;
      final dtB = b['_sort_dt'] as DateTime;
      final dtCmp = dtA.compareTo(dtB);
      if (dtCmp != 0) return dtCmp;

      int rank(Map<String, dynamic> e) {
        if (e['entry_type'] == 'transaction') {
          final isRet = (e['is_return'] as num?)?.toInt() == 1 ||
              (e['bill_no']?.toString().startsWith('RET-') ?? false);
          return isRet ? 1 : 0;
        }
        return 2;
      }

      final rCmp = rank(a).compareTo(rank(b));
      if (rCmp != 0) return rCmp;

      final actCmp = _parseDateSafe(a['actual_created_at'])
          .compareTo(_parseDateSafe(b['actual_created_at']));
      if (actCmp != 0) return actCmp;

      final idA = ((a['cash_entry_id'] ?? a['id']) as num?)?.toInt() ?? 0;
      final idB = ((b['cash_entry_id'] ?? b['id']) as num?)?.toInt() ?? 0;
      return idA.compareTo(idB);
    });

    for (final e in regularEntries) {
      e.remove('_sort_dt');
      e.remove('_sort_day');
    }

    // Opening Balance is always oldest (first in chronological order),
    // so when returning NEWEST -> OLDEST (as existing callers expect via .reversed),
    // Opening Balance sits at the very end of `chronological.reversed`.
    final chronological = [...openingEntries, ...regularEntries];
    return chronological.reversed.toList();
  }

  /// Builds a complete, chronologically ordered Customer / Supplier Balance Detail statement
  /// with full item breakdowns, charges, discounts, payment references, settled bill details,
  /// and running balances.
  static Future<Map<String, dynamic>> buildFullPartyStatement({
    required Map<String, dynamic> party,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final int partyId = party['id'] is int
        ? party['id'] as int
        : int.parse(party['id'].toString());
    final String partyType =
        (party['type']?.toString().toLowerCase() ?? 'customer');
    final bool isCustomer = partyType == 'customer';

    final currencyFmt = NumberFormat('#,##0.00', 'en_US');
    final dateColFmt = DateFormat('dd-MM-yyyy');
    final dateTimeFmt = DateFormat('dd MMM yyyy, hh:mm a');

    final rawNewestFirst = await fetchPartyLedger(
      partyId: partyId,
      partyType: partyType,
    );
    final entries = rawNewestFirst.reversed.toList(); // OLDEST -> NEWEST

    final DateTime? filterStart = startDate != null
        ? DateTime(startDate.year, startDate.month, startDate.day)
        : null;
    final DateTime? filterEnd = endDate != null
        ? DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999)
        : null;

    double initialOpeningBalance = 0.0;
    double broughtForwardBalance = 0.0;
    double runningBalance = 0.0;

    double periodDebit = 0.0;
    double periodCredit = 0.0;
    double periodPrimaryBills = 0.0; // Sales for customer, Purchases for supplier
    double periodReturns = 0.0;
    double periodPayments = 0.0;
    double periodContra = 0.0;
    double periodRefunds = 0.0;

    final List<Map<String, dynamic>> ledgerRows = [];
    final List<Map<String, dynamic>> invoicesInPeriod = [];
    final List<Map<String, dynamic>> paymentsInPeriod = [];

    // 1. Extract initial Opening Balance first so it always anchors the start of the ledger
    for (final raw in entries) {
      if (raw['entry_type'] == 'transaction' && raw['bill_no'] == 'Opening Balance') {
        final amt = (raw['total'] as num?)?.toDouble() ?? 0.0;
        initialOpeningBalance += amt;
      }
    }
    runningBalance = initialOpeningBalance;
    broughtForwardBalance = initialOpeningBalance;

    bool addedOpeningRow = false;
    void ensureOpeningRowInserted() {
      if (addedOpeningRow) return;
      addedOpeningRow = true;
      if (broughtForwardBalance.abs() > 0.0001 || filterStart != null) {
        final double dr = broughtForwardBalance > 0 ? broughtForwardBalance : 0.0;
        final double cr = broughtForwardBalance < 0 ? broughtForwardBalance.abs() : 0.0;
        ledgerRows.add({
          'entry_kind': 'opening',
          'type_label': filterStart != null ? 'Opening B/F' : 'Opening Bal',
          'date': filterStart,
          'date_str': filterStart != null ? dateColFmt.format(filterStart) : '',
          'date_time_str': filterStart != null
              ? 'As of ${dateColFmt.format(filterStart)}'
              : 'Initial Opening Balance',
          'num_str': '-',
          'details': filterStart != null
              ? 'Balance brought forward prior to ${dateColFmt.format(filterStart)}'
              : 'Opening Balance brought forward',
          'items': const <Map<String, dynamic>>[],
          'settlement_items': const <Map<String, dynamic>>[],
          'debit': dr,
          'credit': cr,
          'amount': broughtForwardBalance,
          'balance': broughtForwardBalance,
          'raw_entry': const <String, dynamic>{},
        });
      }
    }

    if (filterStart == null && initialOpeningBalance.abs() > 0.0001) {
      ensureOpeningRowInserted();
    }

    // 2. Walk every transaction & payment chronologically (OLDEST -> NEWEST)
    for (final raw in entries) {
      if (raw['entry_type'] == 'transaction' && raw['bill_no'] == 'Opening Balance') {
        continue;
      }

      final entry = Map<String, dynamic>.from(raw);
      final double amount = (entry['total'] as num?)?.toDouble() ?? 0.0;
      if (amount.abs() < 0.0001) continue;

      final String rawDateStr =
          (entry['payment_date'] ?? entry['created_at'] ?? '').toString();
      final DateTime entryDate = _parseDateSafe(rawDateStr);

      final bool isBeforeStart =
          filterStart != null && entryDate.isBefore(filterStart);
      final bool isAfterEnd = filterEnd != null && entryDate.isAfter(filterEnd);

      String entryKind = 'invoice';
      String typeLabel = 'Invoice';
      String numStr = '-';
      String details = '';
      double debit = 0.0;
      double credit = 0.0;
      double signedEffect = 0.0;
      List<Map<String, dynamic>> txItems = const [];
      List<Map<String, dynamic>> settlementItems = const [];

      if (entry['entry_type'] == 'transaction') {
        final int txId = (entry['id'] as num).toInt();
        final String txType =
            (entry['type']?.toString().toLowerCase() ?? 'sale');
        final bool isReturn = (entry['is_return'] as num?)?.toInt() == 1 ||
            (entry['bill_no']?.toString().startsWith('RET-') ?? false);
        entry['is_return'] = isReturn ? 1 : 0;

        final String billNo =
            (entry['bill_no']?.toString().trim().isNotEmpty ?? false)
                ? entry['bill_no'].toString().trim()
                : '$txId';
        numStr = billNo;

        String cleanBillLabel;
        if (isCustomer) {
          if (txType == 'sale') {
            if (isReturn) {
              entryKind = 'return';
              typeLabel = 'Sale Return';
              cleanBillLabel = 'Sale Return #$numStr';
              credit = amount;
              signedEffect = -amount;
            } else {
              entryKind = 'invoice';
              typeLabel = 'Invoice';
              cleanBillLabel = 'Sale Invoice #$numStr';
              debit = amount;
              signedEffect = amount;
            }
          } else {
            // Contra purchase from customer
            if (isReturn) {
              entryKind = 'contra';
              typeLabel = 'Purchase Ret';
              cleanBillLabel = 'Purchase Return #$numStr';
              debit = amount;
              signedEffect = amount;
            } else {
              entryKind = 'contra';
              typeLabel = 'Purchase';
              cleanBillLabel = 'Purchase (Contra) #$numStr';
              credit = amount;
              signedEffect = -amount;
            }
          }
        } else {
          // Supplier statement (Payable Balance Detail)
          if (txType == 'purchase') {
            if (isReturn) {
              entryKind = 'return';
              typeLabel = 'Purchase Ret';
              cleanBillLabel = 'Purchase Return #$numStr';
              credit = amount;
              signedEffect = -amount;
            } else {
              entryKind = 'invoice';
              typeLabel = 'Purchase';
              cleanBillLabel = 'Purchase Bill #$numStr';
              debit = amount;
              signedEffect = amount;
            }
          } else {
            // Contra sale to supplier
            if (isReturn) {
              entryKind = 'contra';
              typeLabel = 'Sale Return';
              cleanBillLabel = 'Sale Return #$numStr';
              debit = amount;
              signedEffect = amount;
            } else {
              entryKind = 'contra';
              typeLabel = 'Sale (Contra)';
              cleanBillLabel = 'Sale (Contra) #$numStr';
              credit = amount;
              signedEffect = -amount;
            }
          }
        }

        // Concise summary line without product item details
        final List<String> summaryParts = [cleanBillLabel];
        final double disc = (entry['discount'] as num?)?.toDouble() ?? 0.0;
        final String vehicle = (entry['vehicle_no']?.toString().trim() ?? '');
        if (disc > 0.009) {
          summaryParts.add('Disc: ${currencyFmt.format(disc)}');
        }
        if (vehicle.isNotEmpty) {
          summaryParts.add('Veh: $vehicle');
        }
        details = summaryParts.join(' • ');
      } else {
        // CASH / BANK PAYMENT ENTRY
        final String ceType = (entry['type']?.toString().toLowerCase() ??
            (isCustomer ? 'in' : 'out'));
        final String payMode =
            (entry['payment_type']?.toString().toLowerCase() ?? 'cash');
        final String bankName = (entry['bank_name']?.toString().trim() ?? '');
        final String accountNo = (entry['account']?.toString().trim() ?? '');
        final String txRef =
            (entry['transaction_ref']?.toString().trim() ?? '');
        final String noteStr = (entry['note']?.toString().trim() ?? '');
        final String sourceStr = (entry['source']?.toString().trim() ?? '');
        final bool isLumpSum = entry['is_lump_sum'] == true;
        if (entry['settlement_items'] is List) {
          settlementItems =
              List<Map<String, dynamic>>.from(entry['settlement_items'] as List);
        }

        if (isCustomer) {
          if (ceType == 'in') {
            entryKind = 'payment';
            typeLabel = 'Payment';
            credit = amount;
            signedEffect = -amount;
          } else {
            entryKind = 'refund';
            typeLabel = 'Paid Out';
            debit = amount;
            signedEffect = amount;
          }
        } else {
          if (ceType == 'out') {
            entryKind = 'payment';
            typeLabel = 'Payment';
            credit = amount;
            signedEffect = -amount;
          } else {
            entryKind = 'refund';
            typeLabel = 'Received';
            debit = amount;
            signedEffect = amount;
          }
        }

        // Determine Num / Reference column (Bank Ref if present, else settled Bill #)
        final String rawBillNo = (entry['bill_no']?.toString().trim() ?? '');
        if (txRef.isNotEmpty) {
          numStr = txRef;
        } else if (isLumpSum && settlementItems.isNotEmpty) {
          final bNums = settlementItems
              .map((it) => it['bill_no']?.toString().trim() ?? '')
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList();
          if (bNums.length == 1) {
            numStr = bNums.first == 'Advance / Excess' ? 'Adv' : '#${bNums.first}';
          } else if (bNums.length <= 2) {
            numStr = bNums
                .map((b) => b == 'Advance / Excess' ? 'Adv' : '#$b')
                .join(', ');
          } else {
            numStr = '#${bNums.first} +${bNums.length - 1}';
          }
        } else if (rawBillNo.isNotEmpty && rawBillNo != '-') {
          numStr = rawBillNo.startsWith('#') || rawBillNo.startsWith('Bills')
              ? rawBillNo
              : '#$rawBillNo';
        } else {
          numStr = payMode == 'bank' ? 'BANK' : 'CASH';
        }

        // Build full payment paid / received details
        final List<String> payParts = [];
        if (sourceStr == 'advance_adjustment') {
          payParts.add('Advance Adjusted');
        } else if (payMode == 'bank') {
          String bankDesc =
              bankName.isNotEmpty ? 'Bank: $bankName' : 'Bank Transfer';
          if (accountNo.isNotEmpty) bankDesc += ' (Acc: $accountNo)';
          if (txRef.isNotEmpty) bankDesc += ' [Ref: $txRef]';
          payParts.add(bankDesc);
        } else {
          payParts.add(
            entryKind == 'payment'
                ? (isCustomer ? 'Cash Received' : 'Cash Paid')
                : (ceType == 'in' ? 'Cash Received' : 'Cash Paid'),
          );
        }

        if (isLumpSum && settlementItems.isNotEmpty) {
          if (settlementItems.length == 1) {
            final b = settlementItems.first['bill_no']?.toString() ?? '';
            if (b == 'Advance / Excess') {
              payParts.add('Advance / On Account');
            } else if (b.isNotEmpty) {
              payParts.add('Against Bill #$b');
            }
          } else {
            final breakdown = settlementItems.map((it) {
              final b = it['bill_no']?.toString() ?? '-';
              final pAmt = (it['paid_amount'] as num?)?.toDouble() ?? 0.0;
              return b == 'Advance / Excess'
                  ? 'Advance (${currencyFmt.format(pAmt)})'
                  : 'Bill #$b (${currencyFmt.format(pAmt)})';
            }).join(', ');
            payParts.add('Settled: $breakdown');
          }
        } else if (rawBillNo.isNotEmpty &&
            rawBillNo != '-' &&
            rawBillNo != 'Opening Balance') {
          payParts.add('Against Bill #$rawBillNo');
        } else {
          payParts.add('On Account / Advance');
        }

        if (noteStr.isNotEmpty &&
            noteStr != 'Adjusted from Advance / Over Amount') {
          payParts.add('Note: $noteStr');
        }

        details = payParts.join(' • ');
      }

      if (isBeforeStart) {
        runningBalance += signedEffect;
        broughtForwardBalance = runningBalance;
        continue;
      }

      if (isAfterEnd) {
        continue;
      }

      ensureOpeningRowInserted();

      final double prevBal = runningBalance;
      runningBalance += signedEffect;

      entry['previous_balance'] = prevBal;
      entry['current_balance'] = runningBalance;
      entry['running_balance'] = runningBalance;
      entry['formatted_details'] = details;
      entry['type_label'] = typeLabel;
      entry['num_str'] = numStr;
      entry['debit'] = debit;
      entry['credit'] = credit;
      entry['signed_amount'] = signedEffect;

      periodDebit += debit;
      periodCredit += credit;

      if (entryKind == 'invoice') {
        periodPrimaryBills += amount;
      } else if (entryKind == 'return') {
        periodReturns += amount;
      } else if (entryKind == 'payment') {
        periodPayments += amount;
      } else if (entryKind == 'contra') {
        periodContra += amount;
      } else if (entryKind == 'refund') {
        periodRefunds += amount;
      }

      if (entry['entry_type'] == 'transaction') {
        invoicesInPeriod.add(entry);
      } else {
        paymentsInPeriod.add(entry);
      }

      ledgerRows.add({
        'entry_kind': entryKind,
        'type_label': typeLabel,
        'date': entryDate,
        'date_str': entryDate.millisecondsSinceEpoch > 0
            ? dateColFmt.format(entryDate)
            : '',
        'date_time_str': entryDate.millisecondsSinceEpoch > 0
            ? dateTimeFmt.format(entryDate)
            : '',
        'num_str': numStr,
        'details': details,
        'items': txItems,
        'settlement_items': settlementItems,
        'debit': debit,
        'credit': credit,
        'amount': signedEffect,
        'balance': runningBalance,
        'previous_balance': prevBal,
        'raw_entry': entry,
      });
    }

    if (filterStart != null && !addedOpeningRow) {
      ensureOpeningRowInserted();
    }

    return {
      'party': party,
      'is_customer': isCustomer,
      'initial_opening_balance': initialOpeningBalance,
      'opening_balance': broughtForwardBalance,
      'total_debit': periodDebit,
      'total_credit': periodCredit,
      'closing_balance': runningBalance,
      'period_primary_bills': periodPrimaryBills,
      'period_returns': periodReturns,
      'period_payments': periodPayments,
      'period_contra': periodContra,
      'period_refunds': periodRefunds,
      'ledger_rows': ledgerRows,
      'invoices': invoicesInPeriod.reversed.toList(),
      'payments': paymentsInPeriod.reversed.toList(),
    };
  }

  static Future<List<Map<String, dynamic>>> getInvoicesForParty(int partyId) async {
    final db = await DatabaseHelper.instance.database;
    return await db.rawQuery('''
      SELECT id, bill_no, total, created_at, type, transaction_date 
      FROM transactions 
      WHERE party_id = ? AND is_deleted = 0 AND is_return = 0
      ORDER BY id DESC
    ''', [partyId]);
  }

  Future<List<Map<String, dynamic>>> fetchLedger({
    required int partyId,
    String? fromDate,
    String? toDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String where = 't.party_id = ?';
    List<dynamic> args = [partyId];

    if (fromDate != null && toDate != null) {
      where +=
          ' AND date(COALESCE(t.transaction_date, t.created_at)) BETWEEN date(?) AND date(?)';
      args.addAll([fromDate, toDate]);
    }

    return await db.rawQuery('''
    SELECT 
      t.id,
      t.type,
      t.total,
      t.bill_no,
      t.salesman,
      COALESCE(t.transaction_date, t.created_at) as created_at,
      t.sale_mode,
      t.sale_status,
      i.quantity,
      i.price,
      p.name as product_name
    FROM transactions t
    LEFT JOIN transaction_items i ON t.id = i.transaction_id
    LEFT JOIN products p ON p.id = i.product_id
    WHERE $where
      AND t.is_deleted = 0
      AND (i.is_deleted = 0 OR i.id IS NULL)
    ORDER BY datetime(COALESCE(t.transaction_date, t.created_at)) DESC
  ''', args);
  }

  static Future<int> addItem({
    DatabaseExecutor? db,
    required int transactionId,
    required int productId,
    required double saleQty,
    required double baseQty,
    required double price,
    required String saleUnit,
    required String baseUnit,
    required double unitLength,
    required double weightPerUnit,
    String discountType = 'percent',
    double discountValue = 0.0,
    int? batchId,
    double costRate = 0.0,
    String? serialNo,
    String? customAttributes,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    return await DatabaseHelper.instance.insertSync('transaction_items', {
      'transaction_id': transactionId,
      'product_id': productId,
      'quantity': saleQty,
      'base_quantity': baseQty,
      'sale_unit': saleUnit,
      'base_unit': baseUnit,
      'price': price,
      'cost_rate': costRate,
      'discount_type': discountType,
      'discount_value': discountValue,
      'unit_length': unitLength,
      'weight_per_unit': weightPerUnit,
      'batch_id': batchId,
      'serial_no': serialNo,
      'custom_attributes': customAttributes,
    }, executor: executor);
  }

  static Future<void> reserveProductStock({
    DatabaseExecutor? db,
    required int productId,
    required double quantity,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    // ⚠️ Do NOT validate stock here
    // Batch validation already happened in UI
    await executor.rawUpdate(
      '''
    UPDATE products
    SET
      reserved_qty = ROUND(reserved_qty + ?, 4),
      is_synced = 0,
      updated_at = ?
    WHERE id = ?
  ''',
      [quantity, DateTime.now().toIso8601String(), productId],
    );
  }

  static Future<void> releaseReservedSale(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      for (final item in items) {
        final qty = item['base_quantity'] as double;
        final productId = item['product_id'] as int;

        await txn.rawUpdate(
          '''
        UPDATE products
        SET 
          reserved_qty = ROUND(reserved_qty - ?, 4),
          is_synced = 0,
          updated_at = ?
        WHERE id = ? AND reserved_qty >= ?
      ''',
          [qty, DateTime.now().toIso8601String(), productId, qty],
        );
      }

      await DatabaseHelper.instance.updateSync(
        'transactions',
        {
          'sale_status': 'COMPLETED',
          'release_date': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [transactionId],
        executor: txn,
      );
    });
  }

  static Future<Map<String, dynamic>> getTransactionWithItems(
    int txId, {
    DatabaseExecutor? executor,
  }) async {
    final db = executor ?? await DatabaseHelper.instance.database;

    final tx = await db.rawQuery(
      '''
      SELECT 
        t.*,
        (SELECT ROUND(IFNULL(SUM(amount), 0), 4) FROM cash_entries WHERE transaction_id = t.id AND is_deleted = 0) as paid_amount,
        pd.payment_type,
        pd.bank_name,
        pd.account,
        pd.transaction_ref as ref,
        pd.payment_date
      FROM transactions t
      LEFT JOIN payment_details pd ON pd.transaction_id = t.id AND pd.is_deleted = 0
      WHERE t.id = ?
    ''',
      [txId],
    );

    if (tx.isEmpty) {
      throw Exception('Transaction not found');
    }

    final items = await db.rawQuery(
      '''
    SELECT
      ti.id AS item_id,
      ti.product_id,
      p.name AS product_name,
      p.cost_price AS product_cost_price,
      ti.quantity,
      ti.base_quantity,
      ti.sale_unit,
      ti.base_unit,
      ti.price,
      ti.cost_rate,
      ti.unit_length,
      ti.weight_per_unit,
      ti.batch_id,
      ti.serial_no,
      ti.custom_attributes,
      sb.container_no,
      sb.vehicle_no
    FROM transaction_items ti
    JOIN products p ON p.id = ti.product_id
    LEFT JOIN stock_batches sb ON sb.id = ti.batch_id
    WHERE ti.transaction_id = ? AND ti.is_deleted = 0
  ''',
      [txId],
    );

    return {...tx.first, 'items': items};
  }

  static Future<String> getNextSaleBillNo(int businessId, {DatabaseExecutor? db}) async {
    return _getNextBillNo(businessId: businessId, type: 'sale', db: db);
  }

  static Future<String> getNextPurchaseBillNo(int businessId, {DatabaseExecutor? db}) async {
    return _getNextBillNo(businessId: businessId, type: 'purchase', db: db);
  }

  static Future<String> _getNextBillNo({
    required int businessId,
    required String type,
    DatabaseExecutor? db,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final res = await executor.rawQuery('''
      SELECT bill_no
      FROM transactions
      WHERE type = ?
        AND (business_id = ? OR business_id IS NULL)
        AND is_deleted = 0
        AND bill_no IS NOT NULL
        AND bill_no != ''
        AND bill_no != 'Opening Balance'
        AND bill_no != 'Quotation'
        AND bill_no NOT LIKE 'RET-%'
    ''', [type, businessId]);

    int maxNo = 0;
    for (final row in res) {
      final billNoStr = row['bill_no']?.toString().trim() ?? '';
      if (billNoStr.isEmpty) continue;

      final matches = RegExp(r'(\d+)').allMatches(billNoStr);
      if (matches.isNotEmpty) {
        final lastMatch = matches.last.group(0);
        final numVal = int.tryParse(lastMatch ?? '');
        if (numVal != null && numVal > maxNo) {
          maxNo = numVal;
        }
      }
    }

    return (maxNo + 1).toString();
  }

  static Future<bool> billExists({
    DatabaseExecutor? db,
    required int businessId,
    required String billNo,
    required String type,
    int? excludeTransactionId,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    final where = excludeTransactionId != null
        ? "bill_no = ? AND type = ? AND (business_id = ? OR business_id IS NULL) AND is_deleted = 0 AND bill_no != 'Opening Balance' AND bill_no != 'Quotation' AND id != ?"
        : "bill_no = ? AND type = ? AND (business_id = ? OR business_id IS NULL) AND is_deleted = 0 AND bill_no != 'Opening Balance' AND bill_no != 'Quotation'";

    final whereArgs = excludeTransactionId != null
        ? [billNo, type, businessId, excludeTransactionId]
        : [billNo, type, businessId];

    final res = await executor.query(
      'transactions',
      where: where,
      whereArgs: whereArgs,
      limit: 1,
    );

    return res.isNotEmpty;
  }

  // static Future<void> releaseReservedItem({
  //   required int transactionId,
  //   required int itemId,
  //   required double releaseQty, // SALE UNIT
  // }) async {
  //   final db = await DatabaseHelper.instance.database;
  //
  //   await db.transaction((txn) async {
  //     // 1️⃣ Read base_quantity ratio
  //     final row = (await txn.rawQuery('''
  //     SELECT
  //       product_id,
  //       quantity,
  //       base_quantity
  //     FROM transaction_items
  //     WHERE id = ?
  //   ''', [itemId]))
  //         .first;
  //
  //     final productId = row['product_id'] as int;
  //
  //     final double saleQty = (row['quantity'] as num).toDouble();
  //     final double baseQty = (row['base_quantity'] as num).toDouble();
  //
  //     final double factor = baseQty / saleQty; // conversion factor
  //     final double releaseBaseQty = releaseQty * factor;
  //
  //     // 2️⃣ Reduce sale + base quantity
  //     await txn.rawUpdate('''
  //     UPDATE transaction_items
  //     SET
  //       quantity = quantity - ?,
  //       base_quantity = base_quantity - ?
  //     WHERE id = ?
  //   ''', [releaseQty, releaseBaseQty, itemId]);
  //
  //     // 3️⃣ Unlock stock
  //     await txn.rawUpdate('''
  //     UPDATE products
  //     SET reserved_qty = reserved_qty - ?
  //     WHERE id = ?
  //   ''', [releaseBaseQty, productId]);
  //
  //     // 4️⃣ Complete sale if nothing left
  //     final remaining = await txn.rawQuery('''
  //     SELECT COUNT(*) AS cnt
  //     FROM transaction_items
  //     WHERE transaction_id = ?
  //       AND quantity > 0
  //   ''', [transactionId]);
  //
  //     if ((remaining.first['cnt'] as int) == 0) {
  //       await txn.update(
  //         'transactions',
  //         {
  //           'sale_status': 'COMPLETED',
  //           'release_date': DateTime.now().toIso8601String(),
  //         },
  //         where: 'id = ?',
  //         whereArgs: [transactionId],
  //       );
  //     }
  //   });
  // }

  static Future<void> releaseReservedItem({
    required int transactionId,
    required int itemId,
    required double releaseQty, // SALE UNIT
    required int batchId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // 1️⃣ Get original item details
      final items = await txn.query(
        'transaction_items',
        where: 'id = ?',
        whereArgs: [itemId],
      );

      if (items.isEmpty) throw Exception('Item not found');
      final originalRow = Map<String, dynamic>.from(items.first);
      final productId = originalRow['product_id'] as int;
      final remainingSaleQty = (originalRow['quantity'] as num).toDouble();
      final originalBaseQty = (originalRow['base_quantity'] as num).toDouble();
      final bool isAlreadyBatched = originalRow['batch_id'] != null;

      if (releaseQty <= 0 || releaseQty > remainingSaleQty) {
        throw Exception('Invalid release quantity');
      }

      final double releaseBaseQty =
          (originalBaseQty / (remainingSaleQty + 0.0000001)) * releaseQty;

      if (!isAlreadyBatched) {
        // 2️⃣ DEDUCT PHYSICAL STOCK (NEW FLOW)
        final updated = await txn.rawUpdate(
          '''
          UPDATE stock_batches
          SET remaining_qty = ROUND(remaining_qty - ?, 4),
              is_synced = 0,
              updated_at = ?
          WHERE id = ? AND remaining_qty >= ?
        ''',
          [
            releaseBaseQty,
            DateTime.now().toIso8601String(),
            batchId,
            releaseBaseQty,
          ],
        );

        if (updated == 0) {
          throw Exception('Insufficient stock in the selected batch.');
        }

        // Deduct from actual product stock + unlock reserved
        await txn.rawUpdate(
          '''
          UPDATE products
          SET stock = ROUND(stock - ?, 4),
              reserved_qty = ROUND(reserved_qty - ?, 4),
              is_synced = 0,
              updated_at = ?
          WHERE id = ?
        ''',
          [
            releaseBaseQty,
            releaseBaseQty,
            DateTime.now().toIso8601String(),
            productId,
          ],
        );
      } else {
        // 🔥 OLD FLOW: Physical stock & products.stock were already deducted at reservation.
        // We only need to unlock the reserved_qty.
        await txn.rawUpdate(
          '''
          UPDATE products
          SET reserved_qty = ROUND(reserved_qty - ?, 4),
              is_synced = 0,
              updated_at = ?
          WHERE id = ?
        ''',
          [releaseBaseQty, DateTime.now().toIso8601String(), productId],
        );
      }

      // 🏭 Deduct raw materials on reserved item release
      await ProductMaterialsDao.deductMaterialsOnSale(
        db: txn,
        parentProductId: productId,
        saleBaseQty: releaseBaseQty,
      );

      // 3️⃣ HANDLE ITEM ROW (SPLITTING)
      if (releaseQty < remainingSaleQty) {
        // Partial Release: Split the row
        await txn.rawUpdate(
          '''
          UPDATE transaction_items
          SET 
            quantity = ROUND(quantity - ?, 4),
            base_quantity = ROUND(base_quantity - ?, 4)
          WHERE id = ?
        ''',
          [releaseQty, releaseBaseQty, itemId],
        );

        final newRow = Map<String, dynamic>.from(originalRow);
        newRow.remove('id');
        newRow.remove('uuid');
        newRow['quantity'] = releaseQty;
        newRow['base_quantity'] = releaseBaseQty;
        newRow['batch_id'] = isAlreadyBatched
            ? originalRow['batch_id']
            : batchId;

        await DatabaseHelper.instance.insertSync(
          'transaction_items',
          newRow,
          executor: txn,
        );
      } else if (!isAlreadyBatched) {
        // Full Release (New Flow): Just update the existing row with batch_id
        await txn.rawUpdate(
          '''
          UPDATE transaction_items
          SET batch_id = ?
          WHERE id = ?
        ''',
          [batchId, itemId],
        );
      }
      // Note: If isAlreadyBatched and Full Release, the row already has its batch_id, so nothing to update on ti.

      // 4️⃣ Check if transaction is fully completed
      final remaining = await txn.rawQuery(
        '''
        SELECT COUNT(*) AS cnt
        FROM transaction_items
        WHERE transaction_id = ?
          AND batch_id IS NULL
          AND is_deleted = 0
      ''',
        [transactionId],
      );

      if ((remaining.first['cnt'] as int) == 0) {
        await txn.update(
          'transactions',
          {
            'sale_status': 'COMPLETED',
            'release_date': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [transactionId],
        );
      }
    });
  }

  static Future<void> undoReleaseItem({
    required int transactionId,
    required int itemId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final items = await txn.query(
        'transaction_items',
        where: 'id = ?',
        whereArgs: [itemId],
      );

      if (items.isEmpty) throw Exception('Item not found');
      final row = items.first;
      final batchId = row['batch_id'] as int?;
      if (batchId == null) throw Exception('Item is not released yet');

      final productId = row['product_id'] as int;
      final baseQty = (row['base_quantity'] as num).toDouble();

      // Restore physical stock to the batch
      await txn.rawUpdate(
        '''
        UPDATE stock_batches
        SET remaining_qty = ROUND(remaining_qty + ?, 4),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
      ''',
        [baseQty, DateTime.now().toIso8601String(), batchId],
      );

      // Restore product stock and reserve it again
      await txn.rawUpdate(
        '''
        UPDATE products
        SET stock = ROUND(stock + ?, 4),
            reserved_qty = ROUND(reserved_qty + ?, 4),
            is_synced = 0,
            updated_at = ?
        WHERE id = ?
      ''',
        [baseQty, baseQty, DateTime.now().toIso8601String(), productId],
      );

      // 🏭 Restore raw materials on undo release
      await ProductMaterialsDao.restoreMaterialsOnSaleReversal(
        db: txn,
        parentProductId: productId,
        saleBaseQty: baseQty,
      );

      // Remove batch_id from the item to mark it as unreleased
      await txn.rawUpdate(
        '''
        UPDATE transaction_items
        SET batch_id = NULL
        WHERE id = ?
      ''',
        [itemId],
      );

      // Ensure transaction is marked as RESERVED
      await txn.update(
        'transactions',
        {
          'sale_status': 'RESERVED',
          'release_date': null,
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }

  /// ==============================
  /// CASH ENTRY
  /// ==============================
  static Future<void> cashEntry({
    DatabaseExecutor? db,
    required int businessId,
    required int transactionId,
    required int paymentDetailId,
    required String type,
    required double amount,
    String source = 'bill',
    String? note,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    await DatabaseHelper.instance.insertSync('cash_entries', {
      'business_id': businessId,
      'transaction_id': transactionId,
      'payment_detail_id': paymentDetailId,
      'type': type,
      'amount': amount,
      'note': note,
      'created_at': DateTime.now().toIso8601String(),
      'source': source,
    }, executor: executor);
  }

  /// ==============================
  /// PARTY BALANCE
  /// ==============================
  static Future<void> updatePartyBalance({
    DatabaseExecutor? db,
    required int partyId,
    required double amount,
    required bool increase,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;

    await executor.rawUpdate(
      '''
    UPDATE parties
    SET balance = ROUND(balance ${increase ? '+' : '-'} ?, 4),
        is_synced = 0,
        updated_at = ?
    WHERE id = ?
  ''',
      [amount, DateTime.now().toIso8601String(), partyId],
    );
  }

  /// ==============================
  /// PAYMENT DETAILS
  /// ==============================
  static Future<int> savePaymentDetails({
    DatabaseExecutor? db,
    required int businessId,
    required int transactionId,
    required PaymentType paymentType,
    String? bankName,
    String? account,
    String? ref,
    required DateTime date,
    String source = 'bill',
    String? note,
  }) async {
    final executor = db ?? await DatabaseHelper.instance.database;
    final bool isCash = paymentType == PaymentType.cash;

    final id = await DatabaseHelper.instance.insertSync('payment_details', {
      'business_id': businessId,
      'transaction_id': transactionId,
      'payment_type': isCash ? 'cash' : 'bank',
      'bank_name': isCash ? null : bankName,
      'account': isCash ? null : account,
      'transaction_ref': isCash ? null : ref,
      'note': note,
      'payment_date': date.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
      'source': source,
    }, executor: executor);

    return id;
  }

  static Future<void> reverseTransactionStock(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      for (final i in items) {
        final productId = i['product_id'] as int;
        final batchId = i['batch_id'] as int?; // GET BATCH ID
        final baseQty =
            (i['base_quantity'] as num?)?.toDouble() ??
            (i['quantity'] as num).toDouble();

        if (batchId != null) {
           await txn.rawUpdate(
             'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
             [baseQty, DateTime.now().toIso8601String(), batchId],
           );
        } else {
           // We need to restore it here too!
           final batches = await txn.query(
             'stock_batches',
             where: 'product_id = ? AND is_deleted = 0',
             whereArgs: [productId],
             orderBy: 'id DESC',
             limit: 1,
           );
           if (batches.isNotEmpty) {
             final bId = batches.first['id'] as int;
             await txn.rawUpdate(
               'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
               [baseQty, DateTime.now().toIso8601String(), bId],
             );
           }
        }

        // restore products.stock cache
        await txn.rawUpdate(
          '''
        UPDATE products
        SET 
          stock = ROUND(stock + ?, 4),
          is_synced = 0,
          updated_at = ?
        WHERE id = ?
      ''',
          [baseQty, DateTime.now().toIso8601String(), productId],
        );
      }
    });
  }

  static Future<void> updateTransaction({
    required int transactionId,
    int? partyId,
    String? billNo,
    String? salesman,
    required double total,
    DateTime? transactionDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await DatabaseHelper.instance.updateSync(
      'transactions',
      {
        'party_id': partyId,
        'bill_no': billNo,
        'salesman': salesman,
        'total': total,
        'transaction_date': transactionDate?.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [transactionId],
      executor: db,
    );
  }

  static Future<void> applySaleStock({
    required DatabaseExecutor executor,
    required int productId,
    required double baseQty,
  }) async {
    double remaining = baseQty;

    final batches = await executor.rawQuery(
      '''
    SELECT id, remaining_qty
    FROM stock_batches
    WHERE product_id = ?
      AND remaining_qty > 0
    ORDER BY received_at ASC
  ''',
      [productId],
    );

    for (final b in batches) {
      if (remaining <= 0) break;

      final batchId = b['id'] as int;
      final available = (b['remaining_qty'] as num).toDouble();

      final deduct = remaining > available ? available : remaining;

      await executor.rawUpdate(
        '''
      UPDATE stock_batches
      SET 
        remaining_qty = ROUND(remaining_qty - ?, 4),
        is_synced = 0,
        updated_at = ?
      WHERE id = ?
    ''',
        [deduct, DateTime.now().toIso8601String(), batchId],
      );

      remaining -= deduct;
    }

    if (remaining > 0) {
      throw Exception('Not enough stock for product $productId');
    }
  }

  static Future<void> replaceTransactionItems({
    required int transactionId,
    required List<EditItemRow> items,
    required bool isSale,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // soft delete old items
      await DatabaseHelper.instance.deleteSync(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
        executor: txn,
      );

      // insert new items
      for (final i in items) {
        await DatabaseHelper.instance.insertSync('transaction_items', {
          'transaction_id': transactionId,
          'product_id': i.productId,
          'quantity': i.qty,
          'base_quantity': i.qty,
          'price': i.unitPrice,
          'sale_unit': i.saleUnit,
          'base_unit': i.baseUnit,
          'discount_type': i.discountType ?? 'percent',
          'discount_value': i.discountValue ?? 0.0,
          'unit_length': i.isIronMode ? i.garderLength : 1.0,
          'weight_per_unit': i.isIronMode ? i.garderRate : 1.0,
          'batch_id': isSale ? i.batchId : null,
        }, executor: txn);
      }
    });
  }

  
  static Future<List<Map<String, dynamic>>> fetchDailyRecoveries(DateTime startDate, DateTime endDate) async {
    final db = await DatabaseHelper.instance.database;
    final startStr = startDate.toIso8601String().split('T')[0];
    final endStr = endDate.toIso8601String().split('T')[0];
    
    // Find all customers that had a cash entry 'in' on this date range
    // Check both payment_date and created_at with localtime conversion for UTC timestamps
    final parties = await db.rawQuery('''
      SELECT DISTINCT p.id as party_id, p.name as party_name, p.type as party_type
      FROM cash_entries ce
      JOIN transactions t ON ce.transaction_id = t.id
      JOIN parties p ON t.party_id = p.id
      LEFT JOIN payment_details pd ON ce.payment_detail_id = pd.id
      WHERE ce.type = 'in' 
        AND p.type = 'customer'
        AND ce.is_deleted = 0
        AND t.is_deleted = 0
        AND (
          (pd.payment_date IS NOT NULL AND date(pd.payment_date) >= date(?) AND date(pd.payment_date) <= date(?))
          OR
          (date(ce.created_at, 'localtime') >= date(?) AND date(ce.created_at, 'localtime') <= date(?))
          OR
          (date(ce.created_at) >= date(?) AND date(ce.created_at) <= date(?))
        )
    ''', [startStr, endStr, startStr, endStr, startStr, endStr]);

    List<Map<String, dynamic>> dailyRecoveries = [];

    for (var p in parties) {
      int partyId = p['party_id'] as int;
      String partyType = p['party_type'] as String;
      String partyName = p['party_name'] as String;

      // Fetch the full ledger to compute the balances exactly like party_statement_screen
      final rawEntries = await fetchPartyLedger(partyId: partyId, partyType: partyType);
      final entries = rawEntries.reversed.toList(); // OLD to NEW
      
      double runningBalance = 0.0;
      
      for (final row in entries) {
        final entry = Map<String, dynamic>.from(row);
        final amount = (entry['total'] as num?)?.toDouble() ?? 0.0;
        final entryType = entry['entry_type'];
        final ceType = entry['type'];

        final paymentDateVal = entry['payment_date']?.toString();
        final actualCreatedAt = entry['actual_created_at']?.toString();
        final dateToCheck = (paymentDateVal != null && paymentDateVal.isNotEmpty)
            ? paymentDateVal
            : (actualCreatedAt ?? '');

        bool isSelectedDate = false;
        if (dateToCheck.isNotEmpty) {
           try {
             final dt = DateTime.parse(dateToCheck).toLocal();
             final dateStr = '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
             isSelectedDate = dateStr.compareTo(startStr) >= 0 && dateStr.compareTo(endStr) <= 0;
           } catch (_) {
             final entryDateOnly = dateToCheck.length >= 10 ? dateToCheck.substring(0, 10) : dateToCheck;
             isSelectedDate = entryDateOnly.compareTo(startStr) >= 0 && entryDateOnly.compareTo(endStr) <= 0;
           }
        }
        
        double prevBalance = runningBalance;
        double currentBalance = runningBalance;
        
        if (entry['bill_no'] == 'Opening Balance' && entryType == 'transaction') {
          runningBalance += amount;
          continue;
        }

        if (entryType == 'transaction') {
          final isReturn = entry['is_return'] == 1;
          if (isReturn) {
            currentBalance -= amount;
          } else {
            currentBalance += amount;
          }
        } else {
          currentBalance -= amount;
        }
        
        runningBalance = currentBalance;
        
        // If it's a payment ON the selected date range, add it to our report list
        if (entryType == 'cash' && ceType == 'in' && isSelectedDate) {
           entry['party_name'] = partyName;
           entry['previous_balance'] = prevBalance;
           entry['current_balance'] = currentBalance;
           dailyRecoveries.add(entry);
        }
      }
    }

    // Sort the final list by time
    dailyRecoveries.sort((a, b) {
       final aTime = (a['payment_date'] ?? a['created_at'])?.toString() ?? '';
       final bTime = (b['payment_date'] ?? b['created_at'])?.toString() ?? '';
       return aTime.compareTo(bTime);
    });

    return dailyRecoveries;
  }

  static Future<Map<int, double>> getReturnedQuantities(String originalBillNo) async {
    final db = await DatabaseHelper.instance.database;
    final res = await db.rawQuery('''
      SELECT ti.product_id, SUM(ti.base_quantity) as returned_qty
      FROM transactions t
      JOIN transaction_items ti ON t.id = ti.transaction_id
      WHERE t.bill_no = ? AND t.is_deleted = 0 AND t.is_return = 1
      GROUP BY ti.product_id
    ''', ['RET-$originalBillNo']);

    final Map<int, double> map = {};
    for (var row in res) {
      map[row['product_id'] as int] = (row['returned_qty'] as num).toDouble();
    }
    return map;
  }

  /// Calculates total returned amount for an invoice (RET-$originalBillNo)
  static Future<double> getReturnedTotal(String originalBillNo) async {
    if (originalBillNo.isEmpty || originalBillNo.startsWith('RET-')) return 0.0;
    try {
      final db = await DatabaseHelper.instance.database;
      final res = await db.rawQuery('''
        SELECT ROUND(IFNULL(SUM(total), 0), 2) as ret_total
        FROM transactions
        WHERE bill_no = ? AND is_return = 1 AND is_deleted = 0
      ''', ['RET-$originalBillNo']);
      if (res.isNotEmpty && res.first['ret_total'] != null) {
        return (res.first['ret_total'] as num).toDouble();
      }
    } catch (e) {
      AppLogger.e('Error getting returned total for bill $originalBillNo: $e');
    }
    return 0.0;
  }

  static Future<List<Map<String, dynamic>>> fetchDeletedTransactions({
    String? fromDate,
    String? toDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String where = 't.is_deleted = 1';
    List<dynamic> args = [];

    if (fromDate != null && toDate != null) {
      where += ' AND date(COALESCE(t.transaction_date, t.created_at)) BETWEEN date(?) AND date(?)';
      args.addAll([fromDate, toDate]);
    }

    return await db.rawQuery('''
      SELECT 
        t.id,
        t.type,
        t.total,
        t.bill_no,
        COALESCE(t.transaction_date, t.created_at) as created_at,
        t.sale_mode,
        t.sale_status,
        p.name as party_name,
        GROUP_CONCAT(pr.name, ', ') as product_names
      FROM transactions t
      LEFT JOIN parties p ON t.party_id = p.id
      LEFT JOIN transaction_items i ON t.id = i.transaction_id
      LEFT JOIN products pr ON pr.id = i.product_id
      WHERE $where
      GROUP BY t.id
      ORDER BY t.updated_at DESC
    ''', args);
  }

  static Future<List<Map<String, dynamic>>> fetchDeletedCashEntries({
    String? fromDate,
    String? toDate,
  }) async {
    final db = await DatabaseHelper.instance.database;

    String where = 'ce.is_deleted = 1 AND (t.id IS NULL OR t.is_deleted = 0)';
    List<dynamic> args = [];

    if (fromDate != null && toDate != null) {
      where += ' AND date(ce.created_at) BETWEEN date(?) AND date(?)';
      args.addAll([fromDate, toDate]);
    }

    return await db.rawQuery('''
      SELECT 
        ce.id,
        ce.type,
        ce.amount,
        ce.created_at,
        t.bill_no,
        t.id as transaction_id,
        p.name as party_name,
        pd.payment_type,
        pd.bank_name,
        pd.account,
        pd.transaction_ref
      FROM cash_entries ce
      LEFT JOIN transactions t ON ce.transaction_id = t.id
      LEFT JOIN parties p ON t.party_id = p.id
      LEFT JOIN payment_details pd ON ce.payment_detail_id = pd.id
      WHERE $where
      ORDER BY ce.updated_at DESC
    ''', args);
  }
}
