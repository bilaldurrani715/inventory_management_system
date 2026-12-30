import 'dart:convert';
import '../data/daos/sale_custom_fields_dao.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/models/transaction_charge.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/services/account_service.dart';
import 'package:inventory_management_system/services/journal_service.dart';
import '../data/daos/stock_batch_dao.dart';
import '../data/daos/investor_dao.dart';
import '../data/daos/product_materials_dao.dart';
import '../data/daos/party_dao.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';

class TransactionService {
  TransactionService._();

  static Future<void> _recordInvestorProfitLoss(DatabaseExecutor txn, int batchId, double qtySold, double revenue) async {
    final batch = await txn.query('stock_batches', where: 'id = ?', whereArgs: [batchId]);
    if (batch.isNotEmpty && batch.first['investor_id'] != null) {
      final investorId = batch.first['investor_id'] as int;
      final purchaseRate = (batch.first['purchase_rate'] as num).toDouble();
      final cost = qtySold * purchaseRate;
      final profit = revenue - cost;
      await InvestorDao.addTransaction(
        db: txn,
        investorId: investorId,
        type: profit > 0 ? 'PROFIT' : 'LOSS',
        amount: profit.abs(),
        note: 'Profit/Loss from Sale',
      );
    }
  }

  static Future<void> _restorePhysicalStock(
    DatabaseExecutor txn,
    int productId,
    double qtyToRestore,
  ) async {
    if (qtyToRestore <= 0) return;
    
    // Find the latest active batch for this product
    final batches = await txn.query(
      'stock_batches',
      where: 'product_id = ? AND is_deleted = 0',
      whereArgs: [productId],
      orderBy: 'id DESC', // LIFO restore
      limit: 1,
    );

    if (batches.isNotEmpty) {
      final batchId = batches.first['id'] as int;
      await txn.rawUpdate(
        'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
        [qtyToRestore, DateTime.now().toIso8601String(), batchId],
      );
    } else {
      AppLogger.w('No physical stock batch found to restore product $productId');
    }
  }

  static double _round(double value) => double.parse(value.toStringAsFixed(4));

  static Future<double> _resolveItemCostRate(
    DatabaseExecutor txn,
    int productId,
    int? batchId,
  ) async {
    double itemCostRate = 0.0;
    if (batchId != null) {
      final bRes = await txn.rawQuery(
        'SELECT purchase_rate FROM stock_batches WHERE id = ?',
        [batchId],
      );
      if (bRes.isNotEmpty) {
        itemCostRate = (bRes.first['purchase_rate'] as num?)?.toDouble() ?? 0.0;
      }
    }
    if (itemCostRate == 0.0) {
      final pRes = await txn.rawQuery(
        'SELECT cost_price FROM products WHERE id = ?',
        [productId],
      );
      if (pRes.isNotEmpty) {
        itemCostRate = (pRes.first['cost_price'] as num?)?.toDouble() ?? 0.0;
      }
    }
    if (itemCostRate == 0.0) {
      final latestBatchRes = await txn.rawQuery(
        'SELECT purchase_rate FROM stock_batches WHERE product_id = ? AND purchase_rate > 0 ORDER BY id DESC LIMIT 1',
        [productId],
      );
      if (latestBatchRes.isNotEmpty) {
        itemCostRate =
            (latestBatchRes.first['purchase_rate'] as num?)?.toDouble() ?? 0.0;
      }
    }
    if (itemCostRate == 0.0) {
      final latestPurchRes = await txn.rawQuery('''
        SELECT price FROM transaction_items ti2 
        JOIN transactions t2 ON t2.id = ti2.transaction_id 
        WHERE ti2.product_id = ? AND t2.type = 'purchase' AND ti2.price > 0 
        ORDER BY ti2.id DESC LIMIT 1
      ''', [productId]);
      if (latestPurchRes.isNotEmpty) {
        itemCostRate =
            (latestPurchRes.first['price'] as num?)?.toDouble() ?? 0.0;
      }
    }
    return itemCostRate;
  }

