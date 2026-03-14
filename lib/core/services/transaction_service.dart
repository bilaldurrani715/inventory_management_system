import '../../database/database_helper.dart';
import '../../database/stockBatchDao.dart';
import '../../database/transaction_dao.dart';
import '../Models/transaction_charge.dart';
import '../domain/enums/cash_type.dart';
import '../domain/enums/payment_type.dart';
import '../features/Services/account_service.dart';
import '../features/Services/journal_service.dart';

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
    if (billNo.isEmpty) {
      throw Exception('Bill number is required');
    }

    if (items.isEmpty) {
      throw Exception('Add at least one product');
    }

    final productTotal =
    items.fold<double>(0, (s, i) => s + i.total);

    final chargesTotal =
    charges.fold<double>(0, (s, c) => s + c.amount);

    final totalAmount = productTotal + chargesTotal;

    // =========================
    // VALIDATION
    // =========================
    for (final i in items) {
      if (i.baseQty <= 0 || i.saleQty <= 0 || i.price <= 0) {
        throw Exception('Invalid quantity or price');
      }
    }

    if (flow == CashFlow.cashIn) {
      final exists = await TransactionDao.billExists(
        db: txn,
        billNo: billNo,
        type: 'sale',
      );
      if (exists) {
        throw Exception('Bill number already exists');
      }

      for (final i in items) {
        if (i.batchId == null) {
          throw Exception('Select batch for all products');
        }

        final stock = await StockBatchDao.getTotalStock(
          db: txn,
          productId: i.productId,
        );

        if (i.baseQty > stock) {
          throw Exception('Not enough stock');
        }
      }
    } else {
      final exists = await StockBatchDao.batchExists(
        db: txn,
          billNo);
      if (exists) {
        throw Exception('Batch number already exists');
      }
    }

    // =========================
    // CREATE TRANSACTION
    // =========================
    final txId = await TransactionDao.createTransaction(
      db: txn,
      businessId: businessId,
      partyId: partyId,
      type: flow == CashFlow.cashIn ? 'sale' : 'purchase',
      total: totalAmount,
      billNo: billNo,
      saleMode: isReservedSale ? 'RESERVED' : 'DIRECT',
      saleStatus: isReservedSale ? 'RESERVED' : 'COMPLETED',
    );

    for (final c in charges) {
      await txn.insert('transaction_charges', {
        'transaction_id': txId,
        'charge_type': c.type,
        'amount': c.amount,
        'created_at': DateTime.now().toIso8601String(),
      });
    }


      // =========================
      // ITEMS + STOCK
      // =========================
      for (final i in items) {
        if (flow == CashFlow.cashOut) {
          final autoBatchNo =
          await StockBatchDao.getNextBatchNo(
            db: txn,
              i.productId);

          final batchId = await StockBatchDao.createBatch(
            db: txn,
            productId: i.productId,
            supplierId: partyId,
            containerNo: autoBatchNo,
            quantityBaseUnit: i.baseQty,
            purchaseRate: i.price,
            sourceTransactionId: txId,
          );

          await TransactionDao.addItem(
            db: txn,
            transactionId: txId,
            productId: i.productId,
            saleQty: i.saleQty,
            baseQty: i.baseQty,
            saleUnit: i.saleUnit,
            baseUnit: i.baseUnit,
            price: i.price,
            batchId: batchId,
          );
        } else {
          await TransactionDao.addItem(
            db: txn,
            transactionId: txId,
            productId: i.productId,
            saleQty: i.saleQty,
            baseQty: i.baseQty,
            saleUnit: i.saleUnit,
            baseUnit: i.baseUnit,
            price: i.price,
            batchId: i.batchId!,
          );

          await StockBatchDao.deductFromBatch(
            db: txn,
            batchId: i.batchId!,
            quantityBaseUnit: i.baseQty,
          );

          if (isReservedSale) {
            await TransactionDao.reserveProductStock(
              db: txn,
              productId: i.productId,
              quantity: i.baseQty,
            );
          }
        }
      }

    // =========================
    // PAYMENT DETAILS
    // =========================


    final paymentDetailId = await TransactionDao.savePaymentDetails(
      db: txn,
      transactionId: txId,
      paymentType: paymentType,
      bankName: paymentType == PaymentType.credit ? bank : null,
      account: paymentType == PaymentType.credit ? account : null,
      ref: paymentType == PaymentType.credit ? ref : null,
      date: paymentDate,
    );

      // =========================
      // CASH
      // =========================
      final remaining = totalAmount - paidAmount;

      if (paidAmount > 0) {
        await TransactionDao.cashEntry(
          db: txn,
          transactionId: txId,
          paymentDetailId: paymentDetailId,
          type: flow == CashFlow.cashIn ? 'in' : 'out',
          amount: paidAmount,
        );
      }

      if (remaining > 0) {
        await TransactionDao.updatePartyBalance(
          db: txn,
          partyId: partyId,
          amount: remaining,
          increase: flow == CashFlow.cashIn,
        );
      }



    // =========================
