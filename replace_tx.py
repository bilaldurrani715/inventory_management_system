import re

with open('lib/services/transaction_service.dart', 'r', encoding='utf-8') as f:
    code = f.read()

new_code = r'''  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required List<TransactionCharge> charges,
    required double newTotal,
    required String? newBillNo,
    required int newPartyId,
    required double paidAmount,
    required DateTime paymentDate,
    required String paymentTypeStr,
    required int businessId,
    String? bank,
    String? account,
    String? ref,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      final txQuery = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );

      if (txQuery.isEmpty) throw Exception('Transaction not found');

      final tx = txQuery.first;
      final type = tx['type'] as String;
      final saleMode = tx['sale_mode'] as String?;
      final saleStatus = tx['sale_status'] as String?;
      final oldPartyId = tx['party_id'] as int?;
      final oldTotal = (tx['total'] as num).toDouble();
      
      final isSale = type == 'sale';
      final isPurchase = type == 'purchase';
      final CashFlow flow = isSale ? CashFlow.cashIn : CashFlow.cashOut;
      final PaymentType paymentType = paymentTypeStr == 'credit' ? PaymentType.credit : PaymentType.cash;

      // 1. BLOCK INVALID EDITS
      if (isSale && saleMode == 'RESERVED' && saleStatus == 'COMPLETED') {
        throw Exception('Released reserved sale cannot be edited.');
      }

      // 2. LOAD OLD DATA
      final oldItems = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 3. REVERSE ACCOUNTING & PAYMENTS
      await txn.rawDelete(\'\'\'
        DELETE FROM journal_lines WHERE journal_entry_id IN (
          SELECT id FROM journal_entries WHERE source_id = ?
        )
      \'\'\', [transactionId]);
      await txn.delete('journal_entries', where: 'source_id = ?', whereArgs: [transactionId]);
      await txn.delete('cash_entries', where: 'transaction_id = ?', whereArgs: [transactionId]);
      await txn.delete('payment_details', where: 'transaction_id = ?', whereArgs: [transactionId]);
      
      if (oldPartyId != null) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance - ? WHERE id = ?',
          [oldTotal, oldPartyId],
        );
      }

      // 4. REVERSE OLD STOCK
      if (isSale) {
        for (final item in oldItems) {
          final productId = item['product_id'] as int;
          final batchId = item['batch_id'] as int?;
          final baseQty = (item['base_quantity'] as num?)?.toDouble() ?? (item['quantity'] as num).toDouble();
          
          if (batchId != null) {
            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty + ? WHERE id = ?',
              [baseQty, batchId],
            );
          }
          if (saleMode == 'RESERVED') {
             await txn.rawUpdate(
               'UPDATE products SET reserved_qty = MAX(0, reserved_qty - ?) WHERE id = ?',
               [baseQty, productId]
             );
          }
        }
      }

      if (isPurchase) {
        for (final old in oldItems) {
          final productId = old['product_id'] as int;
          final batchQuery = await txn.query('stock_batches', where: 'source_transaction_id = ? AND product_id = ?', whereArgs: [transactionId, productId], limit: 1);
          if (batchQuery.isEmpty) continue;
          
          final batch = batchQuery.first;
          final received = (batch['received_qty'] as num).toDouble();
          final remaining = (batch['remaining_qty'] as num).toDouble();
          final soldQty = received - remaining;

          final newItemMatches = newItems.where((e) => e['product_id'] == productId).toList();
          
          if (newItemMatches.isEmpty) {
            if (soldQty > 0) throw Exception('Cannot remove product. Already sold $soldQty');
            await txn.delete('stock_batches', where: 'id = ?', whereArgs: [batch['id']]);
          } else {
            final newBase = (newItemMatches.first['base_quantity'] as num).toDouble();
            if (newBase < soldQty) throw Exception('Cannot reduce below sold quantity ($soldQty)');
          }
        }
      }

      // 5. DELETE OLD ITEMS & CHARGES
      await txn.delete('transaction_items', where: 'transaction_id = ?', whereArgs: [transactionId]);
      await txn.delete('transaction_charges', where: 'transaction_id = ?', whereArgs: [transactionId]);

      // 6. APPLY NEW ITEMS, CHARGES, & STOCK
      for (final c in charges) {
        await txn.insert('transaction_charges', {
          'transaction_id': transactionId,
          'charge_type': c.type,
          'amount': c.amount,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      for (final item in newItems) {
        final productId = item['product_id'] as int;
        final baseQty = (item['base_quantity'] as num).toDouble();
        final price = (item['price'] as num).toDouble();
        int? finalBatchId = item['batch_id'] as int?;

        if (isPurchase) {
          final batchQuery = await txn.query('stock_batches', where: 'source_transaction_id = ? AND product_id = ?', whereArgs: [transactionId, productId], limit: 1);
          if (batchQuery.isNotEmpty) {
            final batch = batchQuery.first;
            final received = (batch['received_qty'] as num).toDouble();
            final remaining = (batch['remaining_qty'] as num).toDouble();
            final soldQty = received - remaining;
            
            await txn.update('stock_batches', {
              'received_qty': baseQty,
              'remaining_qty': baseQty - soldQty,
              'purchase_rate': price,
              'container_no': newBillNo,
            }, where: 'id = ?', whereArgs: [batch['id']]);
            finalBatchId = batch['id'] as int;
          } else {
            final autoBatchNo = await StockBatchDao.getNextBatchNo(db: txn, productId);
            finalBatchId = await txn.insert('stock_batches', {
              'product_id': productId,
              'supplier_id': newPartyId,
              'source_transaction_id': transactionId,
              'received_qty': baseQty,
              'remaining_qty': baseQty,
              'purchase_rate': price,
              'container_no': newBillNo ?? autoBatchNo,
              'received_at': DateTime.now().toIso8601String(),
            });
          }
        }

        if (isSale) {
          if (finalBatchId == null) throw Exception('Batch must be selected for all sale items');
          
          final batchQuery = await txn.query('stock_batches', where: 'id = ?', whereArgs: [finalBatchId], limit: 1);
          if (batchQuery.isEmpty) throw Exception('Selected batch not found');
          final remaining = (batchQuery.first['remaining_qty'] as num).toDouble();
          if (remaining < baseQty) throw Exception('Insufficient stock in selected batch');

          await txn.rawUpdate(
            'UPDATE stock_batches SET remaining_qty = remaining_qty - ? WHERE id = ?',
            [baseQty, finalBatchId],
          );
          
          if (saleMode == 'RESERVED') {
             await txn.rawUpdate(
               'UPDATE products SET reserved_qty = reserved_qty + ? WHERE id = ?',
               [baseQty, productId]
             );
          }
        }

        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': productId,
          'batch_id': finalBatchId,
          'quantity': item['quantity'],
          'base_quantity': baseQty,
          'price': price,
          'sale_unit': item['sale_unit'],
          'base_unit': item['base_unit'],
        });
      }

      // 7. HEADER & PAYMENTS
      await txn.update('transactions', {
        'party_id': newPartyId,
        'bill_no': newBillNo,
        'total': newTotal,
      }, where: 'id = ?', whereArgs: [transactionId]);

      final paymentDetailId = await txn.insert('payment_details', {
        'transaction_id': transactionId,
        'payment_type': paymentTypeStr,
        'bank_name': paymentType == PaymentType.credit ? bank : null,
        'account': paymentType == PaymentType.credit ? account : null,
        'ref': paymentType == PaymentType.credit ? ref : null,
        'payment_date': paymentDate.toIso8601String(),
      });

      if (paidAmount > 0) {
        await txn.insert('cash_entries', {
          'transaction_id': transactionId,
          'payment_detail_id': paymentDetailId,
          'type': flow == CashFlow.cashIn ? 'in' : 'out',
          'amount': paidAmount,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      final remainingAmount = newTotal - paidAmount;
      if (remainingAmount > 0) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance + ? WHERE id = ?',
          [remainingAmount, newPartyId],
        );
      }

      // 8. DOUBLE-ENTRY ACCOUNTING
      final partyRow = await txn.query('parties', where: 'id = ?', whereArgs: [newPartyId], limit: 1);
      final partyName = partyRow.first['name'] as String;
      final accounts = await AccountService.ensureDefaultAccounts(businessId, db: txn);
      final journalLines = <JournalLine>[];

      if (flow == CashFlow.cashIn) {
        if (paidAmount > 0) journalLines.add(JournalLine(accountId: accounts['Cash']!, debit: paidAmount));
        if (remainingAmount > 0) {
          final partyAccountId = await AccountService.getOrCreatePartyAccount(
            db: txn, businessId: businessId, partyId: newPartyId, partyName: partyName, type: 'asset',
          );
          journalLines.add(JournalLine(accountId: partyAccountId, debit: remainingAmount));
        }
        journalLines.add(JournalLine(accountId: accounts['Sales']!, credit: newTotal));
      } else {
        journalLines.add(JournalLine(accountId: accounts['Purchases']!, debit: newTotal));
        if (paidAmount > 0) journalLines.add(JournalLine(accountId: accounts['Cash']!, credit: paidAmount));
        if (remainingAmount > 0) {
          final partyAccountId = await AccountService.getOrCreatePartyAccount(
            db: txn, businessId: businessId, partyId: newPartyId, partyName: partyName, type: 'liability',
          );
          journalLines.add(JournalLine(accountId: partyAccountId, credit: remainingAmount));
        }
      }

      await JournalService.post(
        db: txn,
        businessId: businessId,
        description: flow == CashFlow.cashIn ? 'Sale Transaction (Edited)' : 'Purchase Transaction (Edited)',
        source: flow == CashFlow.cashIn ? 'sale' : 'purchase',
        sourceId: transactionId,
        lines: journalLines,
      );
    });
  }'''

# Find the start of the block
start_idx = code.find('static Future<void> updateTransaction(')
if start_idx == -1:
    print("Function not found!")
    exit(1)

# Find the matching closing brace for the function
brace_count = 0
in_function = False
end_idx = -1

for i in range(start_idx, len(code)):
    if code[i] == '{':
        in_function = True
        brace_count += 1
    elif code[i] == '}':
        brace_count -= 1
        if in_function and brace_count == 0:
            end_idx = i + 1
            break

if end_idx == -1:
    print("Could not find end of function!")
    exit(1)

final_code = code[:start_idx] + new_code + code[end_idx:]

with open('lib/services/transaction_service.dart', 'w', encoding='utf-8') as f:
    f.write(final_code)

print("Successfully replaced updateTransaction")
