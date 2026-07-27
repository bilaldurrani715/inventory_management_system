import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

// NOTE: To show or hide custom templates ('Najid Fancy Showroom' and 'Khanbaz Traders'),
// edit lib/core/config/invoice_template_config.dart

class PdfService {
  PdfService._();

  static const _whatsappSvg =
      '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="black"><path d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51h-.57c-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z"/></svg>''';
  static const _locationSvg =
      '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="black"><path d="M12 2C8.13 2 5 5.13 5 9c0 5.25 7 13 7 13s7-7.75 7-13c0-3.87-3.13-7-7-7zm0 9.5c-1.38 0-2.5-1.12-2.5-2.5s1.12-2.5 2.5-2.5 2.5 1.12 2.5 2.5-1.12 2.5-2.5 2.5z"/></svg>''';

  /// Helper to choose between Direct Print (Desktop) and Share (Mobile)
  static Future<void> _handleOutput(
    pw.Document pdf,
    bool share,
    String fileName, {
    BuildContext? context,
  }) async {
    if (context != null && !share) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text('PDF Preview')),
            body: PdfPreview(
              build: (format) async => pdf.save(),
              pdfFileName: fileName,
            ),
          ),
        ),
      );
      return;
    }
    if (share || Platform.isAndroid || Platform.isIOS) {
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: '$fileName.pdf',
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (format) async => pdf.save(),
        name: fileName,
      );
    }
  }

  static Future<void> generateInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    BuildContext? context,
  }) async {
    final businessId = invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final template = settings?['invoice_template'] ?? 'Default';

    if (template == 'Khanbaz' && InvoiceTemplateConfig.showKhanbazTemplate) {
      return generateKhanbazInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if ((template == 'Najid Fancy Showroom' || template == 'Najid Urdu') &&
        InvoiceTemplateConfig.showNajidTemplate) {
      return generateNajidInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        context: context,
      );
    } else if (template == 'Thermal 80mm') {
      return generateThermalInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        context: context,
      );
    } else if (template == 'Modern') {
      return generateModernInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Minimal') {
      return generateMinimalInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else {
      return generateStandardInvoicePdf(
        party: party,
        invoice: invoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    }
  }

  static Future<void> generateStandardInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    required dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );

    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final prefix = settings?['invoice_prefix'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    businessName,
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (phone.isNotEmpty) pw.Text("Phone: $phone"),
                  if (address.isNotEmpty) pw.Text(address),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    "INVOICE",
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text("Invoice #: $invoiceNumber"),
                  pw.Text("Date: $date"),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 32),

          pw.Text(
            "Bill To:",
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(party['name'] ?? ''),
          if (party['phone'] != null && party['phone'].toString().isNotEmpty)
            pw.Text('Phone: ${party['phone']}'),
          if (party['address'] != null && party['address'].toString().isNotEmpty)
            pw.Text('Address: ${party['address']}'),

          pw.SizedBox(height: 20),

          pw.TableHelper.fromTextArray(
            headers: ["Product", "Qty", "Unit Price", "Total"],
            data: items.map((item) {
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;

              final qtyStr =
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

              return [
                item['product_name'],
                qtyStr,
                price.toStringAsFixed(2),
                (qty * price).toStringAsFixed(2),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 20),

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              "Total: ${invoice['total']}",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 32),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    await _handleOutput(pdf, share, "Invoice_$invoiceNumber", context: context);
  }

  static Future<void> generateModernInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    required dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );

    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final prefix = settings?['invoice_prefix'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header Banner
          pw.Container(
            decoration: const pw.BoxDecoration(
              color: PdfColors.blue800,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessName,
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    if (phone.isNotEmpty) pw.Text("Phone: $phone", style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                    if (address.isNotEmpty) pw.Text(address, style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      "INVOICE",
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                    pw.Text("Invoice #: $invoiceNumber", style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                    pw.Text("Date: $date", style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 32),

          // Bill To Section
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: const pw.BoxDecoration(
              color: PdfColors.blue50,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            width: double.infinity,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "BILL TO:",
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 10,
                    color: PdfColors.blue800,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  party['name'] ?? '',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                ),
                if (party['phone'] != null && party['phone'].toString().isNotEmpty)
                  pw.Text(
                    "Phone: ${party['phone']}",
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                  ),
                if (party['address'] != null && party['address'].toString().isNotEmpty)
                  pw.Text(
                    "Address: ${party['address']}",
                    style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                  ),
              ],
            ),
          ),

          pw.SizedBox(height: 24),

          // Stripey Table
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blue800,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellAlignment: pw.Alignment.center,
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellDecoration: (rowIndex, cellValue, colIndex) {
              if (rowIndex != 0 && rowIndex % 2 != 0) {
                return const pw.BoxDecoration(color: PdfColors.blue50);
              }
              return const pw.BoxDecoration();
            },
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
            ),
            headers: ["Product", "Qty", "Unit Price", "Total"],
            data: items.map((item) {
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;

              final qtyStr =
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

              return [
                item['product_name'],
                qtyStr,
                price.toStringAsFixed(2),
                (qty * price).toStringAsFixed(2),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 20),

          // Total Highlight
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const pw.BoxDecoration(
                color: PdfColors.blue800,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Text(
                "Total Amount: ${invoice['total']}",
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 14,
                  color: PdfColors.white,
                ),
              ),
            ),
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 40),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.blue800,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    await _handleOutput(pdf, share, "Invoice_$invoiceNumber", context: context);
  }

  static Future<void> generateMinimalInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    required dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );

    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final prefix = settings?['invoice_prefix'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        margin: const pw.EdgeInsets.all(40),
        build: (context) => [
          // Minimal Header
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    businessName.toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.black,
                    ),
                  ),
                  if (phone.isNotEmpty || address.isNotEmpty) pw.SizedBox(height: 4),
                  if (phone.isNotEmpty) pw.Text("T: $phone", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  if (address.isNotEmpty) pw.Text(address, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    "INVOICE",
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.normal,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text("No: $invoiceNumber", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                  pw.Text("Date: $date", style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 20),
          pw.Divider(thickness: 0.5, color: PdfColors.grey400),
          pw.SizedBox(height: 20),

          // Bill To
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    "BILL TO",
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    party['name'] ?? '',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11),
                  ),
                  if (party['phone'] != null && party['phone'].toString().isNotEmpty)
                    pw.Text(
                      "Phone: ${party['phone']}",
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                  if (party['address'] != null && party['address'].toString().isNotEmpty)
                    pw.Text(
                      "Address: ${party['address']}",
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 30),

          // Borderless Clean Table
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.black, width: 1),
              ),
            ),
            headerStyle: pw.TextStyle(
              color: PdfColors.black,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellAlignment: pw.Alignment.center,
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: const pw.TableBorder(
              bottom: pw.BorderSide(color: PdfColors.grey200, width: 0.5),
            ),
            headers: ["PRODUCT", "QTY", "RATE", "AMOUNT"],
            data: items.map((item) {
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;

              final qtyStr =
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

              return [
                item['product_name'],
                qtyStr,
                price.toStringAsFixed(2),
                (qty * price).toStringAsFixed(2),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 20),

          // Minimal Total
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Text(
                  "TOTAL:  ",
                  style: pw.TextStyle(fontWeight: pw.FontWeight.normal, fontSize: 10, color: PdfColors.grey700),
                ),
                pw.Text(
                  "${invoice['total']}",
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 50),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey600,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    await _handleOutput(pdf, share, "Invoice_$invoiceNumber", context: context);
  }

  static Future<void> generatePaymentPdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> payment,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat(
      'dd MMM yyyy hh:mm a',
    ).format(DateTime.parse(payment['payment_date'] ?? payment['created_at']));

    final businessId =
        payment['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    businessName,
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (phone.isNotEmpty) pw.Text("Phone: $phone"),
                  if (address.isNotEmpty) pw.Text(address),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    "RECEIPT",
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text("Date: $date"),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 32),

          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all()),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text("Party: ${party['name']}"),
                pw.Text("Bill #: ${payment['bill_no'] ?? '-'}"),
                pw.Text("Date: $date"),
                pw.Text("Payment Type: ${payment['payment_type']}"),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          pw.TableHelper.fromTextArray(
            headers: ["Description", "Amount"],
            data: [
              ["Payment Amount", payment['total'].toString()],
            ],
          ),

          pw.SizedBox(height: 20),

          if (payment['payment_type'] == 'bank') ...[
            pw.Text(
              "Bank Details",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Text("Bank: ${payment['bank_name'] ?? '-'}"),
            pw.Text("Account: ${payment['account'] ?? '-'}"),
            pw.Text("Reference: ${payment['transaction_ref'] ?? '-'}"),
            pw.SizedBox(height: 20),
          ],

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              "Received Amount: ${payment['total']}",
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16),
            ),
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 32),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    await _handleOutput(pdf, share, "Receipt_${payment['id']}", context: context);
  }

  static Future<void> generateFullStatementPdf({
    required Map<String, dynamic> party,
    required List<Map<String, dynamic>> invoices,
    required List<Map<String, dynamic>> payments,
    required double totalDebit,
    required double totalCredit,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final List<List<String>> rows = [];

    for (final inv in invoices) {
      rows.add([
        inv['created_at'].toString().split("T").first,
        "Invoice #${inv['bill_no']}",
        inv['total'].toString(),
        "",
      ]);
    }

    for (final pay in payments) {
      rows.add([
        (pay['payment_date'] ?? pay['created_at']).toString().split("T").first,
        "Payment",
        "",
        pay['total'].toString(),
      ]);
    }

    final businessId =
        party['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    businessName,
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (phone.isNotEmpty) pw.Text("Phone: $phone"),
                  if (address.isNotEmpty) pw.Text(address),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    "STATEMENT",
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),

          pw.SizedBox(height: 32),

          pw.Text("Party: ${party['name']}"),

          pw.SizedBox(height: 20),

          pw.TableHelper.fromTextArray(
            headers: ["Date", "Description", "Debit", "Credit"],
            data: rows,
          ),

          pw.SizedBox(height: 20),

          pw.Divider(),

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text("Total Debit: $totalDebit"),
                pw.Text("Total Credit: $totalCredit"),
                pw.Text(
                  "Remaining Balance: ${totalDebit - totalCredit}",
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 32),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey700,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );

    await _handleOutput(
      pdf,
      share,
      "Statement_${party['name'].toString().replaceAll(' ', '_')}",
      context: context,
    );
  }

  static Future<void> generateNajidInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final englishFontData = await rootBundle.load(
      "assets/fonts/Roboto-Regular.ttf",
    );
    final englishTtf = pw.Font.ttf(englishFontData);

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ?? invoice['display_date'] ?? invoice['created_at'] ?? DateTime.now().toIso8601String(),
      ),
    );

    final businessId = invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final business = await BusinessDao.getById(businessId);
    final businessName = 'Najid Fancy Showroom ';
    // business?['name'] ??
        pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: englishTtf,
          bold: englishTtf,
          italic: englishTtf,
          boldItalic: englishTtf,
        ),
        footer: (context) {
          return pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.SizedBox(height: 32),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        "Address shop 1: Regal cinema chok Bannu city",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Row(
                        children: [
                          pw.Text(
                            "Proprietor:  Zuhaib zaman: 0332-2424471",
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                          pw.SizedBox(width: 4),
                          pw.SvgImage(svg: _whatsappSvg, height: 10, width: 10),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Bahmal mama: 0332-9605147",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Shop No 2. Nezam bazar nazd New CNG Pump Buzakhel",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        "Farahzad:  0332-9784843",
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.Row(
                    children: [
                      pw.Text(
                        "Sig:",
                        textDirection: pw.TextDirection.ltr,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Container(
                        width: 150,
                        height: 1,
                        color: PdfColors.black,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
        build: (context) {
          return [
              // Header
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: PdfColors
                      .lightGreen100, // Light green to mimic the gradient
                  border: pw.Border.all(color: PdfColors.black, width: 2),
                ),
                child: pw.Column(
                  children: [
                    pw.Text(
                      businessName,
                      style: pw.TextStyle(
                        fontSize: 28,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    // Subtitle centered below
                    pw.Text(
                      "Office chairs, Office table, parlor chairs , wheelchairs, baby walker, Electric cars and All kind of plastic varieties available",
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 16),

              // Customer Info
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Row(
                      children: [
                        pw.Text(
                          "Customer Name: ",
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Container(
                                padding: const pw.EdgeInsets.only(bottom: 2),
                                decoration: const pw.BoxDecoration(
                                  border: pw.Border(bottom: pw.BorderSide(width: 1)),
                                ),
                                child: pw.Text(
                                  "${party['name'] ?? ''}",
                                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                                ),
                              ),
                              if (party['phone'] != null && party['phone'].toString().isNotEmpty)
                                pw.Padding(
                                  padding: const pw.EdgeInsets.only(top: 4),
                                  child: pw.Text(
                                    "Phone: ${party['phone']}",
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                                  ),
                                ),
                              if (party['address'] != null && party['address'].toString().isNotEmpty)
                                pw.Padding(
                                  padding: const pw.EdgeInsets.only(top: 4),
                                  child: pw.Text(
                                    "Address: ${party['address']}",
                                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 24),
                  pw.Container(
                    width: 150,
                    child: pw.Row(
                      children: [
                        pw.Text(
                          "Date: ",
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                        pw.Expanded(
                          child: pw.Container(
                            padding: const pw.EdgeInsets.only(bottom: 2),
                            decoration: const pw.BoxDecoration(
                              border: pw.Border(bottom: pw.BorderSide(width: 1)),
                            ),
                            child: pw.Text(
                              "$date",
                              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 16),

              // Table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.black, width: 2),
                columnWidths: {
                  0: const pw.FlexColumnWidth(1), // تعداد
                  1: const pw.FlexColumnWidth(4), // تفصیل
                  2: const pw.FlexColumnWidth(2), // نرخ
                  3: const pw.FlexColumnWidth(2), // ٹوٹل
                },
                children: [
                  // Table Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey600,
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          "Qty",
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          "Description",
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          "Rate",
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(
                          "Total",
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Empty Rows
                  for (var item in items)
                    pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            item['quantity'].toString(),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            item['product_name'].toString(),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            item['price'].toString(),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            ((item['quantity'] as num) * (item['price'] as num)).toStringAsFixed(2),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  for (var i = 0; i < (12 - items.length).clamp(0, 12); i++)
                    pw.TableRow(
                      children: [
                        pw.Container(height: 25),
                        pw.Container(height: 25),
                        pw.Container(height: 25),
                        pw.Container(height: 25),
                      ],
                    ),
                  // Total Section
                  if (invoice.containsKey('previous_balance'))
                    pw.TableRow(
                      children: [
                        pw.Container(),
                        pw.Container(),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text("Previous Balance:", textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        ),
                        pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          child: pw.Text("${invoice['previous_balance']}", textAlign: pw.TextAlign.center),
                        ),
                      ],
                    ),
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(invoice.containsKey('previous_balance') ? "Current Bill:" : "Total:", textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text("${invoice['total']}", textAlign: pw.TextAlign.center),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text("Received:", textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text("${invoice['received'] ?? invoice['total']}", textAlign: pw.TextAlign.center),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text(invoice.containsKey('current_balance') ? "Total Balance:" : "Balance:", textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.all(8),
                        child: pw.Text("${invoice['current_balance'] ?? invoice['balance'] ?? '0.00'}", textAlign: pw.TextAlign.center),
                      ),
                    ],
                  ),
                ],
              ),
          ];
        },
      ),
    );

    await _handleOutput(pdf, share, "Najid_Fancy_Invoice", context: context);
  }

  static Future<void> generateThermalInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final englishFontData = await rootBundle.load(
      "assets/fonts/Roboto-Regular.ttf",
    );
    final englishTtf = pw.Font.ttf(englishFontData);

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ?? invoice['display_date'] ?? invoice['created_at'] ?? DateTime.now().toIso8601String(),
      ),
    );

    final businessId = invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Business Name';
    final prefix = settings?['invoice_prefix'] ?? '';
    final footer = settings?['invoice_footer'] ?? '';
    final phone = settings?['phone'] ?? '';
    final address = settings?['address'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80.copyWith(
          marginTop: 10,
          marginBottom: 10,
          marginLeft: 10,
          marginRight: 10,
        ),
        theme: pw.ThemeData.withFont(
          base: englishTtf,
          bold: englishTtf,
          italic: englishTtf,
          boldItalic: englishTtf,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Center(
                child: pw.Text(
                  businessName,
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              if (phone.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.Text(
                    "Phone: $phone",
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
              if (address.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Center(
                  child: pw.Text(
                    address,
                    style: const pw.TextStyle(fontSize: 8),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
              ],
              pw.SizedBox(height: 8),
              
              // Divider
              pw.Container(height: 0.5, color: PdfColors.grey500),
              pw.SizedBox(height: 8),

              // Invoice Metadata
              pw.Text("Invoice #: $invoiceNumber", style: const pw.TextStyle(fontSize: 8)),
              pw.Text("Date: $date", style: const pw.TextStyle(fontSize: 8)),
              pw.Text("Customer: ${party['name'] ?? ''}", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
              if (party['phone'] != null && party['phone'].toString().isNotEmpty)
                pw.Text("Phone: ${party['phone']}", style: const pw.TextStyle(fontSize: 8)),
              if (party['address'] != null && party['address'].toString().isNotEmpty)
                pw.Text("Address: ${party['address']}", style: const pw.TextStyle(fontSize: 8)),
              pw.SizedBox(height: 8),

              // Divider
              pw.Container(height: 0.5, color: PdfColors.grey500),
              pw.SizedBox(height: 8),

              // Items Table
              pw.Table(
                columnWidths: {
                  0: const pw.FlexColumnWidth(4), // Item
                  1: const pw.FlexColumnWidth(1.2), // Qty
                  2: const pw.FlexColumnWidth(1.8), // Rate
                  3: const pw.FlexColumnWidth(2), // Total
                },
                children: [
                  // Table Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(width: 0.5, color: PdfColors.black)),
                    ),
                    children: [
                      pw.Text("Item", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                      pw.Text("Qty", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center),
                      pw.Text("Rate", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
                      pw.Text("Total", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right),
                    ],
                  ),
                  pw.TableRow(children: [pw.SizedBox(height: 4), pw.SizedBox(), pw.SizedBox(), pw.SizedBox()]),
                  // Table Rows
                  for (var item in items) ...[
                    pw.TableRow(
                      children: [
                        pw.Text(item['product_name'].toString(), style: const pw.TextStyle(fontSize: 8)),
                        pw.Text(item['quantity'].toString(), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
                        pw.Text((item['price'] as num).toStringAsFixed(2), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                        pw.Text(((item['quantity'] as num) * (item['price'] as num)).toStringAsFixed(2), style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.right),
                      ],
                    ),
                    pw.TableRow(children: [pw.SizedBox(height: 2), pw.SizedBox(), pw.SizedBox(), pw.SizedBox()]),
                  ],
                ],
              ),
              
              // Divider
              pw.Container(height: 0.5, color: PdfColors.grey500),
              pw.SizedBox(height: 8),

              // Totals
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Total:", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                  pw.Text("${invoice['total']}", style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Received:", style: const pw.TextStyle(fontSize: 8)),
                  pw.Text("${invoice['received'] ?? invoice['total']}", style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Balance:", style: const pw.TextStyle(fontSize: 8)),
                  pw.Text("${invoice['balance'] ?? '0.00'}", style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
              pw.SizedBox(height: 8),

              // Divider
              pw.Container(height: 0.5, color: PdfColors.grey500),
              pw.SizedBox(height: 8),

              // Footer Message
              if (footer.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    footer,
                    style: const pw.TextStyle(fontSize: 7),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
            ],
          );
        },
      ),
    );

    await _handleOutput(pdf, share, "Receipt_$invoiceNumber");
  }

  static Future<void> generateKhanbazInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    required dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(await rootBundle.load("assets/fonts/Roboto-Regular.ttf"));
    final boldFont = pw.Font.ttf(await rootBundle.load("assets/fonts/Roboto-Regular.ttf"));

    final date = DateFormat('dd-MM-yyyy').format(
      DateTime.parse(
        invoice['payment_date'] ?? invoice['display_date'] ?? invoice['created_at'] ?? DateTime.now().toIso8601String(),
      ),
    );

    final business = await BusinessDao.getById(businessId);
    final businessName = business?['name'] ?? 'KHANBAZ TRADERS';
    final businessAddress = business?['address'] ?? 'Miranshah Road Near Brage Petrol Pump';
    final businessPhone = business?['phone'] ?? '03340560088';
    final invoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    // 'salesman' might not exist in invoice directly unless passed, default to User or empty.
    final salesman = invoice['salesman'] ?? 'Faheem k'; // Or fetch from User.

    final partyName = party['name'] ?? '';
    final partyPhone = party['phone'] ?? '';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        footer: (pw.Context context) {
          if (context.pageNumber != context.pagesCount) {
            return pw.SizedBox.shrink();
          }
          return pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              // Detachable Cut-Line Separator
              pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Divider(
                      borderStyle: pw.BorderStyle.dashed,
                      thickness: 1,
                      color: PdfColors.grey600,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                    child: pw.Text(
                      "CUT HERE FOR RECEIPT / BILL VERIFICATION",
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Divider(
                      borderStyle: pw.BorderStyle.dashed,
                      thickness: 1,
                      color: PdfColors.grey600,
                    ),
                  ),
                ],
              ),

              pw.SizedBox(height: 12),

              // Detachable Receipt & Bill Verification Section
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 0.5, color: PdfColors.black),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Receipt Header
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.grey200,
                        border: pw.Border(
                          bottom: pw.BorderSide(width: 0.5),
                        ),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            "RECEIPT & BILL VERIFICATION",
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          pw.Text(
                            "Invoice No: $invoiceNo   |   Date: $date",
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Acknowledgment Statement
                    pw.Padding(
                      padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 12),
                      child: pw.Text(
                        "I / We acknowledge receipt of the above-mentioned items in good condition and confirm that the bill amount is correct.",
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey800,
                        ),
                      ),
                    ),

                    // Signature Lines Row
                    pw.Padding(
                      padding: const pw.EdgeInsets.fromLTRB(16, 24, 16, 12),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          // Customer / Supplier Signature
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Container(
                                width: 170,
                                decoration: const pw.BoxDecoration(
                                  border: pw.Border(
                                    top: pw.BorderSide(width: 0.5),
                                  ),
                                ),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                partyName.isNotEmpty
                                    ? partyName.toUpperCase()
                                    : "CUSTOMER / SUPPLIER",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                              pw.Text(
                                "Customer / Supplier Signature (Bill Verified)",
                                style: const pw.TextStyle(
                                  fontSize: 8,
                                  color: PdfColors.grey600,
                                ),
                              ),
                            ],
                          ),

                          // Authorized Signature
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              pw.Container(
                                width: 170,
                                decoration: const pw.BoxDecoration(
                                  border: pw.Border(
                                    top: pw.BorderSide(width: 0.5),
                                  ),
                                ),
                              ),
                              pw.SizedBox(height: 4),
                              pw.Text(
                                "AUTHORIZED SIGNATURE",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                  fontSize: 9,
                                ),
                              ),
                              pw.Text(
                                "For $businessName",
                                style: const pw.TextStyle(
                                  fontSize: 8,
                                  color: PdfColors.grey600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        build: (pw.Context ctx) {
          final khanbazColumnWidths = <int, pw.TableColumnWidth>{
            0: const pw.FlexColumnWidth(1),
            1: const pw.FlexColumnWidth(4),
            2: const pw.FlexColumnWidth(1.5),
            3: const pw.FlexColumnWidth(1.5),
            4: const pw.FlexColumnWidth(2),
            5: const pw.FlexColumnWidth(2.5),
          };
          return [
            pw.Center(child: pw.Text("Invoice", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16))),
            pw.SizedBox(height: 10),
            // Header Top
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(businessName.toUpperCase(), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.Text(businessAddress, style: const pw.TextStyle(fontSize: 10)),
                    pw.Text("Phone no.: $businessPhone", style: const pw.TextStyle(fontSize: 10)),
                  ]
                ),
                pw.Container(
                  width: 250,
                  decoration: pw.BoxDecoration(border: pw.Border.all()),
                  child: pw.Column(
                    children: [
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(border: pw.Border(right: pw.BorderSide(), bottom: pw.BorderSide())),
                              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Invoice No.", style: const pw.TextStyle(fontSize: 9)), pw.Text(invoiceNo.toString(), style: const pw.TextStyle(fontSize: 11))])
                            )
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide())),
                              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Date", style: const pw.TextStyle(fontSize: 9)), pw.Text(date, style: const pw.TextStyle(fontSize: 11))])
                            )
                          ),
                        ]
                      ),
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(border: pw.Border(right: pw.BorderSide())),
                              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [pw.Text("Salesman", style: const pw.TextStyle(fontSize: 9)), pw.Text(salesman, style: const pw.TextStyle(fontSize: 11))])
                            )
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              child: pw.Text("")
                            )
                          ),
                        ]
                      ),
                    ]
                  )
                )
              ]
            ),
            pw.Divider(),
            // Bill To
            pw.Text("Bill To", style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 4),
            pw.Text(partyName.toUpperCase(), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
            pw.Text("Contact No. : $partyPhone", style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 10),
            
            // Items Table
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(width: 0.5),
              columnWidths: khanbazColumnWidths,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              cellAlignment: pw.Alignment.centerRight,
              headers: ['#', 'Item name', 'Quantity', 'Unit', 'Price/ Unit', 'Amount'],
              data: items.asMap().entries.map((e) {
                final idx = e.key + 1;
                final item = e.value;
                final qty = double.tryParse(item['quantity']?.toString() ?? '1') ?? 1;
                final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0;
                final amount = qty * price;
                return [
                  idx.toString(),
                  item['product_name'] ?? 'Item',
                  qty.toStringAsFixed(0),
                  item['base_unit'] ?? 'Ctn',
                  "Rs ${price.toStringAsFixed(2)}",
                  "Rs ${amount.toStringAsFixed(2)}"
                ];
              }).toList(),
            ),
            
            // Totals Row inside Table (hack: draw a custom table for totals)
            pw.Table(
              border: const pw.TableBorder(
                left: pw.BorderSide(width: 0.5),
                right: pw.BorderSide(width: 0.5),
                bottom: pw.BorderSide(width: 0.5),
                verticalInside: pw.BorderSide(width: 0.5),
              ),
              columnWidths: khanbazColumnWidths,
              children: [
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text("-", textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text("Total", textAlign: pw.TextAlign.left, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(
                      items.fold<double>(0, (p, e) => p + (double.tryParse(e['quantity']?.toString() ?? '0') ?? 0)).toStringAsFixed(0),
                      textAlign: pw.TextAlign.center, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)
                    )),
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text("", style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text("", style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(4), child: pw.Text(
                      "Rs ${(double.tryParse(invoice['total']?.toString() ?? '0') ?? 0).toStringAsFixed(2)}",
                      textAlign: pw.TextAlign.right, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)
                    )),
                  ]
                )
              ]
            ),
            
            pw.SizedBox(height: 10),
            
            // Footer Section
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text("Invoice Amount in Words", style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      pw.SizedBox(height: 4),
                      // Hardcoded placeholder or simple text, since amount-to-words dart library is likely missing
                      pw.Text("Amount: Rs ${(double.tryParse(invoice['total']?.toString() ?? '0') ?? 0).toStringAsFixed(2)} only", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ]
                  )
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(4),
                          decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.5)), color: PdfColors.grey200),
                          width: double.infinity,
                          child: pw.Text("Amounts", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                        ),
                        _buildKhanbazSummaryRow("Sub Total", invoice['total']),
                        _buildKhanbazSummaryRow("Total", invoice['total']),
                        _buildKhanbazSummaryRow("Received", invoice['received'] ?? 0),
                        _buildKhanbazSummaryRow("Balance", invoice.containsKey('current_balance') ? invoice['current_balance'] : ((double.tryParse(invoice['total']?.toString() ?? '0') ?? 0) - (double.tryParse(invoice['received']?.toString() ?? '0') ?? 0))),
                      ]
                    )
                  )
                )
              ]
            ),
          ];
        }
      )
    );

    await _handleOutput(pdf, share, "Invoice_${invoiceNo.toString().replaceAll('/', '-')}", context: context);
  }

  static pw.Widget _buildKhanbazSummaryRow(String label, dynamic amount) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: 0.2))),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
          pw.Text("Rs ${(double.tryParse(amount?.toString() ?? '0') ?? 0).toStringAsFixed(2)}", style: const pw.TextStyle(fontSize: 10)),
        ]
      )
    );
  }
}
