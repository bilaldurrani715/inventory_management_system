import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/dashboard_dao.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/services/transaction_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (MethodCall methodCall) async {
      return '.';
    });
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      anonKey: 'dummy-anon-key-placeholder-for-test-12345',
    );
  });

  test('Cost Override, Product Edit, and Profit Audit 4-Step Verification', () async {
    final db = await DatabaseHelper.instance.database;

    // 0. Setup test business and customer
    final businessId = await DatabaseHelper.instance.insertSync('businesses', {
      'name': 'Test Profit Audit Business',
      'created_at': DateTime.now().toIso8601String(),
    });

    final partyId = await DatabaseHelper.instance.insertSync('parties', {
      'business_id': businessId,
      'name': 'Test Customer',
      'type': 'customer',
      'created_at': DateTime.now().toIso8601String(),
    });

    // 1. Create a product with default cost = 10,000, sale = 15,000
    final productId = await ProductDao.insertProduct(
      businessId: businessId,
      name: 'Test Sofa Unit',
      saleUnit: 'PCS',
      salePrice: 15000.0,
      costPrice: 10000.0,
      openingStock: 0.0,
    );

    // 2. Add a purchase transaction and batch: 10 pcs at 10,000 each
    final purchaseTxId = await TransactionService.createTransaction(
      businessId: businessId,
      partyId: partyId,
      flow: CashFlow.cashOut,
      paymentType: PaymentType.cash,
      paidAmount: 100000.0,
      paymentDate: DateTime.now(),
      isReservedSale: false,
      billNo: 'PURCHASE-001',
      charges: [],
      items: [
        TransactionItemInput(
          productId: productId,
          saleQty: 10,
          baseQty: 10,
          saleUnit: 'PCS',
          baseUnit: 'PCS',
          price: 10000.0,
        ),
      ],
    );
    expect(purchaseTxId, isPositive);

    // Verify batch was created with purchase_rate = 10,000, remaining_qty = 10
    final batchesBefore = await db.query(
      'stock_batches',
      where: 'product_id = ? AND is_deleted = 0',
      whereArgs: [productId],
    );
    expect(batchesBefore.length, 1);
    final batchId = batchesBefore.first['id'] as int;
    expect(batchesBefore.first['purchase_rate'], 10000.0);
    expect(batchesBefore.first['remaining_qty'], 10.0);

    // =========================================================================
    // SCENARIO 1 & 3A: Sale without override (Checkbox Unchecked)
    // Sale price = 15,000. Buy price auto-picked from batch = 10,000.
    // Expected Profit = 15,000 - 10,000 = 5,000.
    // =========================================================================
    final sale1TxId = await TransactionService.createTransaction(
      businessId: businessId,
      partyId: partyId,
      flow: CashFlow.cashIn,
      paymentType: PaymentType.cash,
      paidAmount: 15000.0,
      paymentDate: DateTime.now(),
      isReservedSale: false,
      billNo: 'SALE-001',
      charges: [],
      items: [
        TransactionItemInput(
          productId: productId,
          saleQty: 1,
          baseQty: 1,
          saleUnit: 'PCS',
          baseUnit: 'PCS',
          price: 15000.0,
          batchId: batchId,
          customCostRate: null, // Checkbox Unchecked!
        ),
      ],
    );
    expect(sale1TxId, isPositive);

    final sale1Items = await db.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [sale1TxId],
    );
    expect(sale1Items.first['cost_rate'], 10000.0);

    // Verify Dashboard COGS and Profit after Sale 1
    final statsAfterSale1 = await DashboardDao.getBusinessStats(businessId);
    final sales1 = (statsAfterSale1['sales'] as num).toDouble();
    final cogs1 = (statsAfterSale1['cogs'] as num).toDouble();
    final profit1 = sales1 - cogs1;
    expect(sales1, 15000.0);
    expect(cogs1, 10000.0);
    expect(profit1, 5000.0);

    // =========================================================================
    // SCENARIO 1 & 3B: Sale with override (Checkbox Checked)
    // Sale price = 15,000. Custom Buy price = 12,000.
    // Expected Profit = 15,000 - 12,000 = 3,000.
    // =========================================================================
    final sale2TxId = await TransactionService.createTransaction(
      businessId: businessId,
      partyId: partyId,
      flow: CashFlow.cashIn,
      paymentType: PaymentType.cash,
      paidAmount: 15000.0,
      paymentDate: DateTime.now(),
      isReservedSale: false,
      billNo: 'SALE-002',
      charges: [],
      items: [
        TransactionItemInput(
          productId: productId,
          saleQty: 1,
          baseQty: 1,
          saleUnit: 'PCS',
          baseUnit: 'PCS',
          price: 15000.0,
          batchId: batchId,
          customCostRate: 12000.0, // Checkbox Checked with custom cost!
        ),
      ],
    );
    expect(sale2TxId, isPositive);

    final sale2Items = await db.query(
      'transaction_items',
      where: 'transaction_id = ?',
      whereArgs: [sale2TxId],
    );
    expect(sale2Items.first['cost_rate'], 12000.0);

    // Verify Cumulative Dashboard Stats after Sale 2:
    // Total Sales = 15,000 + 15,000 = 30,000
    // Total COGS = 10,000 + 12,000 = 22,000
    // Gross Profit = 30,000 - 22,000 = 8,000
    final statsAfterSale2 = await DashboardDao.getBusinessStats(businessId);
    final sales2 = (statsAfterSale2['sales'] as num).toDouble();
    final cogs2 = (statsAfterSale2['cogs'] as num).toDouble();
    final profit2 = sales2 - cogs2;
    expect(sales2, 30000.0);
    expect(cogs2, 22000.0);
    expect(profit2, 8000.0);

    // =========================================================================
    // SCENARIO 2: Product Edit Screen Checkbox Test & Past Sales Immutability
    // =========================================================================
    // Case A: Edit product with updateBatchRates = false (Unchecked)
    await ProductDao.updateProduct(
      productId: productId,
      name: 'Test Sofa Unit',
      saleUnit: 'PCS',
      salePrice: 15000.0,
      costPrice: 11000.0,
      updateBatchRates: false,
    );

    // Batch should STILL have 10,000 (not modified)
    final batchUnchecked = await db.query('stock_batches', where: 'id = ?', whereArgs: [batchId]);
    expect(batchUnchecked.first['purchase_rate'], 10000.0);

    // Case B: Edit product with updateBatchRates = true (Checked) to buy price 8,000
    await ProductDao.updateProduct(
      productId: productId,
      name: 'Test Sofa Unit',
      saleUnit: 'PCS',
      salePrice: 15000.0,
      costPrice: 8000.0,
      updateBatchRates: true,
    );

    // Active batch with remaining stock SHOULD now have 8,000
    final batchChecked = await db.query('stock_batches', where: 'id = ?', whereArgs: [batchId]);
    expect(batchChecked.first['purchase_rate'], 8000.0);

    // CRITICAL RULE CHECK: Already created sales (Sale 1 & Sale 2) MUST NOT be modified!
    final checkSale1 = await db.query('transaction_items', where: 'transaction_id = ?', whereArgs: [sale1TxId]);
    final checkSale2 = await db.query('transaction_items', where: 'transaction_id = ?', whereArgs: [sale2TxId]);
    expect(checkSale1.first['cost_rate'], 10000.0); // Completely unchanged!
    expect(checkSale2.first['cost_rate'], 12000.0); // Completely unchanged!

    // Dashboard profit for past sales remains exactly 8,000
    final statsPastCheck = await DashboardDao.getBusinessStats(businessId);
    final pastProfit = (statsPastCheck['sales'] as num).toDouble() - (statsPastCheck['cogs'] as num).toDouble();
    expect(pastProfit, 8000.0);

    // Future Sale 3 without override will now pick up the new 8,000 rate:
    // Profit for Sale 3 = 15,000 - 8,000 = 7,000
    final sale3TxId = await TransactionService.createTransaction(
      businessId: businessId,
      partyId: partyId,
      flow: CashFlow.cashIn,
      paymentType: PaymentType.cash,
      paidAmount: 15000.0,
      paymentDate: DateTime.now(),
      isReservedSale: false,
      billNo: 'SALE-003',
      charges: [],
      items: [
        TransactionItemInput(
          productId: productId,
          saleQty: 1,
          baseQty: 1,
          saleUnit: 'PCS',
          baseUnit: 'PCS',
          price: 15000.0,
          batchId: batchId,
          customCostRate: null,
        ),
      ],
    );
    final sale3Items = await db.query('transaction_items', where: 'transaction_id = ?', whereArgs: [sale3TxId]);
    expect(sale3Items.first['cost_rate'], 8000.0);

    // Total Profit = 8,000 + 7,000 = 15,000
    final statsAfterSale3 = await DashboardDao.getBusinessStats(businessId);
    final profit3 = (statsAfterSale3['sales'] as num).toDouble() - (statsAfterSale3['cogs'] as num).toDouble();
    expect(profit3, 15000.0);

    // =========================================================================
    // SCENARIO 4: Edit Transaction Screen - Changing buy price on existing sale
    // =========================================================================
    // User opens Sale 1 (cost was 10,000, profit was 5,000).
    // User checks custom buy price and changes cost rate to 13,000.
    final updatedNewItems = [
      {
        'product_id': productId,
        'batch_id': batchId,
        'quantity': 1.0,
        'base_quantity': 1.0,
        'price': 15000.0,
        'cost_rate': 13000.0, // Updated buy price in edit screen!
        'sale_unit': 'PCS',
        'base_unit': 'PCS',
      }
    ];

    await TransactionService.updateTransaction(
      transactionId: sale1TxId,
      newItems: updatedNewItems,
      newTotal: 15000.0,
      discount: 0.0,
      discountPercent: 0.0,
      newBillNo: 'SALE-001',
      newPartyId: partyId,
      charges: [],
      paidAmount: 15000.0,
      paymentDate: DateTime.now(),
      paymentTypeStr: 'cash',
      businessId: businessId,
    );

    // Verify Sale 1 item cost_rate is now 13,000
    final checkUpdatedSale1 = await db.query(
      'transaction_items',
      where: 'transaction_id = ? AND is_deleted = 0',
      whereArgs: [sale1TxId],
    );
    expect(checkUpdatedSale1.first['cost_rate'], 13000.0);

    // Verify Dashboard profit recalculates immediately:
    // Sale 1: 15,000 - 13,000 = 2,000 (was 5,000)
    // Sale 2: 15,000 - 12,000 = 3,000
    // Sale 3: 15,000 - 8,000 = 7,000
    // Total Sales = 45,000
    // Total COGS = 13,000 + 12,000 + 8,000 = 33,000
    // Total Gross Profit = 45,000 - 33,000 = 12,000 (was 15,000)
    final statsAfterEdit = await DashboardDao.getBusinessStats(businessId);
    final finalSales = (statsAfterEdit['sales'] as num).toDouble();
    final finalCogs = (statsAfterEdit['cogs'] as num).toDouble();
    final finalProfit = finalSales - finalCogs;
    expect(finalSales, 45000.0);
    expect(finalCogs, 33000.0);
    expect(finalProfit, 12000.0);
  });
}
