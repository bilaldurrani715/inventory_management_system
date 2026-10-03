import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';

class CashBookPdfService {
  CashBookPdfService._();

  static Future<void> generateStatementPdf({
    required BuildContext context,
    required List<Map<String, dynamic>> entries,
    required double cashIn,
    required double cashOut,
    required double balance,
    required double cashInHand,
    required double bankBalance,
    String filterType = 'all',
    DateTime? startDate,
    DateTime? endDate,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    final activeBizId = await UserDao.getActiveBusinessId();
    final business = await BusinessDao.getById(activeBizId);
    final settings = await BusinessSettingsDao.getSettings(activeBizId);

    pw.Font fontRegular;
    pw.Font fontBold;
    try {
      fontRegular = await PdfGoogleFonts.robotoRegular();
      fontBold = await PdfGoogleFonts.robotoBold();
    } catch (_) {
      fontRegular = pw.Font.helvetica();
      fontBold = pw.Font.helveticaBold();
    }

    final currencyFmt = NumberFormat('#,##0.00', 'en_US');
    final dateFmt = DateFormat('dd MMM yyyy');
    final timeFmt = DateFormat('hh:mm a');

    final businessName = business?['name']?.toString() ?? 'Inventory Management System';
    final businessPhone = settings?['phone']?.toString() ?? '';
    final businessAddress = settings?['address']?.toString() ?? '';

    String filterPeriodText = 'All Transactions';
    if (startDate != null && endDate != null) {
      if (startDate.year == endDate.year &&
          startDate.month == endDate.month &&
          startDate.day == endDate.day) {
        filterPeriodText = dateFmt.format(startDate);
      } else {
        filterPeriodText = '${dateFmt.format(startDate)} - ${dateFmt.format(endDate)}';
      }
    } else if (startDate != null) {
      filterPeriodText = 'From ${dateFmt.format(startDate)}';
    } else if (endDate != null) {
      filterPeriodText = 'Until ${dateFmt.format(endDate)}';
    }

    String filterTypeText = 'All Entries';
    if (filterType == 'in') filterTypeText = 'Cash In Only';
    if (filterType == 'out') filterTypeText = 'Cash Out Only';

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
              // Business & Document Title Header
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
                          fontSize: 18,
                          color: PdfColors.blue900,
                        ),
                      ),
                      if (businessPhone.isNotEmpty)
                        pw.Text(
                          'Phone: $businessPhone',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                        ),
                      if (businessAddress.isNotEmpty)
                        pw.Text(
                          'Address: $businessAddress',
                          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.blue800,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          'CASH BOOK STATEMENT',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 11,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Generated: ${dateFmt.format(DateTime.now())} ${timeFmt.format(DateTime.now())}',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Period: $filterPeriodText  ($filterTypeText)',
                        style: pw.TextStyle(fontSize: 8, font: fontBold, color: PdfColors.grey800),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Divider(thickness: 1, color: PdfColors.grey300),
              pw.SizedBox(height: 6),

              // KPI Summary Banner (Only printed on the first page)
              if (ctx.pageNumber == 1) ...[
                pw.Row(
                  children: [
                    // Cash in Hand
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey100,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Cash in Hand', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs ${currencyFmt.format(cashInHand)}',
                              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.blue900),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    // Bank Balance
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.grey100,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Bank Balance', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs ${currencyFmt.format(bankBalance)}',
                              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.indigo900),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    // Total Cash In
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.green50,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: PdfColors.green200, width: 0.5),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Total Cash In', style: const pw.TextStyle(fontSize: 8, color: PdfColors.green800)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs ${currencyFmt.format(cashIn)}',
                              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.green900),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    // Total Cash Out
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.red50,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(color: PdfColors.red200, width: 0.5),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Total Cash Out', style: const pw.TextStyle(fontSize: 8, color: PdfColors.red800)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs ${currencyFmt.format(cashOut)}',
                              style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.red900),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    // Net Flow
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: balance >= 0 ? PdfColors.teal50 : PdfColors.orange50,
                          borderRadius: pw.BorderRadius.circular(4),
                          border: pw.Border.all(
                            color: balance >= 0 ? PdfColors.teal200 : PdfColors.orange200,
                            width: 0.5,
                          ),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text('Net Period Flow', style: pw.TextStyle(fontSize: 8, color: balance >= 0 ? PdfColors.teal800 : PdfColors.orange900)),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Rs ${currencyFmt.format(balance)}',
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: 10,
                                color: balance >= 0 ? PdfColors.teal900 : PdfColors.orange900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 10),
              ],
            ],
          );
        },
        build: (pw.Context ctx) {
          if (entries.isEmpty) {
            return [
              pw.Center(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 40),
                  child: pw.Text(
                    'No cash entries recorded for this period.',
                    style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
                  ),
                ),
              ),
            ];
          }

          // Build row data
          final rows = <List<String>>[];
          // Reverse order to calculate running balance chronologically if desired, or keep as is
          // Usually entries are passed DESC, let's format each entry cleanly
          for (int idx = 0; idx < entries.length; idx++) {
            final e = entries[idx];
            final isIn = e['type'] == 'in';
            final isLumpSum = e['is_lump_sum'] == true;
            final double amount = (e['amount'] as num?)?.toDouble() ?? 0.0;

            final String dateRaw = e['created_at']?.toString() ?? '';
            String formattedDate = dateRaw;
            try {
              final dt = DateTime.parse(dateRaw);
              formattedDate = '${dateFmt.format(dt)}\n${timeFmt.format(dt)}';
            } catch (_) {}

            final String party = e['party_name']?.toString() ?? '';
            final String source = e['source']?.toString() ?? '';
            final String txType = e['transaction_type']?.toString() ?? '';
            final String billNo = e['bill_no']?.toString() ?? '';
            final String paymentType = (e['payment_type']?.toString() ?? 'cash').toUpperCase();
            final String bankName = e['bank_name']?.toString() ?? '';
            final String ref = e['transaction_ref']?.toString() ?? '';

            String desc = '';
            String category = '';

            if (isLumpSum) {
              final count = (e['settlement_items'] as List?)?.length ?? 1;
              desc = party.isNotEmpty ? '$party (Lump Sum - $count Bills)' : 'Lump Sum ($count Bills)';
              category = 'Settlement';
            } else if (source == 'expense' || txType == 'expense') {
              desc = billNo.isNotEmpty ? billNo : (ref.isNotEmpty ? ref : 'Business Expense');
              category = 'Expense';
            } else if (source == 'investor' || txType.startsWith('investor')) {
              desc = party.isNotEmpty ? '$party (Investor)' : 'Investor Deposit/Return';
              category = 'Investor';
            } else if (source == 'transfer' || txType == 'transfer') {
              desc = billNo.isNotEmpty ? billNo : 'Account Transfer';
              category = 'Transfer';
            } else if (party.isNotEmpty) {
              desc = billNo.isNotEmpty && billNo != 'Opening Balance' ? '$party (Bill #$billNo)' : party;
              category = isIn ? 'Customer' : 'Supplier';
            } else {
              desc = billNo.isNotEmpty ? billNo : (ref.isNotEmpty ? ref : (isIn ? 'Cash Inflow' : 'Cash Outflow'));
              category = 'Direct';
            }

            String accountMode = paymentType;
            if (paymentType == 'BANK' && bankName.isNotEmpty) {
              accountMode = bankName;
            } else if (paymentType == 'CASH') {
              accountMode = 'Cash Hand';
            }

            final inText = isIn ? currencyFmt.format(amount) : '-';
            final outText = !isIn ? currencyFmt.format(amount) : '-';

            rows.add([
              '${idx + 1}',
              formattedDate,
              desc,
              category,
              accountMode,
              inText,
              outText,
            ]);
          }

          return [
            pw.TableHelper.fromTextArray(
              headers: ['#', 'Date & Time', 'Description / Particulars', 'Category', 'Mode', 'Cash In (PKR)', 'Cash Out (PKR)'],
              headerStyle: pw.TextStyle(font: fontBold, color: PdfColors.white, fontSize: 8),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
              headerAlignment: pw.Alignment.centerLeft,
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              columnWidths: {
                0: const pw.FixedColumnWidth(20),
                1: const pw.FixedColumnWidth(65),
                2: const pw.FlexColumnWidth(2.5),
                3: const pw.FixedColumnWidth(55),
                4: const pw.FixedColumnWidth(55),
                5: const pw.FixedColumnWidth(65),
                6: const pw.FixedColumnWidth(65),
              },
              data: rows,
            ),
            pw.SizedBox(height: 12),

            // Summary Totals Bottom Right Box
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.end,
              children: [
                pw.Container(
                  width: 240,
                  padding: const pw.EdgeInsets.all(8),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: PdfColors.grey300, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Total Inflow (Cash In):', style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                            'PKR ${currencyFmt.format(cashIn)}',
                            style: pw.TextStyle(font: fontBold, fontSize: 8, color: PdfColors.green900),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 3),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Total Outflow (Cash Out):', style: const pw.TextStyle(fontSize: 8)),
                          pw.Text(
                            'PKR ${currencyFmt.format(cashOut)}',
                            style: pw.TextStyle(font: fontBold, fontSize: 8, color: PdfColors.red900),
                          ),
                        ],
                      ),
                      pw.Divider(thickness: 0.5, color: PdfColors.grey400),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Net Period Balance:', style: pw.TextStyle(font: fontBold, fontSize: 9)),
                          pw.Text(
                            'PKR ${currencyFmt.format(balance)}',
                            style: pw.TextStyle(
                              font: fontBold,
                              fontSize: 9,
                              color: balance >= 0 ? PdfColors.teal900 : PdfColors.orange900,
                            ),
                          ),
                        ],
                      ),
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
              pw.Text(
                'Generated via Inventory Management System',
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
              ),
              pw.Text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
              ),
            ],
          );
        },
      ),
    );

    final fileName = 'Cash_Book_Statement_${DateTime.now().millisecondsSinceEpoch}';

    if (!share && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => Scaffold(
            appBar: AppBar(
              title: const Text('Cash Book Statement Preview'),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1E293B),
              elevation: 1,
            ),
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
