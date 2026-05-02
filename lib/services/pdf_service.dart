import 'dart:io';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PdfService {
  PdfService._();

  /// Helper to choose between Direct Print (Desktop) and Share (Mobile)
  static Future<void> _handleOutput(pw.Document pdf, bool share, String fileName) async {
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
        invoice['payment_date'] ?? invoice['display_date'] ?? invoice['created_at'],
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Text(
            "INVOICE",
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 20),

          pw.Text("Party: ${party['name']}"),
          pw.Text("Invoice #: ${invoice['bill_no']}"),
          pw.Text("Date: $date"),

          pw.SizedBox(height: 20),

          pw.Table.fromTextArray(
            headers: ["Product", "Qty", "Unit Price", "Total"],
            data: items.map((item) {
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;
              
              final qtyStr = '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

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
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );

    await _handleOutput(pdf, share, "Invoice_${invoice['bill_no']}");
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

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        payment['payment_date'] ?? payment['created_at'],
      ),
    );

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Text(
            "PAYMENT RECEIPT",
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 20),

          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(),
            ),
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

          pw.Table.fromTextArray(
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
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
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
        (pay['payment_date'] ?? pay['created_at'])
            .toString()
            .split("T")
            .first,
        "Payment",
        "",
        pay['total'].toString(),
      ]);
    }

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font),
        build: (context) => [
          pw.Text(
            "PARTY STATEMENT",
            style: pw.TextStyle(
              fontSize: 24,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 16),

          pw.Text("Party: ${party['name']}"),

          pw.SizedBox(height: 20),

          pw.Table.fromTextArray(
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
        ],
      ),
    );

    await _handleOutput(pdf, share, "Statement_${party['name'].toString().replaceAll(' ', '_')}");
  }
}