  static Future<int> createTransaction({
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
    double discount = 0.0,
    double discountPercent = 0.0,
    String? bank,
    String? account,
    String? ref,
    String? salesman,
    String? vehicleNo,
    bool isReturn = false,
    int? bankAccountId,
    String saleChannel = 'WHOLESALE',
    String? customerDetails,
  }) async {
    try {
      final db = await DatabaseHelper.instance.database;
      final createdTxId = await db.transaction<int>((txn) async {
        double itemsTotal = _round(items.fold(0.0, (s, i) => s + i.total));
        double saleChargesTotal = flow == CashFlow.cashIn
            ? charges.fold<double>(0.0, (s, c) => s + c.amount)
            : 0.0;
        double grandTotal = _round(itemsTotal - discount + saleChargesTotal);

        final saleMode = isReservedSale ? 'RESERVED' : 'DIRECT';
        final saleStatus = isReservedSale ? 'RESERVED' : 'COMPLETED';
        final txType = flow == CashFlow.cashIn ? 'sale' : 'purchase';

        String finalBillNo = billNo;
        if (finalBillNo.isNotEmpty &&
            finalBillNo != 'Opening Balance' &&
            finalBillNo != 'Quotation' &&
            !finalBillNo.startsWith('RET-')) {
          final exists = await TransactionDao.billExists(
            db: txn,
            businessId: businessId,
            billNo: finalBillNo,
            type: txType,
          );
          if (exists) {
            final nextNo = flow == CashFlow.cashIn
                ? await TransactionDao.getNextSaleBillNo(businessId, db: txn)
                : await TransactionDao.getNextPurchaseBillNo(businessId, db: txn);
            AppLogger.w('⚠️ Duplicate bill_no $finalBillNo detected. Auto-assigning unique bill_no: $nextNo');
            finalBillNo = nextNo;
          }
        }

        final txId = await TransactionDao.createTransaction(
          db: txn,
          businessId: businessId,
          partyId: partyId,
          type: txType,
          total: grandTotal,
          discount: discount,
          discountPercent: discountPercent,
          billNo: finalBillNo,
          salesman: salesman,
          vehicleNo: vehicleNo,
          saleMode: saleMode,
          saleStatus: saleStatus,
          transactionDate: paymentDate,
          isReturn: isReturn ? 1 : 0,
          saleChannel: saleChannel,
          customerDetails: customerDetails,
        );

        for (final charge in charges) {
          await DatabaseHelper.instance.insertSync('transaction_charges', {
            'business_id': businessId,
            'transaction_id': txId,
            'charge_type': charge.type,
            'amount': charge.amount,
            'borne_by': charge.borneBy,
            'created_at': DateTime.now().toIso8601String(),
          }, executor: txn);

          if (charge.borneBy == 'supplier') {
            // Paid to driver on behalf of supplier -> Deduct from Supplier Bill (as cash payment / ledger credit)
            final paymentDetailId = await TransactionDao.savePaymentDetails(
              db: txn,
              businessId: businessId,
              transactionId: txId,
              paymentType: PaymentType.cash,
              date: paymentDate,
              source: 'bill_charge_adjustment',
            );

            await TransactionDao.cashEntry(
              db: txn,
              businessId: businessId,
              transactionId: txId,
              paymentDetailId: paymentDetailId,
              type: 'out',
              amount: charge.amount,
              source: 'bill_charge_adjustment',
            );

            await DatabaseHelper.instance.insertSync('cash_ledger', {
              'business_id': businessId,
              'type': 'OUT',
              'source': 'SUPPLIER_PAYMENT',
              'ref_id': txId,
              'amount': charge.amount,
              'date': paymentDate.toIso8601String(),
              'note': '${charge.type.toUpperCase()} for Bill $billNo (Adjusted from Supplier)',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);
          } else if (charge.borneBy == 'customer' || flow == CashFlow.cashIn) {
            // Added directly to customer bill total (grandTotal); do not log as company expense
          } else {
            final expenseId = await DatabaseHelper.instance.insertSync('expenses', {
              'business_id': businessId,
              'title': '${charge.type.toUpperCase()} for Bill $billNo',
              'category': 'Transaction Charge',
              'amount': charge.amount,
              'expense_date': paymentDate.toIso8601String(),
              'note': 'tx_charge:$txId',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);

            await DatabaseHelper.instance.insertSync('cash_ledger', {
              'business_id': businessId,
              'type': 'OUT',
              'source': 'EXPENSE',
              'ref_id': expenseId,
              'amount': charge.amount,
              'date': paymentDate.toIso8601String(),
              'note': '${charge.type.toUpperCase()} for Bill $billNo',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);
          }
        }


        for (final item in items) {
          int? batchId = item.batchId;

          // If standard purchase, or sale return (which acts like a purchase regarding stock in)
          final bool isStockIn = (flow == CashFlow.cashOut && !isReturn) || (flow == CashFlow.cashIn && isReturn);

          if (isStockIn) {
            batchId = await StockBatchDao.createBatch(
              db: txn,
              businessId: businessId,
              productId: item.productId,
              supplierId: partyId,
              containerNo: billNo,
              vehicleNo: vehicleNo,
              quantityBaseUnit: item.baseQty,
              purchaseRate: item.price,
              sourceTransactionId: txId,
              investorId: item.investorId,
              receivedAt: paymentDate,
            );

            // 🔥 PROMPT: Also update products.stock cached column and cost_price
            await txn.rawUpdate(
              'UPDATE products SET stock = ROUND(stock + ?, 4), cost_price = CASE WHEN ? > 0 THEN ? ELSE cost_price END, is_synced = 0, updated_at = ? WHERE id = ?',
              [
                item.baseQty,
                item.price,
                item.price,
                DateTime.now().toIso8601String(),
                item.productId,
              ],
            );

            await TransactionDao.addItem(
              db: txn,
              transactionId: txId,
              productId: item.productId,
              saleQty: item.saleQty,
              baseQty: item.baseQty,
              price: item.price,
              costRate: item.price,
              saleUnit: item.saleUnit,
              baseUnit: item.baseUnit,
              unitLength: item.unitLength,
              weightPerUnit: item.weightPerUnit,
              batchId: batchId,
              serialNo: item.serialNo,
              customAttributes: item.customAttributes,
            );
          } else {
            // 🔥 NEW: If reserved, don't deduct stock or update products.stock column yet.
            if (isReservedSale) {
              await TransactionDao.reserveProductStock(
                db: txn,
                productId: item.productId,
                quantity: item.baseQty,
              );

              final itemCostRate = (item.customCostRate != null && item.customCostRate! > 0)
                  ? item.customCostRate!
                  : await _resolveItemCostRate(txn, item.productId, null);
              await TransactionDao.addItem(
                db: txn,
                transactionId: txId,
                productId: item.productId,
                saleQty: item.saleQty,
                baseQty: item.baseQty,
                price: item.price,
                costRate: itemCostRate,
                saleUnit: item.saleUnit,
                baseUnit: item.baseUnit,
                unitLength: item.unitLength,
                weightPerUnit: item.weightPerUnit,
                batchId: null,
                serialNo: item.serialNo,
              customAttributes: item.customAttributes,
              );
            } else {
              if (batchId != null) {
                // 🛑 GUARD: Check batch available stock before deducting
                final bRes = await txn.rawQuery(
                  'SELECT remaining_qty, container_no FROM stock_batches WHERE id = ?',
                  [batchId],
                );
                if (bRes.isNotEmpty) {
                  final remaining = (bRes.first['remaining_qty'] as num).toDouble();
                  if (item.baseQty > remaining) {
                    final cNo = bRes.first['container_no'] ?? 'Selected Batch';
                    throw Exception('Cannot oversell: Batch #$cNo only has $remaining available, but entered ${item.baseQty}');
                  }
                }

                // 🔥 ALWAYS deduct from physical stock (batches)
                await StockBatchDao.deductFromBatch(
                  db: txn,
                  batchId: batchId,
                  quantityBaseUnit: item.baseQty,
                );

                await _recordInvestorProfitLoss(txn, batchId, item.baseQty, item.saleQty * item.price);

                final itemCostRate = (item.customCostRate != null && item.customCostRate! > 0)
                    ? item.customCostRate!
                    : await _resolveItemCostRate(txn, item.productId, batchId);
                await TransactionDao.addItem(
                  db: txn,
                  transactionId: txId,
                  productId: item.productId,
                  saleQty: item.saleQty,
                  baseQty: item.baseQty,
                  price: item.price,
                  costRate: itemCostRate,
                  saleUnit: item.saleUnit,
                  baseUnit: item.baseUnit,
                  unitLength: item.unitLength,
                  weightPerUnit: item.weightPerUnit,
                  batchId: batchId,
                  serialNo: item.serialNo,
              customAttributes: item.customAttributes,
                );
              } else {
                // FIFO Auto-deduct
                double remainingToDeduct = item.baseQty;
                double remainingSaleQtyToDeduct = item.saleQty;
                
                final batches = await txn.query(
                  'stock_batches',
                  where: 'product_id = ? AND remaining_qty > 0 AND is_deleted = 0',
                  whereArgs: [item.productId],
                  orderBy: 'received_at ASC',
                );

                for (final batch in batches) {
                  if (remainingToDeduct <= 0) break;
                  final bId = batch['id'] as int;
                  final available = (batch['remaining_qty'] as num).toDouble();
                  final deductQty = available >= remainingToDeduct ? remainingToDeduct : available;

                  await StockBatchDao.deductFromBatch(
                    db: txn,
                    batchId: bId,
                    quantityBaseUnit: deductQty,
                  );
                  remainingToDeduct -= deductQty;

                  final double ratio = item.baseQty > 0 ? (deductQty / item.baseQty) : 0.0;
                  final double partSaleQty = remainingToDeduct <= 0 
                      ? remainingSaleQtyToDeduct 
                      : item.saleQty * ratio;
                  remainingSaleQtyToDeduct -= partSaleQty;

                  await _recordInvestorProfitLoss(txn, bId, deductQty, partSaleQty * item.price);

                  final itemCostRate = (item.customCostRate != null && item.customCostRate! > 0)
                      ? item.customCostRate!
                      : await _resolveItemCostRate(txn, item.productId, bId);
                  await TransactionDao.addItem(
                    db: txn,
                    transactionId: txId,
                    productId: item.productId,
                    saleQty: partSaleQty,
                    baseQty: deductQty,
                    price: item.price,
                    costRate: itemCostRate,
                    saleUnit: item.saleUnit,
                    baseUnit: item.baseUnit,
                    unitLength: item.unitLength,
                    weightPerUnit: item.weightPerUnit,
                    batchId: bId,
                    serialNo: item.serialNo,
              customAttributes: item.customAttributes,
                  );
                }
                if (remainingToDeduct > 0) {
                  final pRes = await txn.query('products', columns: ['name'], where: 'id = ?', whereArgs: [item.productId]);
                  final pName = pRes.isNotEmpty ? pRes.first['name'] : 'ID ${item.productId}';
                  throw Exception('Cannot oversell: Insufficient stock for "$pName". Warehouse is short by $remainingToDeduct.');
                }
              }

              // 🔥 PROMPT: Also update products.stock cached column
              await txn.rawUpdate(
                'UPDATE products SET stock = ROUND(stock - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [
                  item.baseQty,
                  DateTime.now().toIso8601String(),
                  item.productId,
                ],
              );

              // 🏭 Deduct raw materials if this product is self-manufactured with a recipe/BOM
              await ProductMaterialsDao.deductMaterialsOnSale(
                db: txn,
                parentProductId: item.productId,
                saleBaseQty: item.baseQty,
              );
            }
          }
        }

        double supplierChargesAdjustment = 0.0;
        for (final charge in charges) {
          if (charge.borneBy == 'supplier') {
            supplierChargesAdjustment += charge.amount;
          }
        }

        final double effectiveBillTotal = (grandTotal - supplierChargesAdjustment).clamp(0.0, double.infinity);
        final double payOnBill = (paidAmount > effectiveBillTotal && effectiveBillTotal > 0) ? effectiveBillTotal : paidAmount;
        final double excessPaid = (paidAmount > effectiveBillTotal && effectiveBillTotal > 0) ? (paidAmount - effectiveBillTotal) : 0.0;

        int? paymentId;
        if (payOnBill > 0 || paymentType != PaymentType.cash) {
          paymentId = await TransactionDao.savePaymentDetails(
            db: txn,
            businessId: businessId,
            transactionId: txId,
            paymentType: paymentType,
            bankName: bank,
            account: account,
            ref: ref,
            date: paymentDate,
            source: 'bill',
          );
        }

        if (payOnBill > 0 && paymentId != null) {
          await TransactionDao.cashEntry(
            db: txn,
            businessId: businessId,
            transactionId: txId,
            paymentDetailId: paymentId,
            type: (flow == CashFlow.cashIn) 
                ? (isReturn ? 'out' : 'in') 
                : (isReturn ? 'in' : 'out'),
            amount: payOnBill,
            source: 'bill',
          );
        }

        // 🔥 OVER-AMOUNT HANDLING: If paidAmount > bill total, save excess as Advance for future bills
        if (excessPaid > 0.0001) {
          final advTxId = await DatabaseHelper.instance.insertSync('transactions', {
            'business_id': businessId,
            'party_id': partyId,
            'type': 'cash',
            'total': excessPaid,
            'bill_no': null,
            'created_at': paymentDate.toIso8601String(),
            'transaction_date': paymentDate.toIso8601String(),
          }, executor: txn, triggerSync: false);

          final advPaymentId = await DatabaseHelper.instance.insertSync('payment_details', {
            'business_id': businessId,
            'transaction_id': advTxId,
            'payment_type': paymentType == PaymentType.cash ? 'cash' : 'bank',
            'bank_name': paymentType == PaymentType.cash ? null : bank,
            'account': paymentType == PaymentType.cash ? null : account,
            'transaction_ref': paymentType == PaymentType.cash ? null : ref,
            'note': 'Advance / Overpayment from Bill #$finalBillNo',
            'payment_date': paymentDate.toIso8601String(),
            'created_at': DateTime.now().toIso8601String(),
            'source': 'bill_excess',
          }, executor: txn, triggerSync: false);

          await DatabaseHelper.instance.insertSync('cash_entries', {
            'business_id': businessId,
            'transaction_id': advTxId,
            'payment_detail_id': advPaymentId,
            'type': (flow == CashFlow.cashIn) ? 'in' : 'out',
            'amount': excessPaid,
            'note': 'Advance / Overpayment from Bill #$finalBillNo (For future bills)',
            'created_at': paymentDate.toIso8601String(),
            'source': 'lump_sum',
          }, executor: txn, triggerSync: false);
        }

        // 🔥 Bank Account Balance & Bank Transactions Integration (ONLY for Bank payments)
        final bool isBank = paymentType != PaymentType.cash;
        if (isBank && paidAmount > 0) {
          int? resolvedBankAccountId = bankAccountId;
          if (resolvedBankAccountId == null) {
            final bRes = await txn.query(
              'bank_accounts',
              where: 'business_id = ? AND is_deleted = 0 AND (account_number = ? OR bank_name = ?)',
              whereArgs: [businessId, account ?? '', bank ?? ''],
              limit: 1,
            );
            if (bRes.isNotEmpty) {
              resolvedBankAccountId = bRes.first['id'] as int;
            }
          }

          if (resolvedBankAccountId != null) {
            final String bankTxType = (flow == CashFlow.cashIn) 
                ? (isReturn ? 'WITHDRAWAL' : 'DEPOSIT') 
                : (isReturn ? 'DEPOSIT' : 'WITHDRAWAL');

            final partyRes = await txn.query('parties', columns: ['name'], where: 'id = ?', whereArgs: [partyId]);
            final partyName = partyRes.isNotEmpty ? partyRes.first['name']?.toString() ?? '' : '';

            await DatabaseHelper.instance.insertSync('bank_transactions', {
              'business_id': businessId,
              'account_id': resolvedBankAccountId,
              'type': bankTxType,
              'amount': paidAmount,
              'transaction_date': paymentDate.toIso8601String(),
              'description': '${txType == 'sale' ? 'Sale Bill' : 'Purchase Bill'} #$finalBillNo${partyName.isNotEmpty ? ' - $partyName' : ''}${excessPaid > 0.0001 ? ' (incl. Rs ${excessPaid.toStringAsFixed(0)} advance)' : ''}',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);

            final double balChange = bankTxType == 'DEPOSIT' ? paidAmount : -paidAmount;
            await txn.rawUpdate(
              'UPDATE bank_accounts SET balance = ROUND(balance + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
              [balChange, DateTime.now().toIso8601String(), resolvedBankAccountId],
            );
          }
        }

        // 🔥 ADVANCE AUTO-ADJUSTMENT: Consume available advance if this bill has pending balance
        if (!isReturn && effectiveBillTotal > payOnBill) {
          final bool isCustomer = flow == CashFlow.cashIn;
          final availableAdv = await PartyDao.getAvailableAdvance(partyId, isCustomer, db: txn);
          final billPendingBeforeAdvance = effectiveBillTotal - payOnBill;
          if (availableAdv > 0.0001 && billPendingBeforeAdvance > 0.0001) {
            final toAdjust = availableAdv >= billPendingBeforeAdvance ? billPendingBeforeAdvance : availableAdv;
            await PartyDao.consumeAdvance(
              db: txn,
              partyId: partyId,
              amountToAdjust: toAdjust,
              targetTxId: txId,
              isCustomer: isCustomer,
              transactionDate: paymentDate,
            );
          }
        }

        final remaining = double.parse(
          (grandTotal - paidAmount - supplierChargesAdjustment).toStringAsFixed(4),
        );
        if (remaining.abs() > 0.0001) {
          if (partyId == null) {
            throw Exception('Supplier/Customer is required for credit transactions.');
          }
          // 0.0001 instead of 0 to handle tiny floats
          bool increaseBalance;
          if (flow == CashFlow.cashIn) {
            increaseBalance = isReturn ? (remaining < 0) : (remaining > 0);
          } else {
            increaseBalance = isReturn ? (remaining > 0) : (remaining < 0);
          }

          await TransactionDao.updatePartyBalance(
            db: txn,
            partyId: partyId,
            amount: remaining.abs(),
            increase: increaseBalance,
          );
        }

        final accounts = await AccountService.ensureDefaultAccounts(
          businessId,
          db: txn,
        );

        int? partyAcc;
        if (partyId != null) {
          final partyName =
              (await txn.query(
                    'parties',
                    where: 'id = ?',
                    whereArgs: [partyId],
                  )).first['name']
                  as String;

          partyAcc = await AccountService.getOrCreatePartyAccount(
            db: txn,
            businessId: businessId,
            partyId: partyId,
            partyName: partyName,
            type: flow == CashFlow.cashIn ? 'asset' : 'liability',
          );
        }

        final lines = <JournalLine>[];
        if (flow == CashFlow.cashIn) {
          if (paidAmount > 0) {
            lines.add(
              JournalLine(accountId: accounts['Cash']!, debit: paidAmount),
            );
          }
          if (remaining > 0 && partyAcc != null) {
            lines.add(JournalLine(accountId: partyAcc, debit: remaining));
          }
          lines.add(
            JournalLine(accountId: accounts['Sales']!, credit: grandTotal),
          );
        } else {
          lines.add(
            JournalLine(accountId: accounts['Purchases']!, debit: grandTotal),
          );
          final totalCashOut = paidAmount + supplierChargesAdjustment;
          if (totalCashOut > 0) {
            lines.add(
              JournalLine(accountId: accounts['Cash']!, credit: totalCashOut),
            );
          }
          if (remaining > 0 && partyAcc != null) {
            lines.add(JournalLine(accountId: partyAcc, credit: remaining));
          } else if (remaining > 0 && partyAcc == null) {
            lines.add(JournalLine(accountId: accounts['Capital']!, credit: remaining));
          }
        }

        await JournalService.post(
          db: txn,
          businessId: businessId,
          description:
              '${flow == CashFlow.cashIn ? 'Sale' : 'Purchase'} $billNo',
          source: 'transaction',
          sourceId: txId,
          lines: lines,
        );
        return txId;
      });

      await PartyDao.reconcileBalance(partyId);
      return createdTxId;
    } catch (e, stack) {
      AppLogger.e('❌ createTransaction ERROR: $e', e, stack);
      rethrow;
    }
  }

  static Future<void> updateTransaction({
    required int transactionId,
    required List<Map<String, dynamic>> newItems,
    required double newTotal,
    double discount = 0.0,
    double discountPercent = 0.0,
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
    String? vehicleNo,
    int? bankAccountId,
    String? customerDetails,
  }) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        final oldTxQuery = await txn.query(
          'transactions',
          where: 'id = ?',
          whereArgs: [transactionId],
          limit: 1,
        );
        if (oldTxQuery.isEmpty) throw Exception('Transaction not found');

        final oldTx = oldTxQuery.first;
        final oldType = oldTx['type'] as String;
        final oldTotal = (oldTx['total'] as num).toDouble();
        final oldPartyId = oldTx['party_id'] as int;
        final oldSaleMode = oldTx['sale_mode'] as String?;
        final oldSaleStatus = oldTx['sale_status'] as String?;

        final oldCashEntries = await txn.query(
          'cash_entries',
          where: 'transaction_id = ? AND is_deleted = 0',
          whereArgs: [transactionId],
        );
        double oldPaid = oldCashEntries.fold(
          0,
          (sum, row) => sum + (row['amount'] as num).toDouble(),
        );

        // Calculate how much was paid via vouchers (subsequent payments)
        final otherCashEntries = await txn.query(
          'cash_entries',
          where: "transaction_id = ? AND source != 'bill' AND source != 'bill_charge_adjustment' AND is_deleted = 0",
          whereArgs: [transactionId],
        );
        double otherPaid = otherCashEntries.fold(
          0,
          (sum, row) => sum + (row['amount'] as num).toDouble(),
        );

        // The final total of the invoice includes items and charges
        final chargesSum = charges.fold<double>(0, (sum, c) => sum + c.amount);
        final finalTotal = oldType == 'sale' ? newTotal : (newTotal + chargesSum);
        // The total paid will be the existing vouchers plus the newly submitted bill paidAmount
        final totalNewPaid = otherPaid + paidAmount;

        if (finalTotal < totalNewPaid) {
          throw Exception('New total (Rs $finalTotal) cannot be less than the already paid cash (Rs $totalNewPaid). Please delete or adjust the payments in the Party Ledger first.');
        }

        final oldRemaining = _round(oldTotal - oldPaid);
        if (oldRemaining.abs() > 0.0001) {
          await TransactionDao.updatePartyBalance(
            db: txn,
            partyId: oldPartyId,
            amount: oldRemaining.abs(),
            increase: oldType == 'sale' ? oldRemaining < 0 : oldRemaining > 0,
          );
        }

        // ONLY delete the 'bill' and 'bill_charge_adjustment' payments, preserve vouchers (subsequent payments)
        await DatabaseHelper.instance.deleteSync(
          'cash_entries',
          where: "transaction_id = ? AND (source = 'bill' OR source = 'bill_charge_adjustment')",
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'payment_details',
          where: "transaction_id = ? AND (source = 'bill' OR source = 'bill_charge_adjustment')",
          whereArgs: [transactionId],
          executor: txn,
        );

        final oldItems = await txn.query(
          'transaction_items',
          where: 'transaction_id = ? AND is_deleted = 0',
          whereArgs: [transactionId],
        );

        if (oldType == 'sale') {
          for (final item in oldItems) {
            final qty = (item['base_quantity'] as num).toDouble();
            final batchId = item['batch_id'] as int?; // Safely handle null
            final productId = item['product_id'] as int;

            if (oldSaleMode == 'RESERVED' && oldSaleStatus != 'COMPLETED') {
              if (batchId == null) {
                // 🟢 Unreleased Items have batchId == null.
                // Just reverse the reserved_qty.
                await txn.rawUpdate(
                  'UPDATE products SET reserved_qty = ROUND(reserved_qty - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [qty, DateTime.now().toIso8601String(), productId],
                );
              } else {
                // 🔴 Released items have batchId != null.
                // Do NOT reverse physical stock or reserved_qty because it was settled during release.
                // The user cannot edit released items, so they will be re-inserted identically.
              }
            } else {
              // It was a direct sale OR a released reserved sale. Physical stock was affected.
              if (batchId != null) {
                await txn.rawUpdate(
                  'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [qty, DateTime.now().toIso8601String(), batchId],
                );
              } else {
                // 🔥 FIX: Restore physical stock that was deducted via FIFO without a specific batch_id
                await _restorePhysicalStock(txn, productId, qty);
              }
              // Restore products.stock cached column
              await txn.rawUpdate(
                'UPDATE products SET stock = ROUND(stock + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [qty, DateTime.now().toIso8601String(), productId],
              );

              // 🏭 Restore raw materials for reversed sale
              await ProductMaterialsDao.restoreMaterialsOnSaleReversal(
                db: txn,
                parentProductId: productId,
                saleBaseQty: qty,
              );
            }
          }
        } else {
          // Temporarily reverse physical product stock for old purchase items
          for (final item in oldItems) {
            final qty = (item['base_quantity'] as num).toDouble();
            final productId = item['product_id'] as int;

            // Reverse product stock
            await txn.rawUpdate(
              'UPDATE products SET stock = ROUND(stock - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
              [qty, DateTime.now().toIso8601String(), productId],
            );

            // Soft delete old batches created by THIS purchase
            await DatabaseHelper.instance.deleteSync(
              'stock_batches',
              where: 'source_transaction_id = ? AND product_id = ?',
              whereArgs: [transactionId, productId],
              executor: txn,
            );
          }
        }

        await DatabaseHelper.instance.deleteSync(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'transaction_charges',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );

        // Delete old expenses for charges
        final oldExpenses = await txn.query(
          'expenses',
          where: "note = ?",
          whereArgs: ['tx_charge:$transactionId'],
        );
        for (final exp in oldExpenses) {
          final expId = exp['id'];
          await DatabaseHelper.instance.deleteSync(
            'expenses',
            where: 'id = ?',
            whereArgs: [expId],
            executor: txn,
          );
          await DatabaseHelper.instance.deleteSync(
            'cash_ledger',
            where: 'source = ? AND ref_id = ?',
            whereArgs: ['EXPENSE', expId],
            executor: txn,
          );
        }

        // Delete old supplier charge adjustments
        await DatabaseHelper.instance.deleteSync(
          'cash_entries',
          where: "transaction_id = ? AND source = 'bill_charge_adjustment'",
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'cash_ledger',
          where: "source = 'SUPPLIER_PAYMENT' AND ref_id = ?",
          whereArgs: [transactionId],
          executor: txn,
        );

        await DatabaseHelper.instance.updateSync(
          'transactions',
          {
            'total': newTotal,
            'discount': discount,
            'discount_percent': discountPercent,
            'bill_no': newBillNo,
            'party_id': newPartyId,
            'vehicle_no': vehicleNo,
            'transaction_date': paymentDate.toIso8601String(),
            'customer_details': customerDetails,
            'is_deleted': 0, // Ensure it's not marked as deleted
          },
          where: 'id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );

        for (final charge in charges) {
          await DatabaseHelper.instance.insertSync('transaction_charges', {
            'business_id': businessId,
            'transaction_id': transactionId,
            'charge_type': charge.type,
            'amount': charge.amount,
            'borne_by': charge.borneBy,
            'created_at': DateTime.now().toIso8601String(),
          }, executor: txn);

          if (charge.borneBy == 'supplier') {
            final paymentDetailId = await TransactionDao.savePaymentDetails(
              db: txn,
              businessId: businessId,
              transactionId: transactionId,
              paymentType: PaymentType.cash,
              date: paymentDate,
              source: 'bill_charge_adjustment',
            );

            await TransactionDao.cashEntry(
              db: txn,
              businessId: businessId,
              transactionId: transactionId,
              paymentDetailId: paymentDetailId,
              type: 'out',
              amount: charge.amount,
              source: 'bill_charge_adjustment',
            );

            await DatabaseHelper.instance.insertSync('cash_ledger', {
              'business_id': businessId,
              'type': 'OUT',
              'source': 'SUPPLIER_PAYMENT',
              'ref_id': transactionId,
              'amount': charge.amount,
              'date': paymentDate.toIso8601String(),
              'note': '${charge.type.toUpperCase()} for Bill $newBillNo (Adjusted from Supplier)',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);
          } else if (charge.borneBy == 'customer' || oldType == 'sale') {
            // Added directly to customer bill total (newTotal); do not log as company expense
          } else {
            final expenseId = await DatabaseHelper.instance.insertSync('expenses', {
              'business_id': businessId,
              'title': '${charge.type.toUpperCase()} for Bill $newBillNo',
              'category': 'Transaction Charge',
              'amount': charge.amount,
              'expense_date': paymentDate.toIso8601String(),
              'note': 'tx_charge:$transactionId',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);

            await DatabaseHelper.instance.insertSync('cash_ledger', {
              'business_id': businessId,
              'type': 'OUT',
              'source': 'EXPENSE',
              'ref_id': expenseId,
              'amount': charge.amount,
              'date': paymentDate.toIso8601String(),
              'note': '${charge.type.toUpperCase()} for Bill $newBillNo',
              'created_at': DateTime.now().toIso8601String(),
            }, executor: txn);
          }
        }

        List<int> keptBatchIds = [];

        for (final n in newItems) {
          final productId = n['product_id'] as int;
          final batchId = n['batch_id'] as int?;
          final saleQty = (n['quantity'] as num).toDouble();
          final baseQty = (n['base_quantity'] as num).toDouble();
          final price = (n['price'] as num).toDouble();

          if (oldType == 'sale') {
            if (oldSaleMode == 'RESERVED' && oldSaleStatus != 'COMPLETED') {
              if (batchId == null) {
                // New Reservation item: No batch deduction, only reserved_qty update
                await txn.rawUpdate(
                  'UPDATE products SET reserved_qty = ROUND(reserved_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [baseQty, DateTime.now().toIso8601String(), productId],
                );

                final double? customCostRate = (n['cost_rate'] as num?)?.toDouble();
                final itemCostRate = (customCostRate != null && customCostRate > 0)
                    ? customCostRate
                    : await _resolveItemCostRate(txn, productId, null);
                await TransactionDao.addItem(
                  db: txn,
                  transactionId: transactionId,
                  productId: productId,
                  saleQty: saleQty,
                  baseQty: baseQty,
                  price: price,
                  costRate: itemCostRate,
                  saleUnit: n['sale_unit'] ?? '',
                  baseUnit: n['base_unit'] ?? '',
                  unitLength: (n['unit_length'] as num?)?.toDouble() ?? 1.0,
                  weightPerUnit:
                      (n['weight_per_unit'] as num?)?.toDouble() ?? 1.0,
                  batchId: null,
                  serialNo: n['serial_no']?.toString(),
                  customAttributes: n['custom_attributes']?.toString(),
                );
              } else {
                // Released item: Do not increase reserved_qty or deduct stock. 
                // Just insert it back identically with its batch_id.
                final double? customCostRate = (n['cost_rate'] as num?)?.toDouble();
                final itemCostRate = (customCostRate != null && customCostRate > 0)
                    ? customCostRate
                    : await _resolveItemCostRate(txn, productId, batchId);
                await TransactionDao.addItem(
                  db: txn,
                  transactionId: transactionId,
                  productId: productId,
                  saleQty: saleQty,
                  baseQty: baseQty,
                  price: price,
                  costRate: itemCostRate,
                  saleUnit: n['sale_unit'] ?? '',
                  baseUnit: n['base_unit'] ?? '',
                  unitLength: (n['unit_length'] as num?)?.toDouble() ?? 1.0,
                  weightPerUnit:
                      (n['weight_per_unit'] as num?)?.toDouble() ?? 1.0,
                  batchId: batchId,
                  serialNo: n['serial_no']?.toString(),
                  customAttributes: n['custom_attributes']?.toString(),
                );
              }
            } else {
              if (batchId != null) {
                // 🛑 GUARD: Check batch available stock before deducting
                final bRes = await txn.rawQuery(
                  'SELECT remaining_qty, container_no FROM stock_batches WHERE id = ?',
                  [batchId],
                );
                if (bRes.isNotEmpty) {
                  final remaining = (bRes.first['remaining_qty'] as num).toDouble();
                  if (baseQty > remaining) {
                    final cNo = bRes.first['container_no'] ?? 'Selected Batch';
                    throw Exception('Cannot oversell: Batch #$cNo only has $remaining available, but entered $baseQty');
                  }
                }

                await StockBatchDao.deductFromBatch(
                  db: txn,
                  batchId: batchId,
                  quantityBaseUnit: baseQty,
                );

                final double? customCostRate = (n['cost_rate'] as num?)?.toDouble();
                final itemCostRate = (customCostRate != null && customCostRate > 0)
                    ? customCostRate
                    : await _resolveItemCostRate(txn, productId, batchId);
                await TransactionDao.addItem(
                  db: txn,
                  transactionId: transactionId,
                  productId: productId,
                  saleQty: saleQty,
                  baseQty: baseQty,
                  price: price,
                  costRate: itemCostRate,
                  saleUnit: n['sale_unit'] ?? '',
                  baseUnit: n['base_unit'] ?? '',
                  unitLength: (n['unit_length'] as num?)?.toDouble() ?? 1.0,
                  weightPerUnit:
                      (n['weight_per_unit'] as num?)?.toDouble() ?? 1.0,
                  batchId: batchId,
                  serialNo: n['serial_no']?.toString(),
                  customAttributes: n['custom_attributes']?.toString(),
                );
              } else {
                // FIFO Auto-deduct
                double remainingToDeduct = baseQty;
                double remainingSaleQtyToDeduct = saleQty;
                
                final batches = await txn.query(
                  'stock_batches',
                  where: 'product_id = ? AND remaining_qty > 0 AND is_deleted = 0',
                  whereArgs: [productId],
                  orderBy: 'received_at ASC',
                );

                for (final batch in batches) {
                  if (remainingToDeduct <= 0) break;
                  final bId = batch['id'] as int;
                  final available = (batch['remaining_qty'] as num).toDouble();
                  final deductQty = available >= remainingToDeduct ? remainingToDeduct : available;

                  await StockBatchDao.deductFromBatch(
                    db: txn,
                    batchId: bId,
                    quantityBaseUnit: deductQty,
                  );
                  remainingToDeduct -= deductQty;

                  final double ratio = baseQty > 0 ? (deductQty / baseQty) : 0.0;
                  final double partSaleQty = remainingToDeduct <= 0 
                      ? remainingSaleQtyToDeduct 
                      : saleQty * ratio;
                  remainingSaleQtyToDeduct -= partSaleQty;

                  final double? customCostRate = (n['cost_rate'] as num?)?.toDouble();
                  final itemCostRate = (customCostRate != null && customCostRate > 0)
                      ? customCostRate
                      : await _resolveItemCostRate(txn, productId, bId);
                  await TransactionDao.addItem(
                    db: txn,
                    transactionId: transactionId,
                    productId: productId,
                    saleQty: partSaleQty,
                    baseQty: deductQty,
                    price: price,
                    costRate: itemCostRate,
                    saleUnit: n['sale_unit'] ?? '',
                    baseUnit: n['base_unit'] ?? '',
                    unitLength: (n['unit_length'] as num?)?.toDouble() ?? 1.0,
                    weightPerUnit:
                        (n['weight_per_unit'] as num?)?.toDouble() ?? 1.0,
                    batchId: bId,
                    serialNo: n['serial_no']?.toString(),
                    customAttributes: n['custom_attributes']?.toString(),
                  );
                }
                if (remainingToDeduct > 0) {
                  final pRes = await txn.query('products', columns: ['name'], where: 'id = ?', whereArgs: [productId]);
                  final pName = pRes.isNotEmpty ? pRes.first['name'] : 'ID $productId';
                  throw Exception('Cannot oversell: Insufficient stock for "$pName". Warehouse is short by $remainingToDeduct.');
                }
              }
              await txn.rawUpdate(
                'UPDATE products SET stock = ROUND(stock - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [baseQty, DateTime.now().toIso8601String(), productId],
              );
            }
          } else {
            int finalBatchId;

            if (batchId != null && !keptBatchIds.contains(batchId)) {
              final batchQuery = await txn.query(
                'stock_batches',
                where: 'id = ? AND source_transaction_id = ?',
                whereArgs: [batchId, transactionId],
              );
              if (batchQuery.isNotEmpty) {
                final batch = batchQuery.first;
                final soldQty = _round(
                  (batch['received_qty'] as num).toDouble() -
                      (batch['remaining_qty'] as num).toDouble(),
                );
                if (baseQty < soldQty) {
                  throw Exception(
                    'Cannot lessen purchase qty below already sold amount (\$soldQty)',
                  );
                }

                finalBatchId = batchId;
                keptBatchIds.add(finalBatchId);

                await DatabaseHelper.instance.updateSync(
                  'stock_batches',
                  {
                    'received_qty': baseQty,
                    'remaining_qty': baseQty - soldQty,
                    'purchase_rate': price,
                    'container_no': newBillNo,
                    'vehicle_no': vehicleNo,
                    'supplier_id': newPartyId,
                    'product_id': productId,
                    'received_at': paymentDate.toIso8601String(),
                    'is_deleted': 0, // Reset soft delete
                  },
                  where: 'id = ?',
                  whereArgs: [finalBatchId],
                  executor: txn,
                );

                await txn.rawUpdate(
                  'UPDATE products SET stock = ROUND(stock + ?, 4), cost_price = CASE WHEN ? > 0 THEN ? ELSE cost_price END, is_synced = 0, updated_at = ? WHERE id = ?',
                  [
                    baseQty,
                    price,
                    price,
                    DateTime.now().toIso8601String(),
                    productId,
                  ],
                );
              } else {
                finalBatchId = await StockBatchDao.createBatch(
                  db: txn,
                  businessId: businessId,
                  productId: productId,
                  supplierId: newPartyId,
                  containerNo: newBillNo,
                  vehicleNo: vehicleNo,
                  quantityBaseUnit: baseQty,
                  purchaseRate: price,
                  sourceTransactionId: transactionId,
                  receivedAt: paymentDate,
                );
                keptBatchIds.add(finalBatchId);
              }
            } else {
              // Self-healing attempt to recover orphaned batches from the previous bug
              final avoidList = keptBatchIds.isEmpty
                  ? '0'
                  : keptBatchIds.join(',');
              final unusedBatchQuery = await txn.rawQuery(
                'SELECT id, received_qty, remaining_qty FROM stock_batches WHERE source_transaction_id = ? AND id NOT IN ($avoidList) LIMIT 1',
                [transactionId],
              );

              if (unusedBatchQuery.isNotEmpty) {
                final batch = unusedBatchQuery.first;
                final soldQty = _round(
                  (batch['received_qty'] as num).toDouble() -
                      (batch['remaining_qty'] as num).toDouble(),
                );
                if (baseQty < soldQty) {
                  throw Exception(
                    'Cannot lessen purchase qty below already sold amount (\$soldQty)',
                  );
                }

                finalBatchId = batch['id'] as int;
                keptBatchIds.add(finalBatchId);

                await DatabaseHelper.instance.updateSync(
                  'stock_batches',
                  {
                    'received_qty': baseQty,
                    'remaining_qty': baseQty - soldQty,
                    'purchase_rate': price,
                    'container_no': newBillNo,
                    'vehicle_no': vehicleNo,
                    'supplier_id': newPartyId,
                    'product_id': productId,
                    'received_at': paymentDate.toIso8601String(),
                    'is_deleted': 0, // Reset soft delete
                  },
                  where: 'id = ?',
                  whereArgs: [finalBatchId],
                  executor: txn,
                );

                await txn.rawUpdate(
                  'UPDATE products SET stock = ROUND(stock + ?, 4), cost_price = CASE WHEN ? > 0 THEN ? ELSE cost_price END, is_synced = 0, updated_at = ? WHERE id = ?',
                  [
                    baseQty,
                    price,
                    price,
                    DateTime.now().toIso8601String(),
                    productId,
                  ],
                );
              } else {
                finalBatchId = await StockBatchDao.createBatch(
                  db: txn,
                  businessId: businessId,
                  productId: productId,
                  supplierId: newPartyId,
                  containerNo: newBillNo,
                  vehicleNo: vehicleNo,
                  quantityBaseUnit: baseQty,
                  purchaseRate: price,
                  sourceTransactionId: transactionId,
                  receivedAt: paymentDate,
                );
                keptBatchIds.add(finalBatchId);
              }
            }
            await TransactionDao.addItem(
              db: txn,
              transactionId: transactionId,
              productId: productId,
              saleQty: saleQty,
              baseQty: baseQty,
              price: price,
              costRate: price,
              saleUnit: n['sale_unit'] ?? '',
              baseUnit: n['base_unit'] ?? '',
              unitLength: (n['unit_length'] as num?)?.toDouble() ?? 1.0,
              weightPerUnit: (n['weight_per_unit'] as num?)?.toDouble() ?? 1.0,
              batchId: finalBatchId,
              serialNo: n['serial_no']?.toString(),
              customAttributes: n['custom_attributes']?.toString(),
            );
          }
        }

        // Cleanup orphaned batches permanently
        if (oldType == 'purchase') {
          final allBatches = await txn.query(
            'stock_batches',
            where: 'source_transaction_id = ?',
            whereArgs: [transactionId],
          );
          for (final b in allBatches) {
            final id = b['id'] as int;
            if (!keptBatchIds.contains(id)) {
              final soldQty = _round(
                (b['received_qty'] as num).toDouble() -
                    (b['remaining_qty'] as num).toDouble(),
              );
              if (soldQty > 0.0001) {
                throw Exception(
                  'Cannot remove a purchased item because it has already been partially sold ($soldQty sold).',
                );
              }
              await DatabaseHelper.instance.deleteSync(
                'stock_batches',
                where: 'id = ?',
                whereArgs: [id],
                executor: txn,
              );
            }
          }
        }

        int? paymentId;
        if (paidAmount > 0 || paymentTypeStr != 'cash') {
          paymentId = await TransactionDao.savePaymentDetails(
            db: txn,
            businessId: businessId,
            transactionId: transactionId,
            paymentType: paymentTypeStr == 'cash'
                ? PaymentType.cash
                : PaymentType.credit,
            bankName: bank,
            account: account,
            ref: ref,
            date: paymentDate,
            source: 'bill',
          );
        }
        if (paidAmount > 0 && paymentId != null) {
          await TransactionDao.cashEntry(
            db: txn,
            businessId: businessId,
            transactionId: transactionId,
            paymentDetailId: paymentId,
            type: oldType == 'sale'
                ? 'in'
                : 'out', // Use flow direction, not payment mode
            amount: paidAmount,
            source: 'bill',
          );

          // 🔥 Bank Account Balance & Bank Transactions Integration (ONLY for Bank payments)
          final bool isBank = paymentTypeStr != 'cash';
          if (isBank) {
            int? resolvedBankAccountId = bankAccountId;
            if (resolvedBankAccountId == null) {
              final bRes = await txn.query(
                'bank_accounts',
                where: 'business_id = ? AND is_deleted = 0 AND (account_number = ? OR bank_name = ?)',
                whereArgs: [businessId, account ?? '', bank ?? ''],
                limit: 1,
              );
              if (bRes.isNotEmpty) {
                resolvedBankAccountId = bRes.first['id'] as int;
              }
            }

            if (resolvedBankAccountId != null) {
              final String bankTxType = oldType == 'sale' ? 'DEPOSIT' : 'WITHDRAWAL';
              final partyRes = await txn.query('parties', columns: ['name'], where: 'id = ?', whereArgs: [newPartyId]);
              final partyName = partyRes.isNotEmpty ? partyRes.first['name']?.toString() ?? '' : '';

              await DatabaseHelper.instance.insertSync('bank_transactions', {
                'business_id': businessId,
                'account_id': resolvedBankAccountId,
                'type': bankTxType,
                'amount': paidAmount,
                'transaction_date': paymentDate.toIso8601String(),
                'description': '${oldType == 'sale' ? 'Sale Bill' : 'Purchase Bill'} #$newBillNo${partyName.isNotEmpty ? ' - $partyName' : ''}',
                'created_at': DateTime.now().toIso8601String(),
              }, executor: txn);

              final double balChange = bankTxType == 'DEPOSIT' ? paidAmount : -paidAmount;
              await txn.rawUpdate(
                'UPDATE bank_accounts SET balance = ROUND(balance + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [balChange, DateTime.now().toIso8601String(), resolvedBankAccountId],
              );
            }
          }
        }

        double supplierChargesAdjustment = 0.0;
        for (final charge in charges) {
          if (charge.borneBy == 'supplier') {
            supplierChargesAdjustment += charge.amount;
          }
        }

        final newRemaining = _round(newTotal - paidAmount - supplierChargesAdjustment);
        if (newRemaining.abs() > 0.0001) {
          if (newPartyId == null) {
            throw Exception('Supplier/Customer is required for credit transactions.');
          }
          await TransactionDao.updatePartyBalance(
            db: txn,
            partyId: newPartyId,
            amount: newRemaining.abs(),
            increase: oldType == 'sale' ? newRemaining > 0 : newRemaining < 0,
          );
        }

        // Soft delete old journal entries and lines
        final oldJournalIds = (await txn.query(
          'journal_entries',
          columns: ['id'],
          where: 'source_id = ? AND source = ?',
          whereArgs: [transactionId, 'transaction'],
        )).map((e) => e['id'] as int).toList();
        if (oldJournalIds.isNotEmpty) {
          await DatabaseHelper.instance.deleteSync(
            'journal_lines',
            where: 'journal_entry_id IN (${oldJournalIds.join(',')})',
            whereArgs: [],
            executor: txn,
          );
          await DatabaseHelper.instance.deleteSync(
            'journal_entries',
            where: 'id IN (${oldJournalIds.join(',')})',
            whereArgs: [],
            executor: txn,
          );
        }

        final accounts = await AccountService.ensureDefaultAccounts(
          businessId,
          db: txn,
        );

        int? partyAcc;
        if (newPartyId != null) {
          final partyName = (await txn.query(
                'parties',
                where: 'id = ?',
                whereArgs: [newPartyId],
              )).first['name'] as String;
          partyAcc = await AccountService.getOrCreatePartyAccount(
            db: txn,
            businessId: businessId,
            partyId: newPartyId,
            partyName: partyName,
            type: oldType == 'sale' ? 'asset' : 'liability',
          );
        }

        final lines = <JournalLine>[];
        if (oldType == 'sale') {
          // Debits
          if (paidAmount > 0) {
            lines.add(
              JournalLine(accountId: accounts['Cash']!, debit: paidAmount),
            );
          }
          if (newRemaining > 0 && partyAcc != null) {
            lines.add(JournalLine(accountId: partyAcc, debit: newRemaining));
          }

          // Credits
          lines.add(
            JournalLine(accountId: accounts['Sales']!, credit: newTotal),
          );
          if (newRemaining < 0 && partyAcc != null) {
            lines.add(
              JournalLine(accountId: partyAcc, credit: newRemaining.abs()),
            );
          }
        } else {
          // Debits
          lines.add(
            JournalLine(accountId: accounts['Purchases']!, debit: newTotal),
          );
          if (newRemaining < 0 && partyAcc != null) {
            lines.add(
              JournalLine(accountId: partyAcc, debit: newRemaining.abs()),
            );
          }

          // Credits
          final totalCashOut = paidAmount + supplierChargesAdjustment;
          if (totalCashOut > 0) {
            lines.add(
              JournalLine(accountId: accounts['Cash']!, credit: totalCashOut),
            );
          }
          if (newRemaining > 0 && partyAcc != null) {
            lines.add(JournalLine(accountId: partyAcc, credit: newRemaining));
          } else if (newRemaining > 0 && partyAcc == null) {
            lines.add(JournalLine(accountId: accounts['Capital']!, credit: newRemaining));
          }
        }

        await JournalService.post(
          db: txn,
          businessId: businessId,
          description:
              '${oldType == 'sale' ? 'Sale' : 'Purchase'} $newBillNo (Updated)',
          source: 'transaction',
          sourceId: transactionId,
          lines: lines,
        );

        if (oldPartyId != null) {
          await PartyDao.reconcileBalance(oldPartyId, db: txn);
        }
        if (newPartyId != null && newPartyId != oldPartyId) {
          await PartyDao.reconcileBalance(newPartyId, db: txn);
        }
      });
    } catch (e, stack) {
      AppLogger.e('❌ updateTransaction ERROR: $e', e, stack);
      rethrow;
    }
  }

  static Future<void> deleteTransaction(int transactionId) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        // 1️⃣ Get transaction
        final tx = await txn.query(
          'transactions',
          where: 'id = ?',
          whereArgs: [transactionId],
          limit: 1,
        );

        if (tx.isEmpty) throw Exception('Transaction not found');

        final type = tx.first['type'] as String;
        final partyId = tx.first['party_id'] as int?;
        final total = (tx.first['total'] as num).toDouble();
        final saleMode = tx.first['sale_mode'] as String?;
        final saleStatus = tx.first['sale_status'] as String?;
        final isReturn = (tx.first['is_return'] as num?)?.toInt() == 1;

        final finalBillNo = tx.first['bill_no'] as String?;

        // 2️⃣ Get transaction items
        final items = await txn.query(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
        );

        // 3️⃣ STOCK REVERSAL
        // In createTransaction: stock is brought IN for (purchase && !isReturn) or (sale && isReturn).
        final bool wasStockIn = (type == 'purchase' && !isReturn) || (type == 'sale' && isReturn);

        for (final item in items) {
          final productId = item['product_id'] as int;
          final baseQty =
              (item['base_quantity'] as num?)?.toDouble() ??
              (item['quantity'] as num).toDouble();

          if (wasStockIn) {
            // PURCHASE or SALE RETURN DELETE → Stock came in during creation, so now it must be removed.
            final soldCheck = await txn.rawQuery(
              'SELECT SUM(received_qty - remaining_qty) AS sold FROM stock_batches WHERE source_transaction_id = ? AND product_id = ? AND is_deleted = 0',
              [transactionId, productId],
            );
            final sold = (soldCheck.first['sold'] as num?)?.toDouble() ?? 0;

            if (sold > 0) {
              throw Exception('Cannot delete ${isReturn ? 'sale return' : 'purchase'}. Stock already sold/used.');
            }

            await DatabaseHelper.instance.deleteSync(
              'stock_batches',
              where: 'source_transaction_id = ? AND product_id = ?',
              whereArgs: [transactionId, productId],
              executor: txn,
            );
            // Reverse product stock cache
            await txn.rawUpdate(
              'UPDATE products SET stock = ROUND(stock - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
              [baseQty, DateTime.now().toIso8601String(), productId],
            );
          } else {
            // SALE or PURCHASE RETURN DELETE → Stock was deducted during creation, so now restore it.
            final batchId = item['batch_id'] as int?;
            double remainingToRestore = baseQty;

            if (saleMode == 'RESERVED' && saleStatus != 'COMPLETED') {
              if (batchId != null) {
                // 🔥 OLD FLOW: Stock was deducted from specific batch
                await txn.rawUpdate(
                  'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [baseQty, DateTime.now().toIso8601String(), batchId],
                );
                await txn.rawUpdate(
                  'UPDATE products SET stock = ROUND(stock + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [baseQty, DateTime.now().toIso8601String(), productId],
                );
              }
              // Always unlock reserved qty for any reserved sale
              await txn.rawUpdate(
                'UPDATE products SET reserved_qty = ROUND(reserved_qty - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [baseQty, DateTime.now().toIso8601String(), productId],
              );
              remainingToRestore = 0; // Skip FIFO restoration
            }

            while (remainingToRestore > 0) {
              final batch = await txn.rawQuery(
                '''
              SELECT id, remaining_qty, received_qty
              FROM stock_batches
              WHERE product_id = ? AND remaining_qty < received_qty AND is_deleted = 0
              ORDER BY received_at ASC LIMIT 1
            ''',
                [productId],
              );

              if (batch.isEmpty) break;

              final bId = batch.first['id'] as int;
              final remainingQty = (batch.first['remaining_qty'] as num)
                  .toDouble();
              final receivedQty = (batch.first['received_qty'] as num)
                  .toDouble();

              final canRestore = receivedQty - remainingQty;
              final restoreQty = remainingToRestore > canRestore
                  ? canRestore
                  : remainingToRestore;

              await txn.rawUpdate(
                'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [restoreQty, DateTime.now().toIso8601String(), bId],
              );
              await txn.rawUpdate(
                'UPDATE products SET stock = ROUND(stock + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [restoreQty, DateTime.now().toIso8601String(), productId],
              );

              remainingToRestore -= restoreQty;
            }

            // 🏭 Restore raw materials for deleted sale
            await ProductMaterialsDao.restoreMaterialsOnSaleReversal(
              db: txn,
              parentProductId: productId,
              saleBaseQty: baseQty,
            );
          }
        }

        // 4️⃣ Revert related charges, expenses & linked advance/bank entries
        final oldExpenses = await txn.query(
          'expenses',
          where: "note = ?",
          whereArgs: ['tx_charge:$transactionId'],
        );
        for (final exp in oldExpenses) {
          final expId = exp['id'];
          await DatabaseHelper.instance.deleteSync(
            'expenses',
            where: 'id = ?',
            whereArgs: [expId],
            executor: txn,
          );
          await DatabaseHelper.instance.deleteSync(
            'cash_ledger',
            where: 'source = ? AND ref_id = ?',
            whereArgs: ['EXPENSE', expId],
            executor: txn,
          );
        }

        // Delete old supplier charge adjustments from cash_ledger
        await DatabaseHelper.instance.deleteSync(
          'cash_ledger',
          where: "source = 'SUPPLIER_PAYMENT' AND ref_id = ?",
          whereArgs: [transactionId],
          executor: txn,
        );

        // Delete any linked excess advance transaction created during bill overpayment
        if (partyId != null && finalBillNo != null && finalBillNo.isNotEmpty) {
          final linkedAdv = await txn.rawQuery(
            '''
            SELECT DISTINCT t.id
            FROM transactions t
            INNER JOIN payment_details pd ON pd.transaction_id = t.id
            WHERE t.party_id = ?
              AND t.type = 'cash'
              AND t.is_deleted = 0
              AND pd.is_deleted = 0
              AND pd.note LIKE ?
            ''',
            [partyId, '%Bill #$finalBillNo%'],
          );
          for (final a in linkedAdv) {
            final aId = a['id'] as int;
            await DatabaseHelper.instance.deleteSync('cash_entries', where: 'transaction_id = ?', whereArgs: [aId], executor: txn);
            await DatabaseHelper.instance.deleteSync('payment_details', where: 'transaction_id = ?', whereArgs: [aId], executor: txn);
            await DatabaseHelper.instance.deleteSync('transactions', where: 'id = ?', whereArgs: [aId], executor: txn);
          }
        }

        // Revert bank transaction and bank balance if paid via bank
        if (finalBillNo != null && finalBillNo.isNotEmpty) {
          final bankTxs = await txn.query(
            'bank_transactions',
            where: "description LIKE ? AND is_deleted = 0",
            whereArgs: ['%#$finalBillNo%'],
          );
          for (final bTx in bankTxs) {
            final bTxId = bTx['id'] as int;
            final accId = bTx['account_id'] as int;
            final bAmount = (bTx['amount'] as num).toDouble();
            final bType = bTx['type'] as String;
            final balReversal = bType == 'DEPOSIT' ? -bAmount : bAmount;
            await txn.rawUpdate(
              'UPDATE bank_accounts SET balance = ROUND(balance + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
              [balReversal, DateTime.now().toIso8601String(), accId],
            );
            await DatabaseHelper.instance.deleteSync('bank_transactions', where: 'id = ?', whereArgs: [bTxId], executor: txn);
          }
        }

        // 5️⃣ Soft delete journal entries and lines
        final journalEntryIds = (await txn.query(
          'journal_entries',
          columns: ['id'],
          where: 'source_id = ?',
          whereArgs: [transactionId],
        )).map((e) => e['id'] as int).toList();
        if (journalEntryIds.isNotEmpty) {
          await DatabaseHelper.instance.deleteSync(
            'journal_lines',
            where: 'journal_entry_id IN (${journalEntryIds.join(',')})',
            whereArgs: [],
            executor: txn,
          );
          await DatabaseHelper.instance.deleteSync(
            'journal_entries',
            where: 'id IN (${journalEntryIds.join(',')})',
            whereArgs: [],
            executor: txn,
          );
        }

        // 6️⃣ Delete children
        await DatabaseHelper.instance.deleteSync(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'cash_entries',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'payment_details',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );
        await DatabaseHelper.instance.deleteSync(
          'transaction_charges',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );

        // 7️⃣ Delete transaction
        await DatabaseHelper.instance.deleteSync(
          'transactions',
          where: 'id = ?',
          whereArgs: [transactionId],
          executor: txn,
        );

        // 8️⃣ Reconcile party balance (Single source of truth: sales - purchases - cashIn + cashOut)
        if (partyId != null) {
          await PartyDao.reconcileBalance(partyId, db: txn);
        }
      });
    } catch (e, stack) {
      AppLogger.e('❌ deleteTransaction ERROR: $e', e, stack);
      rethrow;
    }
  }

  static Future<void> restoreTransaction(int transactionId) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        // 1️⃣ Get transaction
        final tx = await txn.query(
          'transactions',
          where: 'id = ? AND is_deleted = 1',
          whereArgs: [transactionId],
          limit: 1,
        );

        if (tx.isEmpty) throw Exception('Deleted transaction not found');

        final type = tx.first['type'] as String;
        final partyId = tx.first['party_id'] as int?;

        // 2️⃣ Get transaction items
        final items = await txn.query(
          'transaction_items',
          where: 'transaction_id = ?',
          whereArgs: [transactionId],
        );

        // 3️⃣ VALIDATE & APPLY STOCK
        for (final item in items) {
          final productId = item['product_id'] as int;
          double baseQty = (item['base_quantity'] as num?)?.toDouble() ?? 0;
          if (baseQty == 0) baseQty = (item['quantity'] as num).toDouble();

          final productQuery = await txn.query(
            'products',
            columns: ['name', 'stock'],
            where: 'id = ?',
            whereArgs: [productId],
          );
          final productName = productQuery.first['name'] as String;
          final currentStock = (productQuery.first['stock'] as num).toDouble();

          if (type == 'sale') {
            final batchId = item['batch_id'] as int?;
            if (batchId == null) {
              await txn.rawUpdate(
                'UPDATE products SET reserved_qty = ROUND(reserved_qty + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [baseQty, DateTime.now().toIso8601String(), productId],
              );
            } else {
              if (currentStock < baseQty) {
                throw Exception(
                  'Cannot restore. Insufficient stock for: $productName. Required: $baseQty, Available: $currentStock',
                );
              }

              final batchQuery = await txn.query(
                'stock_batches',
                columns: ['remaining_qty'],
                where: 'id = ?',
                whereArgs: [batchId],
              );
              if (batchQuery.isNotEmpty &&
                  (batchQuery.first['remaining_qty'] as num).toDouble() >= baseQty) {
                await txn.rawUpdate(
                  'UPDATE stock_batches SET remaining_qty = ROUND(remaining_qty - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                  [baseQty, DateTime.now().toIso8601String(), batchId],
                );
              } else {
                await TransactionDao.applySaleStock(
                  executor: txn,
                  productId: productId,
                  baseQty: baseQty,
                );
              }
              await txn.rawUpdate(
                'UPDATE products SET stock = ROUND(stock - ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
                [baseQty, DateTime.now().toIso8601String(), productId],
              );
            }
          } else {
            await txn.update(
              'stock_batches',
              {
                'is_deleted': 0,
                'is_synced': 0,
                'updated_at': DateTime.now().toIso8601String(),
              },
              where: 'source_transaction_id = ? AND product_id = ?',
              whereArgs: [transactionId, productId],
            );
            await txn.rawUpdate(
              'UPDATE products SET stock = ROUND(stock + ?, 4), is_synced = 0, updated_at = ? WHERE id = ?',
              [baseQty, DateTime.now().toIso8601String(), productId],
            );
          }
        }

        // 4️⃣ RESTORE RECORDS
        final now = DateTime.now().toIso8601String();
        final updateMap = {'is_deleted': 0, 'is_synced': 0, 'updated_at': now};

        await txn.update('transactions', updateMap, where: 'id = ?', whereArgs: [transactionId]);
        await txn.update('transaction_items', updateMap, where: 'transaction_id = ?', whereArgs: [transactionId]);
        await txn.update('cash_entries', updateMap, where: 'transaction_id = ?', whereArgs: [transactionId]);
        await txn.update('payment_details', updateMap, where: 'transaction_id = ?', whereArgs: [transactionId]);
        await txn.update('transaction_charges', updateMap, where: 'transaction_id = ?', whereArgs: [transactionId]);

        final journalEntryIds = (await txn.query(
          'journal_entries',
          columns: ['id'],
          where: 'source_id = ?',
          whereArgs: [transactionId],
        )).map((e) => e['id'] as int).toList();
        if (journalEntryIds.isNotEmpty) {
          await txn.update('journal_entries', updateMap, where: 'id IN (${journalEntryIds.join(',')})');
          await txn.update('journal_lines', updateMap, where: 'journal_entry_id IN (${journalEntryIds.join(',')})');
        }

        // 5️⃣ RECONCILE PARTY BALANCE
        if (partyId != null) {
          await PartyDao.reconcileBalance(partyId, db: txn);
        }
      });
    } catch (e, stack) {
      AppLogger.e('❌ restoreTransaction ERROR: $e', e, stack);
      rethrow;
    }
  }

  static Future<void> restoreCashEntry(int cashEntryId) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.transaction((txn) async {
        final cashEntry = await txn.query(
          'cash_entries',
          where: 'id = ?',
          whereArgs: [cashEntryId],
          limit: 1,
        );
        if (cashEntry.isEmpty) throw Exception('Cash entry not found');

        final transactionId = cashEntry.first['transaction_id'] as int?;
        final paymentDetailId = cashEntry.first['payment_detail_id'] as int?;

        if (transactionId != null) {
          final tx = await txn.query(
            'transactions',
            where: 'id = ?',
            whereArgs: [transactionId],
            limit: 1,
          );
          if (tx.isNotEmpty) {
            final isTxDeleted = (tx.first['is_deleted'] as int) == 1;
            final isSettlement = (tx.first['total'] as num).toDouble() == 0;

            if (isTxDeleted && isSettlement) {
              await txn.update(
                'transactions',
                {
                  'is_deleted': 0,
                  'is_synced': 0,
                  'updated_at': DateTime.now().toIso8601String(),
                },
                where: 'id = ?',
                whereArgs: [transactionId],
              );
            } else if (isTxDeleted && !isSettlement) {
              throw Exception(
                'Cannot restore payment because the associated Bill is deleted. Restore the Bill first.',
              );
            }
          }
        }

        final now = DateTime.now().toIso8601String();
        final updateMap = {'is_deleted': 0, 'is_synced': 0, 'updated_at': now};

        await txn.update('cash_entries', updateMap, where: 'id = ?', whereArgs: [cashEntryId]);
        if (paymentDetailId != null) {
          await txn.update('payment_details', updateMap, where: 'id = ?', whereArgs: [paymentDetailId]);
        }

        if (transactionId != null) {
          final tx = await txn.query(
            'transactions',
            columns: ['party_id'],
            where: 'id = ?',
            whereArgs: [transactionId],
          );
          if (tx.isNotEmpty && tx.first['party_id'] != null) {
            await PartyDao.reconcileBalance(tx.first['party_id'] as int, db: txn);
          }
        }
      });
    } catch (e, stack) {
      AppLogger.e('❌ restoreCashEntry ERROR: $e', e, stack);
      rethrow;
    }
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
  final double? customCostRate;
  final double unitLength;
  final double weightPerUnit;
  final int? investorId;
  final String? serialNo;
  final String? customAttributes;

  TransactionItemInput({
    required this.productId,
    required this.saleQty,
    required this.baseQty,
    required this.saleUnit,
    required this.baseUnit,
    required this.price,
    this.customCostRate,
    this.unitLength = 1.0,
    this.weightPerUnit = 1.0,
    this.supplierId,
    this.batchId,
    this.investorId,
    this.serialNo,
    this.customAttributes,
  });

  double get total => saleQty * price;
}
