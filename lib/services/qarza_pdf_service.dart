import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

class QarzaPdfService {
  QarzaPdfService._();

  static Future<void> generateStatementPdf({
    required BuildContext context,
    required Map<String, dynamic> person,
    required List<Map<String, dynamic>> transactions,
    required Map<String, double> summary,
    DateTime? startDate,
    DateTime? endDate,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    final activeBizId = await UserDao.getActiveBusinessId();
    final business = await BusinessDao.getById(activeBizId);
    final settings = await BusinessSettingsDao.getSettings(activeBizId);

    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final currencyFmt = NumberFormat('#,##0.00', 'en_US');
    final dateFmt = DateFormat('dd MMM yyyy');

    final businessName = business?['name']?.toString() ?? 'Inventory Management';
    final businessPhone = settings?['phone']?.toString() ?? '';
    final businessAddress = settings?['address']?.toString() ?? '';

    final personName = person['name']?.toString() ?? 'N/A';
    final personPhone = person['phone']?.toString() ?? '';
    final personAddress = person['address']?.toString() ?? '';
    final personType = person['type']?.toString().toUpperCase() ?? 'BOTH';

    // Filter transactions if dates provided
    List<Map<String, dynamic>> filteredTxs = transactions;
    if (startDate != null || endDate != null) {
      filteredTxs = transactions.where((tx) {
        final txDateStr = tx['date']?.toString();
        if (txDateStr == null) return false;
        final d = DateTime.tryParse(txDateStr);
        if (d == null) return true;
        if (startDate != null && d.isBefore(DateTime(startDate.year, startDate.month, startDate.day))) return false;
        if (endDate != null && d.isAfter(DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59))) return false;
        return true;
      }).toList();
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: fontRegular,
          bold: fontBold,
        ),
        header: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        businessName,
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 20,
                          color: PdfColors.blue900,
                        ),
                      ),
                      if (businessPhone.isNotEmpty)
                        pw.Text('Phone: $businessPhone', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      if (businessAddress.isNotEmpty)
                        pw.Text('Address: $businessAddress', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.blue800,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          'QARZA STATEMENT',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 12,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Date: ${dateFmt.format(DateTime.now())}',
                        style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                      ),
                      if (startDate != null || endDate != null)
                        pw.Text(
                          'Period: ${startDate != null ? dateFmt.format(startDate) : 'Start'} - ${endDate != null ? dateFmt.format(endDate) : 'Present'}',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                        ),
                    ],
                  ),
                ],
              ),
              pw.Divider(thickness: 1, color: PdfColors.grey300),
              pw.SizedBox(height: 8),

              // Person Details Card
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: PdfColors.grey300),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Party / Person Name: $personName', style: pw.TextStyle(font: fontBold, fontSize: 11)),
                        if (personPhone.isNotEmpty)
                          pw.Text('Phone: $personPhone', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
                        if (personAddress.isNotEmpty)
                          pw.Text('Address: $personAddress', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('Account Type: $personType', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800)),
                        if (summary['total_given']! > 0 || summary['total_given_return']! > 0)
                          pw.Text(
                            'Receivable: PKR ${currencyFmt.format(summary['net_given'])}',
                            style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green800),
                          ),
                        if (summary['total_taken']! > 0 || summary['total_taken_return']! > 0)
                          pw.Text(
                            'Payable: PKR ${currencyFmt.format(summary['net_taken'])}',
                            style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.red800),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
            ],
          );
        },
        build: (pw.Context ctx) {
          return [
            // Transaction Table
            pw.TableHelper.fromTextArray(
              headers: ['Date', 'Type', 'Description / Note', 'Mode', 'Amount (PKR)', 'Balance (PKR)'],
              headerStyle: pw.TextStyle(font: fontBold, color: PdfColors.white, fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
              headerAlignment: pw.Alignment.centerLeft,
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              data: () {
                double runningBal = 0.0;
                return filteredTxs.map((tx) {
                  final type = tx['type']?.toString().toUpperCase() ?? '';
                  final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                  final date = tx['date']?.toString() ?? '';
                  final note = tx['note']?.toString() ?? '-';
                  final isBank = (tx['payment_type']?.toString().toLowerCase() == 'bank') || tx['payment_method']?.toString() == 'BANK';
                  final bankName = tx['bank_name']?.toString() ?? '';
                  final ref = tx['transaction_ref']?.toString() ?? '';
                  String mode = isBank ? (bankName.isNotEmpty ? 'Bank ($bankName)' : 'BANK') : (tx['payment_method']?.toString() ?? 'CASH');
                  if (ref.isNotEmpty) {
                    mode += ' [Ref: $ref]';
                  }

                  String typeLabel = type;
                  if (type == 'GIVEN') {
                    typeLabel = 'Loan Given (قرضہ دیا)';
                    runningBal += amount;
                  } else if (type == 'GIVEN_RETURN') {
                    typeLabel = 'Return Received (واپسی آئی)';
                    runningBal -= amount;
                  } else if (type == 'TAKEN') {
                    typeLabel = 'Loan Taken (قرضہ لیا)';
                    runningBal += amount;
                  } else if (type == 'TAKEN_RETURN') {
                    typeLabel = 'Return Paid (واپسی دی)';
                    runningBal -= amount;
                  }

                  return [
                    date,
                    typeLabel,
                    note,
                    mode,
                    currencyFmt.format(amount),
                    currencyFmt.format(runningBal),
                  ];
                }).toList();
              }(),
            ),
            pw.SizedBox(height: 16),

            // Summary Table / Cards
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Container(
                  width: 250,
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColors.grey300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (summary['total_given']! > 0 || summary['total_given_return']! > 0) ...[
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Total Given:', style: const pw.TextStyle(fontSize: 9)),
                            pw.Text('PKR ${currencyFmt.format(summary['total_given'])}', style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Total Received Back:', style: const pw.TextStyle(fontSize: 9)),
                            pw.Text('PKR ${currencyFmt.format(summary['total_given_return'])}', style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Net Receivable:', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green900)),
                            pw.Text('PKR ${currencyFmt.format(summary['net_given'])}', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green900)),
                          ],
                        ),
                        pw.SizedBox(height: 6),
                      ],
                      if (summary['total_taken']! > 0 || summary['total_taken_return']! > 0) ...[
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Total Taken:', style: const pw.TextStyle(fontSize: 9)),
                            pw.Text('PKR ${currencyFmt.format(summary['total_taken'])}', style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Total Repaid / Returned:', style: const pw.TextStyle(fontSize: 9)),
                            pw.Text('PKR ${currencyFmt.format(summary['total_taken_return'])}', style: const pw.TextStyle(fontSize: 9)),
                          ],
                        ),
                        pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text('Net Payable:', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.red900)),
                            pw.Text('PKR ${currencyFmt.format(summary['net_taken'])}', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.red900)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ];
        },
        footer: (pw.Context ctx) {
          return pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Generated via Inventory Management System', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
              pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            ],
          );
        },
      ),
    );

    final fileName = 'Qarza_Statement_${personName.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}_${DateTime.now().millisecondsSinceEpoch}';

    if (!share && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(title: Text('Statement - $personName')),
            body: PdfPreview(
              build: (format) async => pdf.save(),
              pdfFileName: '$fileName.pdf',
            ),
          ),
        ),
      );
    } else {
      await Printing.sharePdf(
        bytes: await pdf.save(),
        filename: '$fileName.pdf',
      );
    }
  }
}
