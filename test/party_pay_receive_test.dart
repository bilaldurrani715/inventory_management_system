import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (MethodCall methodCall) async => '.');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      anonKey: 'dummy-anon-key-placeholder-for-test-12345',
    );
  });

  test('Customer & Supplier Pay and Receive adjust khata properly', () async {
    final businessId = await DatabaseHelper.instance.insertSync('businesses', {
      'name': 'Test Business',
      'created_at': DateTime.now().toIso8601String(),
    });

    // 1. Customer starts with Rs 2,000 opening receivable
    final customerId = await PartyDao.insertParty(
      businessId: businessId,
      name: 'Sher Customer',
      type: 'customer',
      previousBalance: 2000.0,
    );

    // Customer gives Rs 5,000 -> balance becomes -3,000 (Rs 3,000 advance credit)
    await PartyDao.settleAmount(
      partyId: customerId,
      amount: 5000.0,
      isCustomer: true,
      paymentType: 'cash',
      isCashIn: true,
    );
    expect(await PartyDao.reconcileBalance(customerId), closeTo(-3000.0, 0.01));

    // We PAY Rs 3,000 back to customer -> balance becomes 0 (Settled)
    await PartyDao.settleAmount(
      partyId: customerId,
      amount: 3000.0,
      isCustomer: true,
      paymentType: 'cash',
      isCashIn: false,
    );
    expect(await PartyDao.reconcileBalance(customerId), closeTo(0.0, 0.01));

    // We PAY Rs 1,000 more to customer -> balance becomes +1,000 (Customer owes us Rs 1,000)
    await PartyDao.settleAmount(
      partyId: customerId,
      amount: 1000.0,
      isCustomer: true,
      paymentType: 'cash',
      isCashIn: false,
    );
    expect(await PartyDao.reconcileBalance(customerId), closeTo(1000.0, 0.01));

    // 2. Supplier starts with Rs 2,000 opening payable
    final supplierId = await PartyDao.insertParty(
      businessId: businessId,
      name: 'Ali Supplier',
      type: 'supplier',
      previousBalance: 2000.0,
    );

    // We PAY Rs 5,000 to supplier -> supplier summary pending becomes -3,000 (Rs 3,000 advance)
    await PartyDao.settleAmount(
      partyId: supplierId,
      amount: 5000.0,
      isCustomer: false,
      paymentType: 'cash',
      isCashIn: false,
    );
    expect(await PartyDao.reconcileBalance(supplierId), closeTo(3000.0, 0.01));

    // Supplier gives Rs 3,000 back to us (Receive) -> supplier balance becomes 0 (Settled)
    await PartyDao.settleAmount(
      partyId: supplierId,
      amount: 3000.0,
      isCustomer: false,
      paymentType: 'cash',
      isCashIn: true,
    );
    expect(await PartyDao.reconcileBalance(supplierId), closeTo(0.0, 0.01));
  });
}
