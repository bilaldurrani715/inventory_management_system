import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/models/transaction_charge.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/services/account_service.dart';
import 'package:inventory_management_system/services/journal_service.dart';
import '../data/daos/stockBatchDao.dart';

class TransactionService {
  TransactionService._();


  static Future<void> createTransaction({
    required int businessId,
    required CashFlow flow,
    required PaymentType paymentType,
    required int partyId,
    required String billNo,
    required List<TransactionItemInput> items,
    required List<TransactionCharge> charges,
    required double paidAmount,
    required DateTime paymentDate,
    required bool isReservedSale,
    String? bank,
    String? account,
    String? ref,
  }) async {
    final db = await DatabaseHelper.instance.database;
    await db.transaction((txn) async {
      double itemsTotal = items.fold(0, (s, i) => s + i.total);
      double chargesTotal = charges.fold(0, (s, c) => s + c.amount);
      double grandTotal = itemsTotal + chargesTotal;

      final saleMode = isReservedSale ? 'RESERVED' : 'DIRECT';
      final saleStatus = isReservedSale ? 'PENDING' : 'COMPLETED';

      final txId = await TransactionDao.createTransaction(
        db: txn,
        businessId: businessId,
        partyId: partyId,
        type: flow == CashFlow.cashIn ? 'sale' : 'purchase',
        total: grandTotal,
        billNo: billNo,
        saleMode: saleMode,
        saleStatus: saleStatus,
      );

      for (final charge in charges) {
        await txn.insert('transaction_charges', {
          'transaction_id': txId,
          'charge_type': charge.type,
          'amount': charge.amount,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      for (final item in items) {
        int? batchId = item.batchId;

        if (flow == CashFlow.cashOut) {
          batchId = await StockBatchDao.createBatch(
            db: txn,
            productId: item.productId,
            supplierId: partyId,
            containerNo: billNo,
            quantityBaseUnit: item.baseQty,
            purchaseRate: item.price,
            sourceTransactionId: txId,
          );
        } else {
          if (batchId == null) throw Exception('Batch ID is required for sales');
          if (isReservedSale) {
            await TransactionDao.reserveProductStock(
              db: txn,
              productId: item.productId,
              quantity: item.baseQty,
            );
          } else {
            await StockBatchDao.deductFromBatch(
              db: txn,
              batchId: batchId,
              quantityBaseUnit: item.baseQty,
            );
          }
        }

        await TransactionDao.addItem(
          db: txn,
          transactionId: txId,
          productId: item.productId,
          saleQty: item.saleQty,
          baseQty: item.baseQty,
          price: item.price,
          saleUnit: item.saleUnit,
          baseUnit: item.baseUnit,
          batchId: batchId,
        );
      }

      int? paymentId;
      if (paidAmount > 0 || paymentType != PaymentType.cash) {
        paymentId = await TransactionDao.savePaymentDetails(
          db: txn,
          transactionId: txId,
          paymentType: paymentType,
          bankName: bank,
          account: account,
          ref: ref,
          date: paymentDate,
        );
      }

      if (paidAmount > 0 && paymentId != null) {
        await TransactionDao.cashEntry(
          db: txn,
          transactionId: txId,
          paymentDetailId: paymentId,
          type: paymentType == PaymentType.cash ? 'cash' : 'bank',
          amount: paidAmount,
        );
      }

      final remaining = grandTotal - paidAmount;
      if (remaining != 0) {
        await TransactionDao.updatePartyBalance(
          db: txn,
          partyId: partyId,
          amount: remaining.abs(),
          increase: flow == CashFlow.cashIn ? remaining > 0 : remaining < 0,
        );
      }

      final accounts = await AccountService.ensureDefaultAccounts(businessId, db: txn);
      final partyName = (await txn.query('parties', where: 'id = ?', whereArgs: [partyId])).first['name'] as String;
      
      final partyAcc = await AccountService.getOrCreatePartyAccount(
        db: txn,
        businessId: businessId,
        partyId: partyId,
        partyName: partyName,
        type: flow == CashFlow.cashIn ? 'asset' : 'liability',
      );

      final lines = <JournalLine>[];
      if (flow == CashFlow.cashIn) {
        if (paidAmount > 0) lines.add(JournalLine(accountId: accounts['Cash']!, debit: paidAmount));
        if (remaining > 0) lines.add(JournalLine(accountId: partyAcc, debit: remaining));
        lines.add(JournalLine(accountId: accounts['Sales']!, credit: grandTotal));
      } else {
        lines.add(JournalLine(accountId: accounts['Purchases']!, debit: grandTotal));
        if (paidAmount > 0) lines.add(JournalLine(accountId: accounts['Cash']!, credit: paidAmount));
        if (remaining > 0) lines.add(JournalLine(accountId: partyAcc, credit: remaining));
      }

      await JournalService.post(
        db: txn,
        businessId: businessId,
        description: '${flow == CashFlow.cashIn ? 'Sale' : 'Purchase'} $billNo',
        source: 'transaction',
        sourceId: txId,
        lines: lines,
      );
    });
  }

  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required double newTotal,
    required String newBillNo,
    required int newPartyId,
    required List<TransactionCharge> charges,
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
      final oldTxQuery = await txn.query('transactions', where: 'id = ?', whereArgs: [transactionId], limit: 1);
      if (oldTxQuery.isEmpty) throw Exception('Transaction not found');
      
      final oldTx = oldTxQuery.first;
      final oldType = oldTx['type'] as String;
      final oldTotal = (oldTx['total'] as num).toDouble();
      final oldPartyId = oldTx['party_id'] as int;
      final oldSaleMode = oldTx['sale_mode'] as String?;
      final oldSaleStatus = oldTx['sale_status'] as String?;

      final oldCashEntries = await txn.query('cash_entries', where: 'transaction_id = ?', whereArgs: [transactionId]);
      double oldPaid = oldCashEntries.fold(0, (sum, row) => sum + (row['amount'] as num).toDouble());

      final oldRemaining = oldTotal - oldPaid;
      if (oldRemaining != 0) {
        await TransactionDao.updatePartyBalance(
          db: txn,
          partyId: oldPartyId,
          amount: oldRemaining.abs(),
          increase: oldType == 'sale' ? oldRemaining < 0 : oldRemaining > 0, 
        );
      }

      await txn.delete('cash_entries', where: 'transaction_id = ?', whereArgs: [transactionId]);
      await txn.delete('payment_details', where: 'transaction_id = ?', whereArgs: [transactionId]);

      final oldItems = await txn.query('transaction_items', where: 'transaction_id = ?', whereArgs: [transactionId]);

      if (oldType == 'sale') {
        for (final item in oldItems) {
          final qty = (item['base_quantity'] as num).toDouble();
          final batchId = item['batch_id'] as int;
          final productId = item['product_id'] as int;
          
          if (oldSaleMode == 'RESERVED' && oldSaleStatus != 'COMPLETED') {
            await txn.rawUpdate('UPDATE products SET reserved_qty = ROUND(reserved_qty - ?, 4) WHERE id = ?', [qty, productId]);
          } else {
            await txn.rawUpdate('UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4) WHERE id = ?', [qty, batchId]);
          }
        }
      } else {
        // Temporarily reverse physical product stock for old purchase items
        for (final item in oldItems) {
          final productId = item['product_id'] as int;
          final qty = (item['base_quantity'] as num).toDouble();
          await txn.rawUpdate('UPDATE products SET stock = ROUND(stock - ?, 4) WHERE id = ?', [qty, productId]);
        }
      }

      await txn.delete('transaction_items', where: 'transaction_id = ?', whereArgs: [transactionId]);
      await txn.delete('transaction_charges', where: 'transaction_id = ?', whereArgs: [transactionId]);

      await txn.update('transactions', {
        'total': newTotal,
        'bill_no': newBillNo,
        'party_id': newPartyId,
      }, where: 'id = ?', whereArgs: [transactionId]);

      for (final charge in charges) {
        await txn.insert('transaction_charges', {
          'transaction_id': transactionId,
          'charge_type': charge.type,
          'amount': charge.amount,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      List<int> keptBatchIds = [];

      for (final n in newItems) {
        final productId = n['product_id'] as int;
        final batchId = n['batch_id'] as int?;
        final saleQty = (n['quantity'] as num).toDouble();
        final baseQty = (n['base_quantity'] as num).toDouble();
        final price = (n['price'] as num).toDouble();

        if (oldType == 'sale') {
          if (batchId == null) throw Exception('Batch ID required for sale');
          if (oldSaleMode == 'RESERVED' && oldSaleStatus != 'COMPLETED') {
            await txn.rawUpdate('UPDATE products SET reserved_qty = ROUND(reserved_qty + ?, 4) WHERE id = ?', [baseQty, productId]);
          } else {
            await StockBatchDao.deductFromBatch(db: txn, batchId: batchId, quantityBaseUnit: baseQty);
          }
          await TransactionDao.addItem(db: txn, transactionId: transactionId, productId: productId, saleQty: saleQty, baseQty: baseQty, price: price, saleUnit: n['sale_unit'] ?? '', baseUnit: n['base_unit'] ?? '', batchId: batchId);
        } else {
          int finalBatchId;
          
          if (batchId != null && !keptBatchIds.contains(batchId)) {
            final batchQuery = await txn.query('stock_batches', where: 'id = ? AND source_transaction_id = ?', whereArgs: [batchId, transactionId]);
            if (batchQuery.isNotEmpty) {
              final batch = batchQuery.first;
              final soldQty = (batch['received_qty'] as num).toDouble() - (batch['remaining_qty'] as num).toDouble();
              if (baseQty < soldQty) throw Exception('Cannot lessen purchase qty below already sold amount (\$soldQty)');
              
              finalBatchId = batchId;
              keptBatchIds.add(finalBatchId);

              await txn.update('stock_batches', {
                'received_qty': baseQty,
                'remaining_qty': baseQty - soldQty,
                'purchase_rate': price,
                'container_no': newBillNo,
                'supplier_id': newPartyId,
                'product_id': productId,
              }, where: 'id = ?', whereArgs: [finalBatchId]);

              await txn.rawUpdate('UPDATE products SET stock = ROUND(stock + ?, 4) WHERE id = ?', [baseQty, productId]);
            } else {
              finalBatchId = await StockBatchDao.createBatch(db: txn, productId: productId, supplierId: newPartyId, containerNo: newBillNo, quantityBaseUnit: baseQty, purchaseRate: price, sourceTransactionId: transactionId);
              keptBatchIds.add(finalBatchId);
            }
          } else {
             // Self-healing attempt to recover orphaned batches from the previous bug
             final avoidList = keptBatchIds.isEmpty ? '0' : keptBatchIds.join(',');
             final unusedBatchQuery = await txn.rawQuery('SELECT id, received_qty, remaining_qty FROM stock_batches WHERE source_transaction_id = ? AND id NOT IN (' + avoidList + ') LIMIT 1', [transactionId]);
             
             if (unusedBatchQuery.isNotEmpty) {
                final batch = unusedBatchQuery.first;
                final soldQty = (batch['received_qty'] as num).toDouble() - (batch['remaining_qty'] as num).toDouble();
                if (baseQty < soldQty) throw Exception('Cannot lessen purchase qty below already sold amount (\$soldQty)');
                
                finalBatchId = batch['id'] as int;
                keptBatchIds.add(finalBatchId);

                await txn.update('stock_batches', {
                  'received_qty': baseQty,
                  'remaining_qty': baseQty - soldQty,
                  'purchase_rate': price,
                  'container_no': newBillNo,
                  'supplier_id': newPartyId,
                  'product_id': productId,
                }, where: 'id = ?', whereArgs: [finalBatchId]);

                await txn.rawUpdate('UPDATE products SET stock = ROUND(stock + ?, 4) WHERE id = ?', [baseQty, productId]);
             } else {
                finalBatchId = await StockBatchDao.createBatch(db: txn, productId: productId, supplierId: newPartyId, containerNo: newBillNo, quantityBaseUnit: baseQty, purchaseRate: price, sourceTransactionId: transactionId);
                keptBatchIds.add(finalBatchId);
             }
          }
          await TransactionDao.addItem(db: txn, transactionId: transactionId, productId: productId, saleQty: saleQty, baseQty: baseQty, price: price, saleUnit: n['sale_unit'] ?? '', baseUnit: n['base_unit'] ?? '', batchId: finalBatchId);
        }
      }

      // Cleanup orphaned batches permanently
      if (oldType == 'purchase') {
        final allBatches = await txn.query('stock_batches', where: 'source_transaction_id = ?', whereArgs: [transactionId]);
        for (final b in allBatches) {
          final id = b['id'] as int;
          if (!keptBatchIds.contains(id)) {
            final soldQty = (b['received_qty'] as num).toDouble() - (b['remaining_qty'] as num).toDouble();
            if (soldQty > 0) throw Exception('Cannot remove a purchased item because it has already been partially sold (\$soldQty sold).');
            await txn.delete('stock_batches', where: 'id = ?', whereArgs: [id]);
          }
        }
      }

      int? paymentId;
      if (paidAmount > 0 || paymentTypeStr != 'cash') {
        paymentId = await TransactionDao.savePaymentDetails(db: txn, transactionId: transactionId, paymentType: paymentTypeStr == 'cash' ? PaymentType.cash : PaymentType.credit, bankName: bank, account: account, ref: ref, date: paymentDate);
      }
      if (paidAmount > 0 && paymentId != null) {
        await TransactionDao.cashEntry(db: txn, transactionId: transactionId, paymentDetailId: paymentId, type: paymentTypeStr, amount: paidAmount);
      }

      final newRemaining = newTotal - paidAmount;
      if (newRemaining != 0) {
        await TransactionDao.updatePartyBalance(
          db: txn,
          partyId: newPartyId,
          amount: newRemaining.abs(),
          increase: oldType == 'sale' ? newRemaining > 0 : newRemaining < 0,
        );
      }

      await txn.rawDelete('DELETE FROM journal_lines WHERE journal_entry_id IN (SELECT id FROM journal_entries WHERE source_id = ? AND source = ?)', [transactionId, 'transaction']);
      await txn.delete('journal_entries', where: 'source_id = ? AND source = ?', whereArgs: [transactionId, 'transaction']);

      final accounts = await AccountService.ensureDefaultAccounts(businessId, db: txn);
      final partyName = (await txn.query('parties', where: 'id = ?', whereArgs: [newPartyId])).first['name'] as String;
      final partyAcc = await AccountService.getOrCreatePartyAccount(db: txn, businessId: businessId, partyId: newPartyId, partyName: partyName, type: oldType == 'sale' ? 'asset' : 'liability');

      final lines = <JournalLine>[];
      if (oldType == 'sale') {
        if (paidAmount > 0) lines.add(JournalLine(accountId: accounts['Cash']!, debit: paidAmount));
        if (newRemaining > 0) lines.add(JournalLine(accountId: partyAcc, debit: newRemaining));
        lines.add(JournalLine(accountId: accounts['Sales']!, credit: newTotal));
      } else {
        lines.add(JournalLine(accountId: accounts['Purchases']!, debit: newTotal));
        if (paidAmount > 0) lines.add(JournalLine(accountId: accounts['Cash']!, credit: paidAmount));
        if (newRemaining > 0) lines.add(JournalLine(accountId: partyAcc, credit: newRemaining));
      }

       await JournalService.post(db: txn, businessId: businessId, description: '${oldType == 'sale' ? 'Sale' : 'Purchase'} $newBillNo (Updated)', source: 'transaction', sourceId: transactionId, lines: lines);
    });
  }


  static Future<void> deleteTransaction(int transactionId) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
      // 1️⃣ Get transaction
      final tx = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );

      if (tx.isEmpty) {
        throw Exception('Transaction not found');
      }

      final type = tx.first['type'] as String;
      final partyId = tx.first['party_id'] as int?;
      final total = (tx.first['total'] as num).toDouble();
      final saleMode = tx.first['sale_mode'] as String?;

      // 🔒 Block only released reserved sales
      if (type == 'sale' &&
          saleMode == 'RESERVED') {
        throw Exception(
          'Released reserved sale cannot be deleted from dashboard.',
        );
      }

      // 2️⃣ Get transaction items
      final items = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );



      // 3️⃣ STOCK REVERSAL
      for (final item in items) {
        final productId = item['product_id'] as int;
        final baseQty =
            (item['base_quantity'] as num?)?.toDouble() ??
            (item['quantity'] as num).toDouble();

        /// SALE DELETE → RESTORE FIFO
        if (type == 'sale') {
          double remainingToRestore = baseQty;

          while (remainingToRestore > 0) {

            final batch = await txn.rawQuery(
              '''
            SELECT id, remaining_qty, received_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty < received_qty
            ORDER BY received_at ASC
            LIMIT 1
          ''',
              [productId],
            );

            if (batch.isEmpty) break;

            final batchId = batch.first['id'] as int;
            final remainingQty = (batch.first['remaining_qty'] as num)
                .toDouble();
            final receivedQty = (batch.first['received_qty'] as num).toDouble();

            final canRestore = receivedQty - remainingQty;
            final restoreQty = remainingToRestore > canRestore
                ? canRestore
                : remainingToRestore;

            await txn.rawUpdate(
              '''
            UPDATE stock_batches
            SET remaining_qty = ROUND(remaining_qty + ?, 4)
            WHERE id = ?
          ''',
              [restoreQty, batchId],
            );

            remainingToRestore -= restoreQty;
          }
        }

        /// PURCHASE DELETE → BLOCK IF SOLD
        if (type == 'purchase') {
          final soldCheck = await txn.rawQuery(
            '''
          SELECT SUM(received_qty - remaining_qty) AS sold
          FROM stock_batches
          WHERE source_transaction_id = ?
            AND product_id = ?
        ''',
            [transactionId, productId],
          );

          final sold = (soldCheck.first['sold'] as num?)?.toDouble() ?? 0;

          if (sold > 0) {
            throw Exception('Cannot delete purchase. Stock already sold.');
          }

          await txn.delete(
            'stock_batches',
            where: 'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
          );
        }
      }

      // 4️⃣ Reverse party balance
      if (partyId != null) {
        await txn.rawUpdate(
          '''
        UPDATE parties
        SET balance = ROUND(balance - ?, 4)
        WHERE id = ?
      ''',
          [total, partyId],
        );
      }

      // 5️⃣ Delete journal entries
      await txn.rawDelete(
        '''
      DELETE FROM journal_lines
      WHERE journal_entry_id IN (
        SELECT id FROM journal_entries WHERE source_id = ?
      )
    ''',
        [transactionId],
      );

      await txn.delete(
        'journal_entries',
        where: 'source_id = ?',
        whereArgs: [transactionId],
      );

      // 6️⃣ Delete children
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      await txn.delete(
        'cash_entries',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      await txn.delete(
        'payment_details',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      await txn.delete(
        'transaction_charges',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      // 7️⃣ Delete transaction
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [transactionId],
      );
    });
  }
}








class TransactionItemInput {
  final int productId;
  final int? supplierId;
  final int? batchId;
  final double saleQty;
  final double baseQty;
  final String saleUnit;
  final String baseUnit;
  final double price;

  TransactionItemInput({
    required this.productId,
    required this.saleQty,
    required this.baseQty,
    required this.saleUnit,
    required this.baseUnit,
    required this.price,
    this.supplierId,
    this.batchId,
  });

  double get total => saleQty * price;
}