// ACCOUNTING
// =========================

      final partyRow = await txn.query(
        'parties',
        where: 'id = ?',
        whereArgs: [partyId],
        limit: 1,
      );

      if (partyRow.isEmpty) {
        throw Exception('Party not found');
      }

      final partyName = partyRow.first['name'] as String;

      final accounts = await AccountService.ensureDefaultAccounts(
        businessId,
        db: txn,
      );

      final journalLines = <JournalLine>[];

      if (flow == CashFlow.cashIn) {
        if (paidAmount > 0) {
          journalLines.add(
            JournalLine(accountId: accounts['Cash']!, debit: paidAmount),
          );
        }

        if (remaining > 0) {
          final partyAccountId =
          await AccountService.getOrCreatePartyAccount(
            db: txn,
            businessId: businessId,
            partyId: partyId,
            partyName: partyName,
            type: 'asset',
          );

          journalLines.add(
            JournalLine(accountId: partyAccountId, debit: remaining),
          );
        }

        journalLines.add(
          JournalLine(accountId: accounts['Sales']!, credit: totalAmount),
        );
      } else {
        journalLines.add(
          JournalLine(accountId: accounts['Purchases']!, debit: totalAmount),
        );

        if (paidAmount > 0) {
          journalLines.add(
            JournalLine(accountId: accounts['Cash']!, credit: paidAmount),
          );
        }

        if (remaining > 0) {
          final partyAccountId =
          await AccountService.getOrCreatePartyAccount(
            db: txn,
            businessId: businessId,
            partyId: partyId,
            partyName: partyName,
            type: 'liability',
          );

          journalLines.add(
            JournalLine(accountId: partyAccountId, credit: remaining),
          );
        }
      }

      await JournalService.post(
        db: txn,
        businessId: businessId,
        description:
        flow == CashFlow.cashIn ? 'Sale Transaction' : 'Purchase Transaction',
        source: flow == CashFlow.cashIn ? 'sale' : 'purchase',
        sourceId: txId,
        lines: journalLines,
      );
    });
  }


  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required List<TransactionCharge> charges,
    required double newTotal,
    required String? newBillNo,
    required int newPartyId,
  }) async {
    final db = await DatabaseHelper.instance.database;

    await db.transaction((txn) async {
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
      final saleMode = tx.first['sale_mode'] as String?;
      final saleStatus = tx.first['sale_status'] as String?;
      final oldPartyId = tx.first['party_id'] as int?;
      final oldTotal = (tx.first['total'] as num).toDouble();

      final isSale = type == 'sale';
      final isPurchase = type == 'purchase';

      /// 🔒 BLOCK editing of released reserved sales
      if (isSale &&
          saleMode == 'RESERVED' &&
          saleStatus == 'COMPLETED') {
        throw Exception(
          'Released reserved sale cannot be edited.',
        );
      }

      /// ===============================
      /// 1️⃣ LOAD OLD ITEMS
      /// ===============================
      final oldItems = await txn.query(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// 2️⃣ REVERSE OLD STOCK (SALE)
      /// ===============================
      if (isSale) {
        for (final item in oldItems) {
          final productId = item['product_id'] as int;
          final baseQty =
          (item['base_quantity'] as num).toDouble();

          double restoreQty = baseQty;

          while (restoreQty > 0) {
            final batch = await txn.rawQuery('''
            SELECT id, remaining_qty, received_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty < received_qty
            ORDER BY received_at ASC
            LIMIT 1
          ''', [productId]);

            if (batch.isEmpty) break;

            final batchId = batch.first['id'] as int;
            final remaining =
            (batch.first['remaining_qty'] as num).toDouble();
            final received =
            (batch.first['received_qty'] as num).toDouble();

            final canRestore = received - remaining;
            final restore =
            restoreQty > canRestore ? canRestore : restoreQty;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty + ? WHERE id = ?',
              [restore, batchId],
            );

            restoreQty -= restore;
          }
        }
      }

      /// ===============================
      /// 3️⃣ VALIDATE PURCHASE REDUCTION
      /// ===============================
      if (isPurchase) {
        for (final old in oldItems) {
          final productId = old['product_id'] as int;

          final batch = await txn.query(
            'stock_batches',
            where:
            'source_transaction_id = ? AND product_id = ?',
            whereArgs: [transactionId, productId],
            limit: 1,
          );

          if (batch.isEmpty) continue;

          final received =
          (batch.first['received_qty'] as num).toDouble();
          final remaining =
          (batch.first['remaining_qty'] as num).toDouble();

          final soldQty = received - remaining;

          final newItem = newItems
              .where((e) => e['product_id'] == productId)
              .toList();

          if (newItem.isEmpty) {
            if (soldQty > 0) {
              throw Exception(
                'Cannot remove product. Already sold $soldQty',
              );
            }
          } else {
            final newBase =
            (newItem.first['base_quantity'] as num)
                .toDouble();

            if (newBase < soldQty) {
              throw Exception(
                'Cannot reduce below sold quantity ($soldQty)',
              );
            }
          }
        }


        await txn.delete(
          'stock_batches',
          where: 'source_transaction_id = ?',
          whereArgs: [transactionId],
        );
      }

      /// ===============================
      /// 4️⃣ REVERSE OLD PARTY BALANCE
      /// ===============================
      if (oldPartyId != null) {
        await txn.rawUpdate(
          'UPDATE parties SET balance = balance - ? WHERE id = ?',
          [oldTotal, oldPartyId],
        );
      }

      /// ===============================
      /// 5️⃣ DELETE OLD ITEMS
      /// ===============================
      await txn.delete(
        'transaction_items',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      /// remove previous charges
      await txn.delete(
        'transaction_charges',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );

      for (final c in charges) {
        await txn.insert('transaction_charges', {
          'transaction_id': transactionId,
          'charge_type': c.type,
          'amount': c.amount,
          'created_at': DateTime.now().toIso8601String(),
        });
      }



      /// ===============================
      /// 6️⃣ INSERT NEW ITEMS
      /// ===============================
      for (final item in newItems) {
        final productId = item['product_id'] as int;
        final baseQty =
        (item['base_quantity'] as num).toDouble();
        final price =
        (item['price'] as num).toDouble();

        await txn.insert('transaction_items', {
          'transaction_id': transactionId,
          'product_id': productId,
          'batch_id': item['batch_id'],
          'quantity': item['quantity'],
          'base_quantity': baseQty,
          'price': price,
          'sale_unit': item['sale_unit'],
          'base_unit': item['base_unit'],
        });



        /// SALE → Deduct FIFO again
        if (isSale) {
          double deductQty = baseQty;

          while (deductQty > 0) {
            final batch = await txn.rawQuery('''
            SELECT id, remaining_qty
            FROM stock_batches
            WHERE product_id = ?
              AND remaining_qty > 0
            ORDER BY received_at ASC
            LIMIT 1
          ''', [productId]);

            if (batch.isEmpty) {
              throw Exception('Insufficient stock');
            }

            final batchId = batch.first['id'] as int;
            final remaining =
            (batch.first['remaining_qty'] as num)
                .toDouble();

            final deduct =
            deductQty > remaining ? remaining : deductQty;

            await txn.rawUpdate(
              'UPDATE stock_batches SET remaining_qty = remaining_qty - ? WHERE id = ?',
              [deduct, batchId],
            );

            deductQty -= deduct;
          }
        }

        /// PURCHASE → Recreate batch
        if (isPurchase) {
          await txn.insert('stock_batches', {
            'product_id': productId,
            'supplier_id': newPartyId,
            'source_transaction_id': transactionId,
            'received_qty': baseQty,
            'remaining_qty': baseQty,
            'purchase_rate': price,
            'container_no': newBillNo,
            'received_at':
            DateTime.now().toIso8601String(),
          });
        }
      }

      /// ===============================
      /// 7️⃣ UPDATE HEADER
      /// ===============================
      await txn.update(
        'transactions',
        {
          'party_id': newPartyId,
          'bill_no': newBillNo,
          'total': newTotal,
        },
        where: 'id = ?',
        whereArgs: [transactionId],
      );

      /// ===============================
      /// 8️⃣ APPLY NEW BALANCE
      /// ===============================
      await txn.rawUpdate(
        'UPDATE parties SET balance = balance + ? WHERE id = ?',
        [newTotal, newPartyId],
      );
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
            SET remaining_qty = remaining_qty + ?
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
        SET balance = balance - ?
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
