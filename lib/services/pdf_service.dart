import 'dart:io';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';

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
    String fileName,
  ) async {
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
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'],
      ),
    );

    final businessId =
        invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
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
            pw.Text(party['phone'].toString()),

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

    await _handleOutput(pdf, share, "Invoice_$invoiceNumber");
  }

  static Future<void> generatePaymentPdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> payment,
    bool share = false,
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

    await _handleOutput(pdf, share, "Receipt_${payment['id']}");
  }

  static Future<void> generateFullStatementPdf({
    required Map<String, dynamic> party,
    required List<Map<String, dynamic>> invoices,
    required List<Map<String, dynamic>> payments,
    required double totalDebit,
    required double totalCredit,
    bool share = false,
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
    );
  }
}
