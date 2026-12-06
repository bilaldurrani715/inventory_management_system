import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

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

  test('Generate Raza and Ahmad invoice PDF test', () async {
    final businessId = await DatabaseHelper.instance.insertSync('businesses', {
      'name': 'رضا اینڈ احمد ٹریڈرز',
      'created_at': DateTime.now().toIso8601String(),
    });

    final party = {
      'name': 'Haji Muhammad Khan',
      'phone': '0333-1234567',
      'address': 'Main Bazar Bannu City',
      'balance': 15000.0,
    };

    final invoice = {
      'bill_no': '011068',
      'created_at': DateTime.now().toIso8601String(),
      'total': 48500.0,
      'paid_amount': 40000.0,
      'received': 40000.0,
      'salesman': 'Ali Khan',
    };

    final items = [
      {
        'product_name': 'چائے سپریم (Supreme Tea 1kg)',
        'quantity': 5,
        'price': 1450.0,
        'base_unit': 'Pcs',
      },
      {
        'product_name': 'حبیب کوکنگ آئل (Habib Oil 5L)',
        'quantity': 2,
        'price': 2850.0,
        'base_unit': 'Tin',
      },
      {
        'product_name': 'چینی (Sugar 50kg Bag)',
        'quantity': 10,
        'price': 3550.0,
        'base_unit': 'Bag',
      },
    ];

    // Verify calling generateInvoicePdf with template = 'Raza and Ahmad'
    // Since printing / sharing plugins use platform channels, mock printing channel:
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('net.nfet.printing'),
            (MethodCall methodCall) async {
      return 1;
    });

    expect(
      () async => await PdfService.generateRazaInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        businessId: businessId,
        settings: {
          'invoice_prefix': 'INV-',
          'invoice_footer': 'Malik Market Bannu',
        },
      ),
      returnsNormally,
    );

    // Save actual PDF document to user Downloads and artifacts
    final doc = await PdfService.buildRazaInvoiceDocument(
      party: party,
      invoice: invoice,
      items: items,
      businessId: businessId,
      settings: {
        'invoice_prefix': 'INV-',
        'invoice_footer': 'Malik Market Bannu',
      },
    );
    final bytes = await doc.save();

    final artifactPdf = File('C:/Users/durrani/.gemini/antigravity/brain/999f72d1-b4a4-432d-b87b-95c537adf780/Raza_Ahmad_Invoice_011068.pdf');
    await artifactPdf.writeAsBytes(bytes);
    print('Saved to artifact path: ${artifactPdf.path}');

    try {
      final userPdfDouble = File(r'C:\Users\durrani\Downloads\Raza_Ahmad_Invoice_011068.pdf.pdf');
      await userPdfDouble.writeAsBytes(bytes);
      print('Saved to user download double: ${userPdfDouble.path}');
    } catch (e) {
      print('Could not save to user download double: $e');
    }

    try {
      final userPdf = File(r'C:\Users\durrani\Downloads\Raza_Ahmad_Invoice_011068.pdf');
      await userPdf.writeAsBytes(bytes);
      print('Saved to user download single: ${userPdf.path}');
    } catch (e) {
      print('Could not save to user download single: $e');
    }
  });
}
