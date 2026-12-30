import 'dart:convert';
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
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/core/utils/urdu_reshaper.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';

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
      await Navigator.push(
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
        filename: fileName.endsWith('.pdf') ? fileName : '$fileName.pdf',
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (format) async => pdf.save(),
        name: fileName,
      );
    }
  }

  static Future<String> _getSalesman(Map<String, dynamic> invoice) async {
    String salesmanVal = invoice['salesman']?.toString().trim() ?? '';
    if (salesmanVal.isEmpty) {
      final txId = invoice['id'] ?? invoice['transaction_id'];
      if (txId != null && txId is int) {
        final db = await DatabaseHelper.instance.database;
        final res = await db.query(
          'transactions',
          columns: ['salesman'],
          where: 'id = ?',
          whereArgs: [txId],
          limit: 1,
        );
        if (res.isNotEmpty) {
          salesmanVal = res.first['salesman']?.toString().trim() ?? '';
        }
      }
    }
    return salesmanVal.isNotEmpty ? salesmanVal : '-';
  }

    static String _getItemAttributesDisplay(Map<String, dynamic> item) {
    final rawCustom = item['custom_attributes'];
    if (rawCustom != null && rawCustom.toString().trim().isNotEmpty) {
      try {
        dynamic decoded = rawCustom;
        if (rawCustom is String) {
          decoded = jsonDecode(rawCustom);
        }
        if (decoded is Map && decoded.isNotEmpty) {
          final entries = decoded.entries
              .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
              .map((e) => "${e.key}: ${e.value.toString().trim()}")
              .toList();
          if (entries.isNotEmpty) {
            return entries.join(' | ');
          }
        }
      } catch (_) {}
    }
    final s = item['serial_no']?.toString();
    if (s != null && s.trim().isNotEmpty) {
      return s.trim();
    }
    return '';
  }

  static List<MapEntry<String, String>> _getItemAttributesList(Map<String, dynamic> item) {
    final list = <MapEntry<String, String>>[];
    final rawCustom = item['custom_attributes'];
    if (rawCustom != null && rawCustom.toString().trim().isNotEmpty) {
      try {
        dynamic decoded = rawCustom;
        if (rawCustom is String) {
          decoded = jsonDecode(rawCustom);
        }
        if (decoded is Map && decoded.isNotEmpty) {
          for (final entry in decoded.entries) {
            if (entry.value != null && entry.value.toString().trim().isNotEmpty) {
              list.add(MapEntry(entry.key.toString().trim(), entry.value.toString().trim()));
            }
          }
        }
      } catch (_) {}
    }
    final s = item['serial_no']?.toString();
    if (s != null && s.trim().isNotEmpty) {
      final alreadyHas = list.any(
        (e) => e.key.toLowerCase().contains('serial') || e.key.toLowerCase().contains('imei'),
      );
      if (!alreadyHas) {
        list.insert(0, MapEntry('Serial / IMEI', s.trim()));
      }
    }
    return list;
  }

  static List<Map<String, dynamic>> _mergeDuplicateItems(List<Map<String, dynamic>> items) {
    final Map<String, Map<String, dynamic>> merged = {};
    for (var item in items) {
      final productId = item['product_id'] ?? item['product_name'] ?? 'unknown';
      final price = item['price'] ?? 0;
      final saleUnit = item['sale_unit'] ?? '';
      final isReturn = item['is_return'] ?? 0;
      final discount = item['discount'] ?? 0;
      final discountPercent = item['discount_percent'] ?? 0;

      final key = '${productId}_${price}_${saleUnit}_${isReturn}_${discount}_${discountPercent}';

      if (merged.containsKey(key)) {
        final existing = merged[key]!;
        final currentQty = double.tryParse(existing['quantity']?.toString() ?? '0') ?? 0;
        final newQty = double.tryParse(item['quantity']?.toString() ?? '0') ?? 0;
        existing['quantity'] = currentQty + newQty;

        final currentBaseQty = double.tryParse(existing['base_quantity']?.toString() ?? '0') ?? 0;
        final newBaseQty = double.tryParse(item['base_quantity']?.toString() ?? '0') ?? 0;
        existing['base_quantity'] = currentBaseQty + newBaseQty;
        
        final existingContainer = existing['container_no']?.toString() ?? '';
        final newContainer = item['container_no']?.toString() ?? '';
        if (newContainer.isNotEmpty && existingContainer != newContainer) {
             existing['container_no'] = existingContainer.isEmpty ? newContainer : '$existingContainer, $newContainer';
        }
        final existingSerial = existing['serial_no']?.toString() ?? '';
        final newSerial = item['serial_no']?.toString() ?? '';
        if (newSerial.isNotEmpty && existingSerial != newSerial) {
             existing['serial_no'] = existingSerial.isEmpty ? newSerial : '$existingSerial, $newSerial';
        }
        if (existing['custom_attributes'] == null && item['custom_attributes'] != null) {
             existing['custom_attributes'] = item['custom_attributes'];
        }
      } else {
        merged[key] = Map<String, dynamic>.from(item);
      }
    }
    return merged.values.toList();
  }

  static Future<void> generateInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    BuildContext? context,
  }) async {
    items = _mergeDuplicateItems(items);
    final businessId =
        invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final template = settings?['invoice_template'] ?? 'Default';
    final normalizedInvoice = Map<String, dynamic>.from(invoice);
    if (!normalizedInvoice.containsKey('received') &&
        normalizedInvoice.containsKey('paid_amount')) {
      normalizedInvoice['received'] = normalizedInvoice['paid_amount'];
    }

    final normalizedParty = Map<String, dynamic>.from(party);
    final rawCustomerDetails = normalizedInvoice['customer_details'];
    if (rawCustomerDetails != null && rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final Map<String, dynamic> walkin = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        if (walkin['name'] != null && walkin['name'].toString().trim().isNotEmpty) {
          normalizedParty['name'] = walkin['name'].toString().trim();
        }
        if (walkin['father_name'] != null && walkin['father_name'].toString().trim().isNotEmpty) {
          normalizedParty['father_name'] = walkin['father_name'].toString().trim();
        }
        if (walkin['cnic'] != null && walkin['cnic'].toString().trim().isNotEmpty) {
          normalizedParty['cnic'] = walkin['cnic'].toString().trim();
        }
        if (walkin['phone'] != null && walkin['phone'].toString().trim().isNotEmpty) {
          normalizedParty['phone'] = walkin['phone'].toString().trim();
        }
        if (walkin['address'] != null && walkin['address'].toString().trim().isNotEmpty) {
          normalizedParty['address'] = walkin['address'].toString().trim();
        }
      } catch (e) {
        debugPrint('Error parsing customer_details in generateInvoicePdf: $e');
      }
    }
    if (normalizedParty['id'] != null) {
      try {
        final freshBal = await PartyDao.reconcileBalance(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        normalizedParty['balance'] = freshBal;
      } catch (_) {
        final dbParty = await PartyDao.getById(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        if (dbParty != null) {
          normalizedParty['balance'] = dbParty['balance'];
        }
      }
    }

    final receivedVal = (normalizedInvoice['received'] as num?)?.toDouble() ??
        (normalizedInvoice['cash_received'] as num?)?.toDouble() ??
        (normalizedInvoice['paid_amount'] as num?)?.toDouble() ??
        (normalizedInvoice['paid'] as num?)?.toDouble() ??
        double.tryParse((normalizedInvoice['received'] ??
                normalizedInvoice['cash_received'] ??
                normalizedInvoice['paid_amount'] ??
                normalizedInvoice['paid'] ??
                '0')
            .toString()) ??
        0.0;
    normalizedInvoice['received'] = receivedVal;

    // 🔥 Check returned amount for this bill (RET-$billNo)
    double returnedAmount = (normalizedInvoice['returned_amount'] as num?)?.toDouble() ??
        double.tryParse(normalizedInvoice['returned_amount']?.toString() ?? '0') ?? 0.0;
    final billNoStr = normalizedInvoice['bill_no']?.toString() ??
        normalizedInvoice['invoice_no']?.toString() ??
        '';
    if (returnedAmount == 0.0 && billNoStr.isNotEmpty && !billNoStr.startsWith('RET-')) {
      try {
        returnedAmount = await TransactionDao.getReturnedTotal(billNoStr);
      } catch (_) {}
    }
    normalizedInvoice['returned_amount'] = returnedAmount;

    if (normalizedParty['balance'] != null) {
      final currentBalance = (normalizedParty['balance'] as num).toDouble();
      normalizedInvoice['current_balance'] ??= currentBalance;
      if (!normalizedInvoice.containsKey('previous_balance')) {
        final total = (normalizedInvoice['total'] as num?)?.toDouble() ?? 0.0;
        final isReturn = (normalizedInvoice['is_return'] == 1) ||
            (normalizedInvoice['type']?.toString().toLowerCase() == 'sale_return');
        final type =
            normalizedInvoice['type']?.toString().toLowerCase() ?? 'sale';

        double prevBal = currentBalance;
        if (type == 'sale') {
          if (isReturn) {
            prevBal = currentBalance + (total - receivedVal);
          } else {
            prevBal = currentBalance - (total - receivedVal);
          }
        } else if (type == 'purchase') {
          if (isReturn) {
            prevBal = currentBalance - (total - receivedVal);
          } else {
            prevBal = currentBalance + (total - receivedVal);
          }
        } else if (type == 'sale_return') {
          prevBal = currentBalance + (total - receivedVal);
        } else if (type == 'purchase_return') {
          prevBal = currentBalance - (total - receivedVal);
        }

        normalizedInvoice['previous_balance'] = prevBal;
      }
    }

    if (template == 'Khanbaz' && InvoiceTemplateConfig.showKhanbazTemplate) {
      return generateKhanbazInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Hassan Enterprises' &&
        InvoiceTemplateConfig.showHassanTemplate) {
      return generateHassanInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if ((template == 'Najid Fancy Showroom' ||
            template == 'Najid Urdu') &&
        InvoiceTemplateConfig.showNajidTemplate) {
      return generateNajidInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        context: context,
      );
    } else if (template == 'Thermal 80mm') {
      return generateThermalInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        context: context,
      );
    } else if (template == 'Modern') {
      return generateModernInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Minimal') {
      return generateMinimalInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Master Auto' &&
        InvoiceTemplateConfig.showMasterAutoTemplate) {
      return generateMasterAutoInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Sufyan and Brothers' &&
        InvoiceTemplateConfig.showSufyanTemplate) {
      return generateSufyanInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if (template == 'Salman Mobile' ||
        template == 'Salman Mobile (Bannu Sale & Purchase)') {
      return generateSalmanMobileInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if ((template == 'Raza and Ahmad' ||
            template == 'Raza & Ahmad' ||
            template == 'Raza and Ahmad Traders' ||
            template == 'Raza & Ahmad Traders') &&
        InvoiceTemplateConfig.showRazaTemplate) {
      return generateRazaInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else if ((template == 'Inam Khattak' ||
            template == 'Inam Khattak Iron Store') &&
        InvoiceTemplateConfig.showInamKhattakTemplate) {
      return generateInamKhattakInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
        items: items,
        share: share,
        businessId: businessId,
        settings: settings,
        context: context,
      );
    } else {
      return generateStandardInvoicePdf(
        party: normalizedParty,
        invoice: normalizedInvoice,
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
    final salesman = await _getSalesman(invoice);
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;

    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font, fontFallback: _fallbackList),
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
                  if (InvoiceTemplateConfig.showSalesmanInInvoice)
                    pw.Text("Salesman: $salesman"),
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
          if (party['father_name'] != null &&
              party['father_name'].toString().isNotEmpty)
            pw.Text("S/O: ${party['father_name']}"),
          if (party['cnic'] != null &&
              party['cnic'].toString().isNotEmpty)
            pw.Text("CNIC: ${party['cnic']}"),
          if (party['phone'] != null && party['phone'].toString().isNotEmpty)
            pw.Text('Phone: ${party['phone']}'),
          if (party['address'] != null &&
              party['address'].toString().isNotEmpty)
            pw.Text('Address: ${party['address']}'),

          pw.SizedBox(height: 20),

          pw.TableHelper.fromTextArray(
            headers: ["Sr #", "Product", "Qty", "Unit Price", "Total"],
            data: items.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;

              final qtyStr =
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

              final prodName = item['product_name']?.toString() ?? '';
              final attrs = _getItemAttributesDisplay(item);
              final prodDisplay = attrs.isNotEmpty
                  ? '$prodName\n$attrs'
                  : prodName;

              return [
                (index + 1).toString(),
                prodDisplay,
                qtyStr,
                price.toStringAsFixed(2),
                (qty * price).toStringAsFixed(2),
              ];
            }).toList(),
          ),

          pw.SizedBox(height: 20),

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                if (invoice.containsKey('previous_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Text(
                    "Previous Balance: ${invoice['previous_balance']}",
                    style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
                  ),
                if (InvoiceTemplateConfig.showProductDiscount)
                  pw.Text(
                    "$discountLabel: ${totalDiscount.toStringAsFixed(2)}",
                    style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
                  ),
                pw.Text(
                  InvoiceTemplateConfig.showProductDiscount
                      ? "Total - Discount: ${invoice['total']}"
                      : "Total: ${invoice['total']}",
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (invoice.containsKey('received'))
                  pw.Text(
                    "Received: ${invoice['received']}",
                    style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
                  ),
                if (invoice.containsKey('current_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Text(
                    "Remaining: ${invoice['current_balance']}",
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 15,
                    ),
                  )
                else if (((invoice['total'] as num?)?.toDouble() ?? 0.0) -
                        (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0) >
                    0.01)
                  pw.Text(
                    "Balance Due: ${(((invoice['total'] as num?)?.toDouble() ?? 0.0) - (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0)).toStringAsFixed(2)}",
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 15,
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
    final salesman = await _getSalesman(invoice);
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;

    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font, fontFallback: _fallbackList),
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header Banner
          pw.Container(
            decoration: const pw.BoxDecoration(
              color: PdfColors.blue800,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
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
                    if (phone.isNotEmpty)
                      pw.Text(
                        "Phone: $phone",
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                        ),
                      ),
                    if (address.isNotEmpty)
                      pw.Text(
                        address,
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                        ),
                      ),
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
                    pw.Text(
                      "Invoice #: $invoiceNumber",
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                    pw.Text(
                      "Date: $date",
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                      ),
                    ),
                    if (InvoiceTemplateConfig.showSalesmanInInvoice)
                      pw.Text(
                        "Salesman: $salesman",
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                        ),
                      ),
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
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                if (party['phone'] != null &&
                    party['phone'].toString().isNotEmpty)
                  pw.Text(
                    "Phone: ${party['phone']}",
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                if (party['father_name'] != null &&
                    party['father_name'].toString().isNotEmpty)
                  pw.Text(
                    "S/O: ${party['father_name']}",
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                if (party['cnic'] != null &&
                    party['cnic'].toString().isNotEmpty)
                  pw.Text(
                    "CNIC: ${party['cnic']}",
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                if (party['address'] != null &&
                    party['address'].toString().isNotEmpty)
                  pw.Text(
                    "Address: ${party['address']}",
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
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
            headers: ["Sr #", "Product", "Qty", "Unit Price", "Total"],
            data: items.map((item) {
              final qty = (item['quantity'] as num).toDouble();
              final bQty = (item['base_quantity'] as num?)?.toDouble() ?? qty;
              final price = (item['price'] as num).toDouble();
              final bUnit = item['base_unit']?.toString() ?? '';
              final sUnit = item['sale_unit']?.toString() ?? '';
              final hasConv = qty != bQty;

              final qtyStr =
                  '${bQty.toStringAsFixed(1)} $bUnit${hasConv ? "\n(${qty.toStringAsFixed(2)} $sUnit)" : ""}';

              final prodName = item['product_name']?.toString() ?? '';
              final attrs = _getItemAttributesDisplay(item);
              final prodDisplay = attrs.isNotEmpty ? '$prodName\n$attrs' : prodName;

              return [
                prodDisplay,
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
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                if (invoice.containsKey('previous_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Text(
                    "Previous Balance: ${invoice['previous_balance']}",
                    style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                if (InvoiceTemplateConfig.showProductDiscount)
                  pw.Text(
                    "$discountLabel: ${totalDiscount.toStringAsFixed(2)}",
                    style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.blue800,
                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Text(
                    InvoiceTemplateConfig.showProductDiscount
                        ? "Total - Discount: ${invoice['total']}"
                        : "Total: ${invoice['total']}",
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 16,
                      color: PdfColors.white,
                    ),
                  ),
                ),
                if ((double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) > 0)
                  pw.Text(
                    "Returned: ${invoice['returned_amount']}",
                    style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                if (invoice.containsKey('received'))
                  pw.Text(
                    "Received: ${invoice['received']}",
                    style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
                  ),
                if (invoice.containsKey('current_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Text(
                    "Remaining: ${invoice['current_balance']}",
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 13,
                    ),
                  )
                else if (((invoice['total'] as num?)?.toDouble() ?? 0.0) -
                        (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) -
                        (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0) >
                    0.01)
                  pw.Text(
                    "Balance Due: ${(((invoice['total'] as num?)?.toDouble() ?? 0.0) - (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) - (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0)).toStringAsFixed(2)}",
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
              ],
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
    final salesman = await _getSalesman(invoice);
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;

    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

    pdf.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font, fontFallback: _fallbackList),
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
                  if (phone.isNotEmpty || address.isNotEmpty)
                    pw.SizedBox(height: 4),
                  if (phone.isNotEmpty)
                    pw.Text(
                      "T: $phone",
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  if (address.isNotEmpty)
                    pw.Text(
                      address,
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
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
                  pw.Text(
                    "No: $invoiceNumber",
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.Text(
                    "Date: $date",
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey700,
                    ),
                  ),
                  if (InvoiceTemplateConfig.showSalesmanInInvoice)
                    pw.Text(
                      "Salesman: $salesman",
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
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
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                  if (party['father_name'] != null &&
                      party['father_name'].toString().isNotEmpty)
                    pw.Text(
                      "S/O: ${party['father_name']}",
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  if (party['cnic'] != null &&
                      party['cnic'].toString().isNotEmpty)
                    pw.Text(
                      "CNIC: ${party['cnic']}",
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  if (party['phone'] != null &&
                      party['phone'].toString().isNotEmpty)
                    pw.Text(
                      "Phone: ${party['phone']}",
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  if (party['address'] != null &&
                      party['address'].toString().isNotEmpty)
                    pw.Text(
                      "Address: ${party['address']}",
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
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

              final prodName = item['product_name']?.toString() ?? '';
              final attrs = _getItemAttributesDisplay(item);
              final prodDisplay = attrs.isNotEmpty ? '$prodName\n$attrs' : prodName;

              return [
                prodDisplay,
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
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                if (invoice.containsKey('previous_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "PREV BALANCE:  ",
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        "${invoice['previous_balance']}",
                        style: pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                if (InvoiceTemplateConfig.showProductDiscount)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "${discountLabel.toUpperCase()}:  ",
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        totalDiscount.toStringAsFixed(2),
                        style: pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                if (InvoiceTemplateConfig.showProductDiscount)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "TOTAL - DISCOUNT:  ",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.normal,
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        "${invoice['total']}",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                if ((double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) > 0)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "RETURNED:  ",
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        "${invoice['returned_amount']}",
                        style: pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                if (invoice.containsKey('received'))
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "RECEIVED:  ",
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        "${invoice['received']}",
                        style: pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                if (invoice.containsKey('current_balance') &&
                    InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "REMAINING:  ",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        "${invoice['current_balance']}",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  )
                else if (((invoice['total'] as num?)?.toDouble() ?? 0.0) -
                        (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) -
                        (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0) >
                    0.01)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    children: [
                      pw.Text(
                        "BALANCE DUE:  ",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        (((invoice['total'] as num?)?.toDouble() ?? 0.0) -
                                (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) -
                                (double.tryParse((invoice['received'] ?? '0').toString()) ?? 0.0))
                            .toStringAsFixed(2),
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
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
    pw.Font boldFont = font;
    try {
      boldFont = await PdfGoogleFonts.robotoBold();
    } catch (_) {
      boldFont = font;
    }

    pw.Font? urduFont;
    try {
      urduFont = pw.Font.ttf(
        await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
      );
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
      } catch (_) {}
    }
    final fallbackList = urduFont != null ? [urduFont] : <pw.Font>[];

    pw.Widget uText(
      String text, {
      pw.TextStyle? style,
      pw.TextAlign? textAlign,
    }) {
      final resolvedUrdu = urduFont ?? font;
      return pw.Text(
        UrduReshaper.reshape(text),
        textDirection: pw.TextDirection.rtl,
        textAlign: textAlign,
        style: style != null
            ? style.copyWith(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontItalic: resolvedUrdu,
                fontBoldItalic: resolvedUrdu,
                fontFallback: fallbackList,
              )
            : pw.TextStyle(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontItalic: resolvedUrdu,
                fontBoldItalic: resolvedUrdu,
                fontFallback: fallbackList,
              ),
      );
    }

    pw.Widget smartText(
      String text, {
      pw.TextStyle? style,
      pw.TextAlign? textAlign,
    }) {
      final hasUrdu = RegExp(
              r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]')
          .hasMatch(text);
      if (hasUrdu) {
        return uText(text, style: style, textAlign: textAlign);
      }
      return pw.Text(
        text,
        textAlign: textAlign,
        style: style != null
            ? style.copyWith(fontFallback: fallbackList)
            : pw.TextStyle(font: font, fontFallback: fallbackList),
      );
    }

    final currencyFmt = NumberFormat('#,##0.00', 'en_US');

    final rawDateStr = (payment['payment_date'] ??
            payment['created_at'] ??
            DateTime.now().toIso8601String())
        .toString();
    final parsedDate = DateTime.tryParse(rawDateStr)?.toLocal() ?? DateTime.now();
    final dateFull = DateFormat('dd MMM yyyy hh:mm a').format(parsedDate);
    final dateShort = DateFormat('dd-MM-yyyy').format(parsedDate);

    final businessId = payment['business_id'] ??
        party['business_id'] ??
        await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);
    final String template =
        settings?['invoice_template']?.toString() ?? 'Default';

    final String businessName =
        business?['name']?.toString() ?? 'Business Name';
    final String phone =
        (settings?['phone']?.toString().trim().isNotEmpty == true)
            ? settings!['phone'].toString().trim()
            : (business?['phone']?.toString().trim() ?? '');
    final String address =
        (settings?['address']?.toString().trim().isNotEmpty == true)
            ? settings!['address'].toString().trim()
            : (business?['address']?.toString().trim() ?? '');
    final String footer = settings?['invoice_footer']?.toString().trim() ?? '';
    final String prefix = settings?['invoice_prefix']?.toString().trim() ?? '';

    final bool isCustomer =
        (party['type']?.toString().toLowerCase() ?? 'customer') == 'customer';
    final String cashDir = (payment['cash_type'] ??
            payment['type'] ??
            (isCustomer ? 'in' : 'out'))
        .toString()
        .toLowerCase();
    final bool isCashIn = cashDir == 'in';

    final double paidAmount = (payment['cash_amount'] as num?)?.toDouble() ??
        (payment['total'] as num?)?.toDouble() ??
        (payment['amount'] as num?)?.toDouble() ??
        double.tryParse((payment['cash_amount'] ??
                    payment['total'] ??
                    payment['amount'] ??
                    '0')
                .toString()) ??
        0.0;

    final String payModeRaw =
        (payment['payment_type']?.toString().toLowerCase() ?? 'cash');
    final bool isBank = payModeRaw == 'bank';
    final String modeLabel = isBank ? 'BANK' : 'CASH';
    final String bankName = payment['bank_name']?.toString().trim() ?? '';
    final String accountNo = payment['account']?.toString().trim() ?? '';
    final String txRef = payment['transaction_ref']?.toString().trim() ?? '';
    final String noteStr = payment['note']?.toString().trim() ?? '';

    final String voucherId = payment['voucher_id']?.toString().trim() ?? '';
    final dynamic rawEntryId =
        payment['cash_entry_id'] ?? payment['id'] ?? payment['transaction_id'];
    String receiptNo;
    if (voucherId.isNotEmpty) {
      final parts = voucherId.split('-');
      final shortCode = parts.length >= 2 && parts[1].length > 6
          ? parts[1].substring(parts[1].length - 6)
          : voucherId;
      receiptNo = '${prefix}RCP-$shortCode';
    } else if (rawEntryId != null) {
      receiptNo = '${prefix}RCP-$rawEntryId';
    } else {
      receiptNo = '${prefix}RCP-${parsedDate.millisecondsSinceEpoch % 1000000}';
    }

    // Resolve Previous Balance & Remaining Balance accurately from ledger if not pre-supplied
    double? prevBalance = (payment['previous_balance'] as num?)?.toDouble();
    double? remBalance = (payment['current_balance'] as num?)?.toDouble();

    if ((prevBalance == null || remBalance == null) && party['id'] != null) {
      try {
        final statement =
            await TransactionDao.buildFullPartyStatement(party: party);
        final allPayments =
            List<Map<String, dynamic>>.from(statement['payments'] as List);
        Map<String, dynamic>? matched;
        for (final p in allPayments) {
          if (voucherId.isNotEmpty &&
              p['voucher_id']?.toString() == voucherId) {
            matched = p;
            break;
          }
          if (rawEntryId != null &&
              p['cash_entry_id'] != null &&
              p['cash_entry_id'].toString() == rawEntryId.toString()) {
            matched = p;
            break;
          }
        }
        matched ??= allPayments.cast<Map<String, dynamic>?>().firstWhere(
          (p) {
            if (p == null) return false;
            final pAmt = (p['total'] as num?)?.toDouble() ?? 0.0;
            final pDt =
                (p['payment_date'] ?? p['created_at'] ?? '').toString();
            return (pAmt - paidAmount).abs() < 0.01 &&
                pDt.split('T').first == rawDateStr.split('T').first;
          },
          orElse: () => null,
        );
        if (matched != null) {
          prevBalance = (matched['previous_balance'] as num?)?.toDouble();
          remBalance = (matched['current_balance'] as num?)?.toDouble();
        }
      } catch (_) {}
    }

    if (remBalance == null && party['id'] != null) {
      try {
        final int pid = party['id'] is int
            ? party['id'] as int
            : int.tryParse(party['id'].toString()) ?? 0;
        if (pid > 0) {
          final currentBal = await PartyDao.reconcileBalance(pid);
          remBalance = currentBal;
          final bool reducesBal =
              (isCustomer && isCashIn) || (!isCustomer && !isCashIn);
          prevBalance ??=
              reducesBal ? (currentBal + paidAmount) : (currentBal - paidAmount);
        }
      } catch (_) {}
    }

    // Build settled bills / line items for the payment table
    final List<Map<String, dynamic>> settlementItems =
        (payment['settlement_items'] is List &&
                (payment['settlement_items'] as List).isNotEmpty)
            ? List<Map<String, dynamic>>.from(
                payment['settlement_items'] as List,
              )
            : const [];

    final String billRefDisplay;
    if (settlementItems.isNotEmpty) {
      final bNums = settlementItems
          .map((it) => it['bill_no']?.toString().trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      if (bNums.length == 1) {
        billRefDisplay = bNums.first == 'Advance / Excess'
            ? 'Advance'
            : (bNums.first.startsWith('Bill') || bNums.first.startsWith('#')
                ? bNums.first
                : 'Bill #${bNums.first}');
      } else {
        billRefDisplay = bNums
            .map((b) => b == 'Advance / Excess' ? 'Adv' : '#$b')
            .join(', ');
      }
    } else {
      final rawB = payment['bill_no']?.toString().trim() ?? '';
      billRefDisplay = (rawB.isNotEmpty && rawB != '-')
          ? (rawB.startsWith('Bill') || rawB.startsWith('Bills') || rawB.startsWith('#')
              ? rawB
              : 'Bill #$rawB')
          : 'On Account';
    }

    final String modeWithBank = isBank
        ? [
            bankName.isNotEmpty ? 'Bank: $bankName' : 'Bank Transfer',
            if (accountNo.isNotEmpty) 'Acc: $accountNo',
            if (txRef.isNotEmpty) 'Ref: $txRef',
          ].join(' | ')
        : 'Cash';

    final List<List<String>> slipRows = [];
    if (settlementItems.isNotEmpty) {
      for (int idx = 0; idx < settlementItems.length; idx++) {
        final it = settlementItems[idx];
        final String bNo = it['bill_no']?.toString().trim() ?? '-';
        final double bTotal = (it['bill_total'] as num?)?.toDouble() ?? 0.0;
        final double pAmt = (it['paid_amount'] as num?)?.toDouble() ?? 0.0;
        final String bDate =
            (it['bill_date']?.toString().split('T').first ?? '');
        final String desc = bNo == 'Advance / Excess'
            ? 'Advance / On Account Payment'
            : '${isCustomer ? "Payment against Invoice" : "Payment against Purchase Bill"} #$bNo${bDate.isNotEmpty ? " ($bDate)" : ""}';
        slipRows.add([
          '${idx + 1}',
          desc,
          modeWithBank,
          bTotal > 0.009 ? 'Rs ${currencyFmt.format(bTotal)}' : '-',
          'Rs ${currencyFmt.format(pAmt)}',
        ]);
      }
    } else {
      final double bTotal =
          (payment['bill_total'] as num?)?.toDouble() ?? 0.0;
      final String desc = billRefDisplay == 'On Account'
          ? '${isCashIn ? "Payment Received" : "Payment Paid"} on Account'
          : '${isCashIn ? "Payment Received" : "Payment Paid"} against $billRefDisplay';
      slipRows.add([
        '1',
        desc,
        modeWithBank,
        bTotal > 0.009 ? 'Rs ${currencyFmt.format(bTotal)}' : '-',
        'Rs ${currencyFmt.format(paidAmount)}',
      ]);
    }

    final String partyName = party['name']?.toString() ?? '-';
    final String partyPhone = party['phone']?.toString().trim() ?? '';
    final String partyAddress = party['address']?.toString().trim() ?? '';
    final String partyFather = party['father_name']?.toString().trim() ?? '';
    final String partyCnic = party['cnic']?.toString().trim() ?? '';
    final String actionLabel = isCashIn ? 'Received' : 'Paid';
    final String slipTitle =
        isCashIn ? 'PAYMENT RECEIPT' : 'PAYMENT VOUCHER / SLIP';

    // -------------------------------------------------------------------------
    // 1. THERMAL 80MM TEMPLATE
    // -------------------------------------------------------------------------
    if (template == 'Thermal 80mm') {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80.copyWith(
            marginTop: 10,
            marginBottom: 10,
            marginLeft: 10,
            marginRight: 10,
          ),
          theme: pw.ThemeData.withFont(
            base: font,
            bold: boldFont,
            fontFallback: fallbackList,
          ),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  businessName.toUpperCase(),
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: boldFont,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              if (address.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    address,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ),
              if (phone.isNotEmpty)
                pw.Center(
                  child: pw.Text(
                    'Tel: $phone',
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              pw.Center(
                child: pw.Text(
                  slipTitle,
                  style: pw.TextStyle(
                    font: boldFont,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text('Receipt #: $receiptNo', style: const pw.TextStyle(fontSize: 8)),
              pw.Text('Date: $dateFull', style: const pw.TextStyle(fontSize: 8)),
              smartText(
                '${isCustomer ? "Customer" : "Supplier"}: $partyName',
                style: pw.TextStyle(
                  font: boldFont,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8.5,
                ),
              ),
              if (partyPhone.isNotEmpty)
                pw.Text('Phone: $partyPhone', style: const pw.TextStyle(fontSize: 8)),
              pw.Text('Mode: $modeWithBank', style: const pw.TextStyle(fontSize: 8)),
              pw.Text('Ref Bill: $billRefDisplay', style: const pw.TextStyle(fontSize: 8)),
              if (noteStr.isNotEmpty)
                pw.Text('Note: $noteStr', style: const pw.TextStyle(fontSize: 8)),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              ...slipRows.map(
                (r) => pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Expanded(
                        child: pw.Text(r[1], style: const pw.TextStyle(fontSize: 8)),
                      ),
                      pw.SizedBox(width: 6),
                      pw.Text(
                        r[4],
                        style: pw.TextStyle(
                          font: boldFont,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              if (prevBalance != null)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Previous Balance:', style: const pw.TextStyle(fontSize: 8.5)),
                    pw.Text('Rs ${currencyFmt.format(prevBalance)}', style: const pw.TextStyle(fontSize: 8.5)),
                  ],
                ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '$actionLabel Amount:',
                    style: pw.TextStyle(
                      font: boldFont,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                  pw.Text(
                    'Rs ${currencyFmt.format(paidAmount)}',
                    style: pw.TextStyle(
                      font: boldFont,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
              if (remBalance != null)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Remaining Balance:',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                    pw.Text(
                      'Rs ${currencyFmt.format(remBalance)}',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                  ],
                ),
              if (footer.isNotEmpty) ...[
                pw.SizedBox(height: 8),
                pw.Center(
                  child: pw.Text(
                    footer,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 7.5),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

      await _handleOutput(
        pdf,
        share,
        'Payment_Slip_$receiptNo',
        context: (context != null && context.mounted) ? context : null,
      );
      return;
    }

    // -------------------------------------------------------------------------
    // 2. KHANBAZ TEMPLATE (Matches generateKhanbazInvoicePdf exact styling)
    // -------------------------------------------------------------------------
    if (template == 'Khanbaz' && InvoiceTemplateConfig.showKhanbazTemplate) {
      final kAddress = address.isNotEmpty
          ? address
          : 'Miranshah Road Near Brage Petrol Pump';
      final kPhone = phone.isNotEmpty ? phone : '03340560088';

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(16),
          theme: pw.ThemeData.withFont(
            base: font,
            bold: boldFont,
            fontFallback: fallbackList,
          ),
          build: (_) => [
            pw.Center(
              child: pw.Text(
                isCashIn ? 'Payment Receipt' : 'Payment Slip',
                style: pw.TextStyle(
                  font: boldFont,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessName.toUpperCase(),
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(kAddress, style: const pw.TextStyle(fontSize: 8.5)),
                    pw.Text(
                      'Phone no.: $kPhone',
                      style: const pw.TextStyle(fontSize: 8.5),
                    ),
                  ],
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
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(
                                  right: pw.BorderSide(),
                                  bottom: pw.BorderSide(),
                                ),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('Receipt No.', style: const pw.TextStyle(fontSize: 8.5)),
                                  pw.Text(
                                    receiptNo,
                                    style: pw.TextStyle(
                                      font: boldFont,
                                      fontWeight: pw.FontWeight.bold,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(bottom: pw.BorderSide()),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('Date', style: const pw.TextStyle(fontSize: 8.5)),
                                  pw.Text(
                                    dateShort,
                                    style: pw.TextStyle(
                                      font: boldFont,
                                      fontWeight: pw.FontWeight.bold,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(right: pw.BorderSide()),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('Payment Mode', style: const pw.TextStyle(fontSize: 7.5)),
                                  pw.Text(modeLabel, style: const pw.TextStyle(fontSize: 9)),
                                ],
                              ),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text('Bill Reference', style: const pw.TextStyle(fontSize: 7.5)),
                                  pw.Text(billRefDisplay, style: const pw.TextStyle(fontSize: 9)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      isCashIn ? 'Received From' : 'Paid To',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.SizedBox(height: 2),
                    smartText(
                      RegExp(r'[\u0600-\u06FF]').hasMatch(partyName)
                          ? partyName
                          : partyName.toUpperCase(),
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10.5,
                      ),
                    ),
                    if (partyFather.isNotEmpty)
                      smartText('S/O: $partyFather', style: const pw.TextStyle(fontSize: 8)),
                    if (partyCnic.isNotEmpty)
                      pw.Text('CNIC: $partyCnic', style: const pw.TextStyle(fontSize: 8)),
                    if (partyAddress.isNotEmpty)
                      smartText('Address: $partyAddress', style: const pw.TextStyle(fontSize: 8)),
                  ],
                ),
                if (partyPhone.isNotEmpty)
                  pw.Text('Contact No. : $partyPhone', style: const pw.TextStyle(fontSize: 8)),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(width: 0.5),
              columnWidths: const {
                0: pw.FixedColumnWidth(26),
                1: pw.FlexColumnWidth(3.6),
                2: pw.FlexColumnWidth(2.4),
                3: pw.FixedColumnWidth(82),
                4: pw.FixedColumnWidth(90),
              },
              headerStyle: pw.TextStyle(
                font: boldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.5,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding:
                  const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 5),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              cellAlignments: const {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              },
              headers: [
                '#',
                'Description / Bill Details',
                'Payment Mode / Ref',
                'Bill Total',
                '$actionLabel Amount',
              ],
              data: slipRows,
            ),
            pw.SizedBox(height: 12),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 3,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Payment Details',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        '$actionLabel Amount: Rs ${currencyFmt.format(paidAmount)} only',
                        style: pw.TextStyle(
                          font: boldFont,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8.5,
                        ),
                      ),
                      if (isBank) ...[
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Bank: ${bankName.isNotEmpty ? bankName : "-"}   |   Acc: ${accountNo.isNotEmpty ? accountNo : "-"}   |   Ref: ${txRef.isNotEmpty ? txRef : "-"}',
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                      ],
                      if (noteStr.isNotEmpty) ...[
                        pw.SizedBox(height: 4),
                        pw.Text('Note: $noteStr', style: const pw.TextStyle(fontSize: 8)),
                      ],
                    ],
                  ),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    decoration:
                        pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(4),
                          decoration: const pw.BoxDecoration(
                            border:
                                pw.Border(bottom: pw.BorderSide(width: 0.5)),
                            color: PdfColors.grey200,
                          ),
                          width: double.infinity,
                          child: pw.Text(
                            'Account Summary',
                            style: pw.TextStyle(
                              font: boldFont,
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 9.5,
                            ),
                          ),
                        ),
                        if (prevBalance != null)
                          _buildKhanbazSummaryRow('Previous Balance', prevBalance),
                        _buildKhanbazSummaryRow('$actionLabel Amount', paidAmount),
                        if (remBalance != null)
                          _buildKhanbazSummaryRow('Remaining Balance', remBalance),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 36),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    pw.Container(width: 150, height: 0.5, color: PdfColors.black),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      partyName.toUpperCase(),
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                    pw.Text(
                      isCustomer ? 'Customer Signature' : 'Supplier Signature',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Container(width: 150, height: 0.5, color: PdfColors.black),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'For ${businessName.toUpperCase()}',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                    pw.Text(
                      'Authorized Signatory',
                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ],
            ),
            if (footer.isNotEmpty) ...[
              pw.SizedBox(height: 16),
              pw.Center(
                child: pw.Text(
                  footer,
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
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
        'Payment_Slip_$receiptNo',
        context: (context != null && context.mounted) ? context : null,
      );
      return;
    }

    // -------------------------------------------------------------------------
    // 3. MINIMAL TEMPLATE
    // -------------------------------------------------------------------------
    if (template == 'Minimal') {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          theme: pw.ThemeData.withFont(
            base: font,
            bold: boldFont,
            fontFallback: fallbackList,
          ),
          build: (_) => [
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
                        font: boldFont,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (phone.isNotEmpty)
                      pw.Text('T: $phone',
                          style: const pw.TextStyle(
                              fontSize: 8.5, color: PdfColors.grey700)),
                    if (address.isNotEmpty)
                      pw.Text(address,
                          style: const pw.TextStyle(
                              fontSize: 8.5, color: PdfColors.grey700)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      slipTitle,
                      style: const pw.TextStyle(
                        fontSize: 15,
                        color: PdfColors.grey600,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text('No: $receiptNo',
                        style: const pw.TextStyle(
                            fontSize: 8.5, color: PdfColors.grey700)),
                    pw.Text('Date: $dateFull',
                        style: const pw.TextStyle(
                            fontSize: 8.5, color: PdfColors.grey700)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Divider(thickness: 0.5, color: PdfColors.grey400),
            pw.SizedBox(height: 12),
            smartText(
              '${isCashIn ? "RECEIVED FROM" : "PAID TO"}: $partyName',
              style: pw.TextStyle(
                font: boldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 11,
              ),
            ),
            if (partyPhone.isNotEmpty)
              pw.Text('Phone: $partyPhone',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey700)),
            if (partyAddress.isNotEmpty)
              smartText('Address: $partyAddress',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey700)),
            pw.SizedBox(height: 18),
            pw.TableHelper.fromTextArray(
              border: const pw.TableBorder(
                bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.5),
                horizontalInside:
                    pw.BorderSide(color: PdfColors.grey300, width: 0.4),
              ),
              headerDecoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.black, width: 0.8),
                ),
              ),
              headerStyle: pw.TextStyle(
                font: boldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: [
                '#',
                'Description',
                'Mode / Reference',
                'Bill Total',
                '$actionLabel Amount',
              ],
              data: slipRows,
            ),
            if (noteStr.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('Note: $noteStr',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey800)),
            ],
            pw.SizedBox(height: 18),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.SizedBox(
                width: 220,
                child: pw.Column(
                  children: [
                    if (prevBalance != null)
                      _statementSummaryRow(
                        label: 'Previous Balance:',
                        value: 'Rs ${currencyFmt.format(prevBalance)}',
                        boldFont: boldFont,
                      ),
                    _statementSummaryRow(
                      label: '$actionLabel Amount:',
                      value: 'Rs ${currencyFmt.format(paidAmount)}',
                      boldFont: boldFont,
                      isBold: true,
                    ),
                    if (remBalance != null)
                      _statementSummaryRow(
                        label: 'Remaining Balance:',
                        value: 'Rs ${currencyFmt.format(remBalance)}',
                        boldFont: boldFont,
                      ),
                  ],
                ),
              ),
            ),
            if (footer.isNotEmpty) ...[
              pw.SizedBox(height: 30),
              pw.Center(
                child: pw.Text(
                  footer,
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey600),
                ),
              ),
            ],
          ],
        ),
      );

      await _handleOutput(
        pdf,
        share,
        'Payment_Slip_$receiptNo',
        context: (context != null && context.mounted) ? context : null,
      );
      return;
    }

    // -------------------------------------------------------------------------
    // 3B. RAZA AND AHMAD TRADERS TEMPLATE (Matches buildRazaInvoiceDocument)
    // -------------------------------------------------------------------------
    if ((template == 'Raza and Ahmad' ||
            template == 'Raza & Ahmad' ||
            template == 'Raza and Ahmad Traders' ||
            template == 'Raza & Ahmad Traders') &&
        InvoiceTemplateConfig.showRazaTemplate) {
      final razaFallback = fallbackList;

      final navy = PdfColor.fromHex('#1E3A8A');
      final darkNavy = PdfColor.fromHex('#0F172A');
      final borderBlue = PdfColor.fromHex('#2563EB');
      final lightNavyBg = PdfColor.fromHex('#F8FAFC');

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          theme: pw.ThemeData.withFont(
            base: font,
            bold: boldFont,
            fontFallback: razaFallback,
          ),
          build: (_) => [
            // ================= HEADER CONTAINER =================
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderBlue, width: 1.5),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: borderBlue, width: 1),
                            borderRadius: pw.BorderRadius.circular(4),
                            color: lightNavyBg,
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              uText(
                                'تھوک و پرچون ڈیلر',
                                style: pw.TextStyle(
                                  color: navy,
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.SizedBox(height: 2),
                              uText(
                                'چائے، چینی، گھی، آٹا، صابن',
                                style: pw.TextStyle(
                                  color: darkNavy,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            uText(
                              businessName,
                              style: pw.TextStyle(
                                color: navy,
                                fontSize: 28,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'RAZA & AHMAD TRADERS',
                              style: pw.TextStyle(
                                color: borderBlue,
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  pw.Divider(color: borderBlue, thickness: 1, height: 1),
                  pw.Table(
                    border: pw.TableBorder(
                      verticalInside:
                          pw.BorderSide(color: borderBlue, width: 1),
                    ),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(1),
                      1: pw.FlexColumnWidth(1),
                    },
                    children: [
                      pw.TableRow(
                        children: [
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                uText(
                                  'شاپ نمبر 3 میریان گیٹ بنوں',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: navy,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Row(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  children: [
                                    pw.Column(
                                      crossAxisAlignment:
                                          pw.CrossAxisAlignment.end,
                                      children: [
                                        pw.Text('0334-0959652',
                                            style: const pw.TextStyle(
                                                fontSize: 7.8,
                                                color: PdfColors.grey900)),
                                        pw.Text('0334-0312301',
                                            style: const pw.TextStyle(
                                                fontSize: 7.8,
                                                color: PdfColors.grey900)),
                                      ],
                                    ),
                                    pw.SizedBox(width: 6),
                                    uText(
                                      'رضا A اینڈ تواب A:',
                                      style: const pw.TextStyle(
                                          fontSize: 8,
                                          color: PdfColors.grey900),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              children: [
                                uText(
                                  'شاپ نمبر 1 (مین برانچ) کوہاٹ روڈ بنوں',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: navy,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Table(
                                  tableWidth: pw.TableWidth.min,
                                  defaultVerticalAlignment:
                                      pw.TableCellVerticalAlignment.middle,
                                  columnWidths: const {
                                    0: pw.IntrinsicColumnWidth(),
                                    1: pw.FixedColumnWidth(6),
                                    2: pw.IntrinsicColumnWidth(),
                                  },
                                  children: [
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0332-0959652',
                                            style: const pw.TextStyle(
                                                fontSize: 7.8,
                                                color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.Align(
                                          alignment: pw.Alignment.centerRight,
                                          child: uText('حکمت A:',
                                              style: const pw.TextStyle(
                                                  fontSize: 7.8,
                                                  color: PdfColors.grey900)),
                                        ),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0336-5311042',
                                            style: const pw.TextStyle(
                                                fontSize: 7.8,
                                                color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.Align(
                                          alignment: pw.Alignment.centerRight,
                                          child: uText('اینڈ صدام A:',
                                              style: const pw.TextStyle(
                                                  fontSize: 7.8,
                                                  color: PdfColors.grey900)),
                                        ),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0928-620010',
                                            style: const pw.TextStyle(
                                                fontSize: 7.8,
                                                color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.SizedBox(),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  pw.Divider(color: borderBlue, thickness: 1, height: 1),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Container(width: 30, height: 1.5, color: borderBlue),
                        pw.SizedBox(width: 6),
                        uText(
                          'ہمارے ہاں چائے، چینی، آٹا، گھی، اور صابن تھوک و پرچون ریٹ پر دستیاب ہے',
                          style: pw.TextStyle(
                            color: navy,
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Container(width: 30, height: 1.5, color: borderBlue),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 12),

            // ================= TITLE + METADATA =================
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: pw.BoxDecoration(
                color: lightNavyBg,
                border: pw.Border.all(color: borderBlue, width: 1),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          isCashIn ? 'RECEIVED FROM:' : 'PAID TO:',
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8.5,
                            color: navy,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        smartText(
                          partyName,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 12,
                            color: darkNavy,
                          ),
                        ),
                        if (partyFather.isNotEmpty)
                          smartText('S/O: $partyFather',
                              style: const pw.TextStyle(fontSize: 8.5)),
                        if (partyCnic.isNotEmpty)
                          pw.Text('CNIC: $partyCnic',
                              style: const pw.TextStyle(fontSize: 8.5)),
                        if (partyPhone.isNotEmpty)
                          pw.Text('Phone: $partyPhone',
                              style: const pw.TextStyle(fontSize: 8.5)),
                        if (partyAddress.isNotEmpty)
                          smartText('Address: $partyAddress',
                              style: const pw.TextStyle(fontSize: 8.5)),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: pw.BoxDecoration(
                          color: navy,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Text(
                          slipTitle,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 11,
                            color: PdfColors.white,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text('Receipt #: $receiptNo',
                          style: pw.TextStyle(
                              font: boldFont,
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 9.5)),
                      pw.Text('Date: $dateFull',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('Payment Mode: $modeLabel',
                          style: const pw.TextStyle(fontSize: 9)),
                      pw.Text('Bill Reference: $billRefDisplay',
                          style: const pw.TextStyle(fontSize: 9)),
                      if (isBank) ...[
                        if (bankName.isNotEmpty)
                          pw.Text('Bank: $bankName',
                              style: const pw.TextStyle(fontSize: 8.5)),
                        if (accountNo.isNotEmpty)
                          pw.Text('Account: $accountNo',
                              style: const pw.TextStyle(fontSize: 8.5)),
                        if (txRef.isNotEmpty)
                          pw.Text('Transaction Ref: $txRef',
                              style: const pw.TextStyle(fontSize: 8.5)),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 14),

            // ================= PAYMENT TABLE =================
            pw.TableHelper.fromTextArray(
              headers: [
                '#',
                'Description / Settled Bill',
                'Mode / Reference',
                'Bill Total',
                '$actionLabel Amount',
              ],
              data: slipRows,
              headerStyle: pw.TextStyle(
                font: boldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: navy),
              border: pw.TableBorder.all(color: borderBlue, width: 0.6),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding:
                  const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              columnWidths: const {
                0: pw.FixedColumnWidth(28),
                1: pw.FlexColumnWidth(3.4),
                2: pw.FlexColumnWidth(2.4),
                3: pw.FixedColumnWidth(85),
                4: pw.FixedColumnWidth(95),
              },
              cellAlignments: const {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              },
              headerAlignments: const {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerRight,
                4: pw.Alignment.centerRight,
              },
            ),

            if (noteStr.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              smartText('Note: $noteStr',
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey800)),
            ],

            pw.SizedBox(height: 16),

            // ================= SUMMARY BOX =================
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 240,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: lightNavyBg,
                  border: pw.Border.all(color: borderBlue, width: 1),
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Column(
                  children: [
                    if (prevBalance != null)
                      _statementSummaryRow(
                        label: 'Previous Balance:',
                        value: 'Rs ${currencyFmt.format(prevBalance)}',
                        boldFont: boldFont,
                      ),
                    _statementSummaryRow(
                      label: '$actionLabel Amount:',
                      value: 'Rs ${currencyFmt.format(paidAmount)}',
                      boldFont: boldFont,
                      isBold: true,
                    ),
                    if (remBalance != null)
                      _statementSummaryRow(
                        label: 'Remaining Balance:',
                        value: 'Rs ${currencyFmt.format(remBalance)}',
                        boldFont: boldFont,
                      ),
                  ],
                ),
              ),
            ),

            if (footer.isNotEmpty) ...[
              pw.SizedBox(height: 24),
              pw.Center(
                child: smartText(
                  footer,
                  style: const pw.TextStyle(
                      fontSize: 9, color: PdfColors.grey600),
                ),
              ),
            ],
          ],
        ),
      );

      await _handleOutput(
        pdf,
        share,
        'Raza_Ahmad_Payment_$receiptNo',
        context: (context != null && context.mounted) ? context : null,
      );
      return;
    }

    // -------------------------------------------------------------------------
    // 4. MODERN & CUSTOM BRANDED TEMPLATES + STANDARD DEFAULT
    // -------------------------------------------------------------------------
    PdfColor accentColor = PdfColors.blueGrey800;
    PdfColor tintBg = PdfColors.grey100;
    bool useBannerHeader = false;

    if (template == 'Modern') {
      accentColor = PdfColors.blue800;
      tintBg = PdfColors.blue50;
      useBannerHeader = true;
    } else if (template == 'Inam Khattak' ||
        template == 'Inam Khattak Iron Store') {
      accentColor = const PdfColor.fromInt(0xFF1A237E);
      tintBg = const PdfColor.fromInt(0xFFE8EAF6);
      useBannerHeader = true;
    } else if (template == 'Master Auto' ||
        template == 'Salman Mobile' ||
        template == 'Salman Mobile (Bannu Sale & Purchase)') {
      accentColor = PdfColors.indigo900;
      tintBg = PdfColors.indigo50;
      useBannerHeader = true;
    } else if (template == 'Sufyan and Brothers' ||
        template == 'Raza and Ahmad' ||
        template == 'Raza & Ahmad' ||
        template == 'Raza and Ahmad Traders' ||
        template == 'Raza & Ahmad Traders') {
      accentColor = PdfColors.teal900;
      tintBg = PdfColors.teal50;
      useBannerHeader = true;
    } else if (template == 'Hassan Enterprises' ||
        template == 'Najid Fancy Showroom' ||
        template == 'Najid Urdu') {
      accentColor = PdfColors.grey900;
      tintBg = PdfColors.grey100;
      useBannerHeader = false;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          fontFallback: fallbackList,
        ),
        build: (_) => [
          if (useBannerHeader)
            pw.Container(
              decoration: pw.BoxDecoration(
                color: accentColor,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        businessName,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      if (phone.isNotEmpty)
                        pw.Text(
                          'Phone: $phone',
                          style: const pw.TextStyle(
                              color: PdfColors.white, fontSize: 9.5),
                        ),
                      if (address.isNotEmpty)
                        pw.Text(
                          address,
                          style: const pw.TextStyle(
                              color: PdfColors.white, fontSize: 9.5),
                        ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        slipTitle,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Receipt #: $receiptNo',
                        style: const pw.TextStyle(
                            color: PdfColors.white, fontSize: 9.5),
                      ),
                      pw.Text(
                        'Date: $dateFull',
                        style: const pw.TextStyle(
                            color: PdfColors.white, fontSize: 9.5),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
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
                        font: boldFont,
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (phone.isNotEmpty)
                      pw.Text('Phone: $phone',
                          style: const pw.TextStyle(fontSize: 10)),
                    if (address.isNotEmpty)
                      pw.Text(address, style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      slipTitle,
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.Text('Receipt #: $receiptNo',
                        style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Date: $dateFull',
                        style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),

          pw.SizedBox(height: 18),

          // Party & Payment Info Card
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: tintBg,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        isCashIn ? 'RECEIVED FROM:' : 'PAID TO:',
                        style: pw.TextStyle(
                          font: boldFont,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      smartText(
                        partyName,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      if (partyFather.isNotEmpty)
                        smartText('S/O: $partyFather',
                            style: const pw.TextStyle(fontSize: 9)),
                      if (partyCnic.isNotEmpty)
                        pw.Text('CNIC: $partyCnic',
                            style: const pw.TextStyle(fontSize: 9)),
                      if (partyPhone.isNotEmpty)
                        pw.Text('Phone: $partyPhone',
                            style: const pw.TextStyle(fontSize: 9)),
                      if (partyAddress.isNotEmpty)
                        smartText('Address: $partyAddress',
                            style: const pw.TextStyle(fontSize: 9)),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Payment Mode: $modeLabel',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 9.5,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Bill Reference: $billRefDisplay',
                      style: const pw.TextStyle(fontSize: 9.5),
                    ),
                    if (isBank) ...[
                      if (bankName.isNotEmpty)
                        pw.Text('Bank: $bankName',
                            style: const pw.TextStyle(fontSize: 9)),
                      if (accountNo.isNotEmpty)
                        pw.Text('Account: $accountNo',
                            style: const pw.TextStyle(fontSize: 9)),
                      if (txRef.isNotEmpty)
                        pw.Text('Transaction Ref: $txRef',
                            style: const pw.TextStyle(fontSize: 9)),
                    ],
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          pw.TableHelper.fromTextArray(
            headers: [
              '#',
              'Description / Settled Bill',
              'Mode / Reference',
              'Bill Total',
              '$actionLabel Amount',
            ],
            data: slipRows,
            headerStyle: pw.TextStyle(
              font: boldFont,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: accentColor),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding:
                const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            columnWidths: const {
              0: pw.FixedColumnWidth(28),
              1: pw.FlexColumnWidth(3.4),
              2: pw.FlexColumnWidth(2.4),
              3: pw.FixedColumnWidth(85),
              4: pw.FixedColumnWidth(95),
            },
            cellAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
            headerAlignments: const {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
          ),

          if (noteStr.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              'Note: $noteStr',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
            ),
          ],

          pw.SizedBox(height: 16),

          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Container(
              width: 250,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: tintBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: PdfColors.grey400, width: 0.7),
              ),
              child: pw.Column(
                children: [
                  if (prevBalance != null)
                    _statementSummaryRow(
                      label: 'Previous Balance:',
                      value: 'Rs ${currencyFmt.format(prevBalance)}',
                      boldFont: boldFont,
                    ),
                  _statementSummaryRow(
                    label: '$actionLabel Amount:',
                    value: 'Rs ${currencyFmt.format(paidAmount)}',
                    boldFont: boldFont,
                    isBold: true,
                    valueColor: PdfColors.green900,
                  ),
                  if (remBalance != null) ...[
                    pw.Divider(color: PdfColors.grey400, height: 8),
                    _statementSummaryRow(
                      label: 'Remaining Balance:',
                      value: 'Rs ${currencyFmt.format(remBalance)}',
                      boldFont: boldFont,
                      isBold: true,
                    ),
                  ],
                ],
              ),
            ),
          ),

          pw.SizedBox(height: 36),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                children: [
                  pw.Container(width: 150, height: 0.6, color: PdfColors.grey700),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    isCustomer ? 'Customer Signature' : 'Supplier Signature',
                    style: const pw.TextStyle(
                        fontSize: 8.5, color: PdfColors.grey700),
                  ),
                ],
              ),
              pw.Column(
                children: [
                  pw.Container(width: 150, height: 0.6, color: PdfColors.grey700),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Authorized Signature',
                    style: const pw.TextStyle(
                        fontSize: 8.5, color: PdfColors.grey700),
                  ),
                ],
              ),
            ],
          ),

          if (footer.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Center(
              child: pw.Text(
                footer,
                style: const pw.TextStyle(
                  fontSize: 10,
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
      'Payment_Slip_$receiptNo',
      context: (context != null && context.mounted) ? context : null,
    );
  }

  static String _truncatePdfCellLines(String text, {int maxLines = 10}) {
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.length <= maxLines) return lines.join('\n');
    final head = lines.take(maxLines).toList();
    final remaining = lines.length - maxLines;
    head.add('+ $remaining more line${remaining == 1 ? '' : 's'}');
    return head.join('\n');
  }

  static pw.Widget _statementSummaryRow({
    required String label,
    required String value,
    required pw.Font boldFont,
    bool isBold = false,
    PdfColor? valueColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: isBold ? 9.5 : 8.5,
              font: isBold ? boldFont : null,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isBold ? PdfColors.black : PdfColors.grey800,
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: isBold ? 10 : 8.5,
              font: isBold ? boldFont : null,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: valueColor ?? PdfColors.black,
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> generateFullStatementPdf({
    required Map<String, dynamic> party,
    List<Map<String, dynamic>>? invoices,
    List<Map<String, dynamic>>? payments,
    double? totalDebit,
    double? totalCredit,
    double openingBalance = 0.0,
    Map<String, dynamic>? statementData,
    DateTime? startDate,
    DateTime? endDate,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );
    pw.Font boldFont = font;
    try {
      boldFont = await PdfGoogleFonts.robotoBold();
    } catch (_) {
      boldFont = font;
    }

    pw.Font? urduFallback;
    try {
      urduFallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final fallbackList =
        urduFallback != null ? [urduFallback] : <pw.Font>[];

    final currencyFmt = NumberFormat('#,##0.00', 'en_US');
    final printTimeStr = DateFormat('hh:mm a').format(DateTime.now());
    final printDateStr = DateFormat('dd-MM-yyyy').format(DateTime.now());
    final dateFmt = DateFormat('dd-MM-yyyy');

    // Always resolve full, chronological balance-detail data when party['id'] is available
    Map<String, dynamic>? resolvedData = statementData;
    if (resolvedData == null && party['id'] != null) {
      resolvedData = await TransactionDao.buildFullPartyStatement(
        party: party,
        startDate: startDate,
        endDate: endDate,
      );
    }

    final bool isCustomer =
        (party['type']?.toString().toLowerCase() ?? 'customer') == 'customer';

    final List<List<String>> tableRows = [];
    double effectiveOpening = openingBalance;
    double effectiveDebit = totalDebit ?? 0.0;
    double effectiveCredit = totalCredit ?? 0.0;
    double closingBalance = effectiveOpening + effectiveDebit - effectiveCredit;
    double primaryBillsTotal = 0.0;
    double returnsTotal = 0.0;
    double paymentsTotal = 0.0;
    double contraTotal = 0.0;
    double refundsTotal = 0.0;

    if (resolvedData != null) {
      effectiveOpening =
          (resolvedData['opening_balance'] as num?)?.toDouble() ?? 0.0;
      effectiveDebit =
          (resolvedData['total_debit'] as num?)?.toDouble() ?? 0.0;
      effectiveCredit =
          (resolvedData['total_credit'] as num?)?.toDouble() ?? 0.0;
      closingBalance =
          (resolvedData['closing_balance'] as num?)?.toDouble() ?? 0.0;
      primaryBillsTotal =
          (resolvedData['period_primary_bills'] as num?)?.toDouble() ?? 0.0;
      returnsTotal =
          (resolvedData['period_returns'] as num?)?.toDouble() ?? 0.0;
      paymentsTotal =
          (resolvedData['period_payments'] as num?)?.toDouble() ?? 0.0;
      contraTotal =
          (resolvedData['period_contra'] as num?)?.toDouble() ?? 0.0;
      refundsTotal =
          (resolvedData['period_refunds'] as num?)?.toDouble() ?? 0.0;

      final ledgerRows =
          List<Map<String, dynamic>>.from(resolvedData['ledger_rows'] as List);

      for (final row in ledgerRows) {
        final double dr = (row['debit'] as num?)?.toDouble() ?? 0.0;
        final double cr = (row['credit'] as num?)?.toDouble() ?? 0.0;
        final double signedAmt = (row['amount'] as num?)?.toDouble() ?? 0.0;
        final double runBal = (row['balance'] as num?)?.toDouble() ?? 0.0;
        final String rawDetails = row['details']?.toString() ?? '';

        tableRows.add([
          row['type_label']?.toString() ?? '',
          row['date_str']?.toString() ?? '',
          row['num_str']?.toString() ?? '-',
          _truncatePdfCellLines(rawDetails, maxLines: 10),
          dr > 0.0001 ? currencyFmt.format(dr) : '',
          cr > 0.0001 ? currencyFmt.format(cr) : '',
          currencyFmt.format(signedAmt),
          currencyFmt.format(runBal),
        ]);
      }
    } else {
      // Fallback if party has no DB id: merge & chronologically sort passed invoices + payments
      final List<Map<String, dynamic>> fallbackEntries = [];
      for (final inv in (invoices ?? const [])) {
        fallbackEntries.add({...inv, '_fb_kind': 'inv'});
      }
      for (final pay in (payments ?? const [])) {
        fallbackEntries.add({...pay, '_fb_kind': 'pay'});
      }
      fallbackEntries.sort((a, b) {
        final da = DateTime.tryParse(
                (a['payment_date'] ?? a['created_at'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final db = DateTime.tryParse(
                (b['payment_date'] ?? b['created_at'] ?? '').toString()) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return da.compareTo(db);
      });

      double runBal = effectiveOpening;
      effectiveDebit = 0.0;
      effectiveCredit = 0.0;

      if (effectiveOpening.abs() > 0.0001) {
        tableRows.add([
          'Opening Bal',
          '',
          '-',
          'Opening Balance brought forward',
          effectiveOpening > 0 ? currencyFmt.format(effectiveOpening) : '',
          effectiveOpening < 0
              ? currencyFmt.format(effectiveOpening.abs())
              : '',
          currencyFmt.format(effectiveOpening),
          currencyFmt.format(runBal),
        ]);
      }

      for (final e in fallbackEntries) {
        final rawDt = DateTime.tryParse(
            (e['payment_date'] ?? e['created_at'] ?? '').toString());
        final dStr = rawDt != null ? dateFmt.format(rawDt.toLocal()) : '';

        if (e['_fb_kind'] == 'inv') {
          final isRet = (e['is_return'] as num?)?.toInt() == 1 ||
              (e['bill_no']?.toString().startsWith('RET-') ?? false);
          final double val =
              ((e['total'] ?? e['bill_total'] ?? 0.0) as num).toDouble();
          final String bNo = e['bill_no']?.toString() ?? '-';
          if (isRet) {
            runBal -= val;
            effectiveCredit += val;
            returnsTotal += val;
            tableRows.add([
              isCustomer ? 'Sale Return' : 'Purchase Ret',
              dStr,
              bNo,
              'Return #$bNo',
              '',
              currencyFmt.format(val),
              currencyFmt.format(-val),
              currencyFmt.format(runBal),
            ]);
          } else {
            runBal += val;
            effectiveDebit += val;
            primaryBillsTotal += val;
            tableRows.add([
              isCustomer ? 'Invoice' : 'Purchase',
              dStr,
              bNo,
              '${isCustomer ? "Sale Invoice" : "Purchase Bill"} #$bNo',
              currencyFmt.format(val),
              '',
              currencyFmt.format(val),
              currencyFmt.format(runBal),
            ]);
          }
        } else {
          final double val =
              ((e['total'] ?? e['cash_amount'] ?? e['amount'] ?? 0.0) as num)
                  .toDouble();
          final String bNo = e['bill_no']?.toString() ?? '-';
          runBal -= val;
          effectiveCredit += val;
          paymentsTotal += val;
          tableRows.add([
            'Payment',
            dStr,
            bNo,
            bNo != '-' ? 'Payment against $bNo' : 'Payment',
            '',
            currencyFmt.format(val),
            currencyFmt.format(-val),
            currencyFmt.format(runBal),
          ]);
        }
      }
      closingBalance = runBal;
    }

    final businessId =
        party['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);

    final String businessName = business?['name']?.toString() ?? 'Business Name';
    final String phone = settings?['phone']?.toString() ?? '';
    final String address = settings?['address']?.toString() ?? '';
    final String footer = settings?['invoice_footer']?.toString() ?? '';

    final String partyName = party['name']?.toString() ?? 'N/A';
    final String partyPhone = party['phone']?.toString().trim() ?? '';
    final String partyAddress = party['address']?.toString().trim() ?? '';

    final String reportTitle =
        isCustomer ? 'Customer Balance Detail' : 'Supplier Balance Detail';
    final String periodSubtitle = (startDate != null || endDate != null)
        ? '${startDate != null ? dateFmt.format(startDate) : "Beginning"} to ${endDate != null ? dateFmt.format(endDate) : "Present"}'
        : 'All Transactions';

    final double displayDebitTotal =
        effectiveDebit + (effectiveOpening > 0 ? effectiveOpening : 0.0);
    final double displayCreditTotal =
        effectiveCredit + (effectiveOpening < 0 ? effectiveOpening.abs() : 0.0);

    String closingStatusLabel;
    PdfColor closingColor = PdfColors.black;
    if (closingBalance.abs() < 0.005) {
      closingStatusLabel = 'Closing Balance (Settled)';
      closingColor = PdfColors.grey800;
    } else if (isCustomer) {
      if (closingBalance > 0) {
        closingStatusLabel = 'Closing Receivable Balance';
        closingColor = PdfColors.red900;
      } else {
        closingStatusLabel = 'Advance Credit (Payable to Customer)';
        closingColor = PdfColors.green800;
      }
    } else {
      if (closingBalance > 0) {
        closingStatusLabel = 'Closing Payable Balance';
        closingColor = PdfColors.red900;
      } else {
        closingStatusLabel = 'Advance Paid (Receivable from Supplier)';
        closingColor = PdfColors.green800;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          fontFallback: fallbackList,
        ),
        header: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Top-left print timestamp (QuickBooks style)
                  pw.SizedBox(
                    width: 110,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          printTimeStr,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          printDateStr,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8,
                          ),
                        ),
                        if (phone.isNotEmpty) ...[
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'Tel: $phone',
                            style: const pw.TextStyle(
                              fontSize: 7.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Center Title Block
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Text(
                          businessName,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        if (address.isNotEmpty)
                          pw.Text(
                            address,
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(
                              fontSize: 7.5,
                              color: PdfColors.grey700,
                            ),
                          ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          reportTitle,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '${isCustomer ? "Customer" : "Supplier"}: $partyName${partyPhone.isNotEmpty ? "  •  $partyPhone" : ""}',
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9.5,
                            color: PdfColors.blueGrey900,
                          ),
                        ),
                        if (partyAddress.isNotEmpty && ctx.pageNumber == 1)
                          pw.Text(
                            partyAddress,
                            textAlign: pw.TextAlign.center,
                            style: const pw.TextStyle(
                              fontSize: 8,
                              color: PdfColors.grey700,
                            ),
                          ),
                        pw.SizedBox(height: 1),
                        pw.Text(
                          periodSubtitle,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Top-right balance summary pill
                  pw.SizedBox(
                    width: 110,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          isCustomer ? 'CUSTOMER LEDGER' : 'SUPPLIER LEDGER',
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 7.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Balance: ${currencyFmt.format(closingBalance)}',
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            font: boldFont,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8.5,
                            color: closingColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(height: 1.5, color: PdfColors.black),
              pw.SizedBox(height: 6),
            ],
          );
        },
        footer: (pw.Context ctx) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    footer,
                    style: const pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey700,
                    ),
                    maxLines: 1,
                  ),
                ),
                pw.Text(
                  'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: pw.TextStyle(
                    font: boldFont,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8.5,
                  ),
                ),
              ],
            ),
          );
        },
        build: (pw.Context ctx) => [
          if (tableRows.isEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 28),
              child: pw.Center(
                child: pw.Text(
                  'No transactions recorded for this period.',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey700,
                  ),
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'Type',
                'Date',
                'Num',
                'Details',
                'Debit',
                'Credit',
                'Amount',
                'Balance',
              ],
              data: tableRows,
              border: const pw.TableBorder(
                top: pw.BorderSide.none,
                bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                horizontalInside:
                    pw.BorderSide(color: PdfColors.grey300, width: 0.4),
                verticalInside: pw.BorderSide.none,
              ),
              headerDecoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.black, width: 1),
                ),
              ),
              oddRowDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFF9FAFB),
              ),
              headerStyle: pw.TextStyle(
                font: boldFont,
                fontWeight: pw.FontWeight.bold,
                fontSize: 8.2,
                color: PdfColors.black,
              ),
              cellStyle: const pw.TextStyle(
                fontSize: 7.8,
                color: PdfColors.black,
              ),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 3.5,
                vertical: 3.5,
              ),
              headerPadding: const pw.EdgeInsets.symmetric(
                horizontal: 3.5,
                vertical: 4.5,
              ),
              columnWidths: const {
                0: pw.FixedColumnWidth(50),
                1: pw.FixedColumnWidth(50),
                2: pw.FixedColumnWidth(46),
                3: pw.FlexColumnWidth(),
                4: pw.FixedColumnWidth(58),
                5: pw.FixedColumnWidth(58),
                6: pw.FixedColumnWidth(58),
                7: pw.FixedColumnWidth(62),
              },
              headerAlignments: const {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
                6: pw.Alignment.centerRight,
                7: pw.Alignment.centerRight,
              },
              cellAlignments: const {
                0: pw.Alignment.topLeft,
                1: pw.Alignment.topLeft,
                2: pw.Alignment.topLeft,
                3: pw.Alignment.topLeft,
                4: pw.Alignment.topRight,
                5: pw.Alignment.topRight,
                6: pw.Alignment.topRight,
                7: pw.Alignment.topRight,
              },
            ),

          // Grand Totals Row aligned directly beneath Debit / Credit / Amount / Balance
          if (tableRows.isNotEmpty)
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 3.5, vertical: 5),
              decoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFF1F5F9),
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.black, width: 1.5),
                ),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      'TOTAL (${tableRows.length} ${tableRows.length == 1 ? "Entry" : "Entries"})',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                      ),
                    ),
                  ),
                  pw.SizedBox(
                    width: 58,
                    child: pw.Text(
                      currencyFmt.format(displayDebitTotal),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 7),
                  pw.SizedBox(
                    width: 58,
                    child: pw.Text(
                      currencyFmt.format(displayCreditTotal),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 7),
                  pw.SizedBox(
                    width: 58,
                    child: pw.Text(
                      currencyFmt.format(closingBalance),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 7),
                  pw.SizedBox(
                    width: 62,
                    child: pw.Text(
                      currencyFmt.format(closingBalance),
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                        color: closingColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          pw.SizedBox(height: 14),

          // Clear Account Summary Box (Unbreakable)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 270,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: const PdfColor.fromInt(0xFFF8FAFC),
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Text(
                      isCustomer
                          ? 'CUSTOMER ACCOUNT SUMMARY'
                          : 'SUPPLIER ACCOUNT SUMMARY',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8.5,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                    pw.Divider(color: PdfColors.grey400, height: 8),
                    if (effectiveOpening.abs() > 0.0001 || startDate != null)
                      _statementSummaryRow(
                        label: startDate != null
                            ? 'Opening Balance (B/F):'
                            : 'Opening Balance:',
                        value: currencyFmt.format(effectiveOpening),
                        boldFont: boldFont,
                      ),
                    _statementSummaryRow(
                      label: isCustomer
                          ? 'Total Sales (Invoices):'
                          : 'Total Purchases (Bills):',
                      value: currencyFmt.format(primaryBillsTotal),
                      boldFont: boldFont,
                    ),
                    if (returnsTotal > 0.0001)
                      _statementSummaryRow(
                        label: isCustomer ? 'Sale Returns:' : 'Purchase Returns:',
                        value: '- ${currencyFmt.format(returnsTotal)}',
                        boldFont: boldFont,
                      ),
                    if (contraTotal > 0.0001)
                      _statementSummaryRow(
                        label: isCustomer
                            ? 'Contra Purchases:'
                            : 'Contra Sales:',
                        value: '- ${currencyFmt.format(contraTotal)}',
                        boldFont: boldFont,
                      ),
                    _statementSummaryRow(
                      label: isCustomer
                          ? 'Total Payments Received:'
                          : 'Total Payments Paid:',
                      value: '- ${currencyFmt.format(paymentsTotal)}',
                      boldFont: boldFont,
                      valueColor: PdfColors.green800,
                    ),
                    if (refundsTotal > 0.0001)
                      _statementSummaryRow(
                        label: isCustomer
                            ? 'Cash Paid / Refunded:'
                            : 'Cash Received / Refund:',
                        value: currencyFmt.format(refundsTotal),
                        boldFont: boldFont,
                      ),
                    pw.Divider(color: PdfColors.grey600, height: 10),
                    _statementSummaryRow(
                      label: '$closingStatusLabel:',
                      value: 'Rs ${currencyFmt.format(closingBalance.abs())}',
                      boldFont: boldFont,
                      isBold: true,
                      valueColor: closingColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final safePartyName =
        partyName.replaceAll(RegExp(r'[^\w\s-]'), '').replaceAll(' ', '_');
    await _handleOutput(
      pdf,
      share,
      "${isCustomer ? 'Customer' : 'Supplier'}_Balance_Detail_$safePartyName",
      context: (context != null && context.mounted) ? context : null,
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

    final date = DateFormat('dd MMM yyyy').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );

    final salesman = await _getSalesman(invoice);
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;

    final double billTotal = (invoice['total'] as num?)?.toDouble() ??
        items.fold<double>(
          0.0,
          (sum, it) =>
              sum +
              ((it['quantity'] as num?)?.toDouble() ?? 0.0) *
                  ((it['price'] as num?)?.toDouble() ?? 0.0),
        );

    final double receivedAmount =
        (invoice['received'] as num?)?.toDouble() ??
        (invoice['paid_amount'] as num?)?.toDouble() ??
        (invoice['cash_received'] as num?)?.toDouble() ??
        (invoice['paid'] as num?)?.toDouble() ??
        0.0;

    final double returnedAmount =
        (invoice['returned_amount'] as num?)?.toDouble() ??
        double.tryParse(invoice['returned_amount']?.toString() ?? '0') ??
        0.0;

    final double prevBalance =
        (invoice['previous_balance'] as num?)?.toDouble() ??
        (party['balance'] as num?)?.toDouble() ??
        0.0;

    final double finalRemaining =
        InvoiceTemplateConfig.showPreviousBalanceInInvoice
            ? (prevBalance + (billTotal - returnedAmount - receivedAmount))
            : (billTotal - returnedAmount - receivedAmount);

    final businessName = 'Najid Fancy Showroom ';
    // business?['name'] ??
    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: englishTtf,
          bold: englishTtf,
          italic: englishTtf,
          boldItalic: englishTtf,
          fontFallback: _fallbackList,
        ),
        footer: (context) {
          return pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(height: 24),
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
                                border: pw.Border(
                                  bottom: pw.BorderSide(width: 1),
                                ),
                              ),
                              child: pw.Text(
                                "${party['name'] ?? ''}",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                            if (party['phone'] != null &&
                                party['phone'].toString().isNotEmpty)
                              pw.Padding(
                                padding: const pw.EdgeInsets.only(top: 4),
                                child: pw.Text(
                                  "Phone: ${party['phone']}",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            if (party['address'] != null &&
                                party['address'].toString().isNotEmpty)
                              pw.Padding(
                                padding: const pw.EdgeInsets.only(top: 4),
                                child: pw.Text(
                                  "Address: ${party['address']}",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                    fontSize: 10,
                                  ),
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
                  child: pw.Column(
                    children: [
                      pw.Row(
                        children: [
                          pw.Text(
                            "Date: ",
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.only(bottom: 2),
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(
                                  bottom: pw.BorderSide(width: 1),
                                ),
                              ),
                              child: pw.Text(
                                "$date",
                                style: pw.TextStyle(
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (InvoiceTemplateConfig.showSalesmanInInvoice)
                        pw.Row(
                          children: [
                            pw.Text(
                              "Salesman: ",
                              style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Expanded(
                              child: pw.Container(
                                padding: const pw.EdgeInsets.only(bottom: 2),
                                decoration: const pw.BoxDecoration(
                                  border: pw.Border(
                                    bottom: pw.BorderSide(width: 1),
                                  ),
                                ),
                                child: pw.Text(
                                  "$salesman",
                                  style: pw.TextStyle(
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
                0: const pw.FlexColumnWidth(0.8), // Sr No
                1: const pw.FlexColumnWidth(1), // تعداد
                2: const pw.FlexColumnWidth(4), // تفصیل
                3: const pw.FlexColumnWidth(2), // نرخ
                4: const pw.FlexColumnWidth(2), // ٹوٹل
              },
              children: [
                // Table Header
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey600),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        "Sr #",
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
                // Items Rows
                for (var i = 0; i < items.length; i++)
                  pw.TableRow(
                    children: [
                      // Sr #
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: pw.Text(
                          (i + 1).toString(),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      // Qty
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: pw.Text(
                          items[i]['quantity'].toString(),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      // Description
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: pw.Text(
                          items[i]['product_name'].toString(),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      // Rate
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: pw.Text(
                          items[i]['price'].toString(),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                      // Total
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 6,
                        ),
                        child: pw.Text(
                          ((items[i]['quantity'] as num) *
                                  (items[i]['price'] as num))
                              .toStringAsFixed(2),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                // Empty Spacer Rows
                for (var i = 0; i < (13 - items.length).clamp(0, 13); i++)
                  pw.TableRow(
                    children: [
                      pw.Container(height: 25),
                      pw.Container(height: 25),
                      pw.Container(height: 25),
                      pw.Container(height: 25),
                      pw.Container(height: 25),
                    ],
                  ),
                // Total Section
                // 1. Previous Balance (if enabled)
                if (InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          "Previous Balance:",
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          prevBalance.toStringAsFixed(2),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),

                // 2. Product Discount (if applicable)
                if (InvoiceTemplateConfig.showProductDiscount &&
                    totalDiscount > 0)
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          "$discountLabel:",
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          totalDiscount.toStringAsFixed(2),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),

                // 3. Current Bill Total (Always Shown)
                pw.TableRow(
                  children: [
                    pw.Container(),
                    pw.Container(),
                    pw.Container(),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        InvoiceTemplateConfig.showPreviousBalanceInInvoice
                            ? "Current Bill:"
                            : "Total:",
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        billTotal.toStringAsFixed(2),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  ],
                ),

                // 3b. Returned (if applicable)
                if (returnedAmount > 0)
                  pw.TableRow(
                    children: [
                      pw.Container(),
                      pw.Container(),
                      pw.Container(),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          "Returned:",
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 8,
                        ),
                        child: pw.Text(
                          returnedAmount.toStringAsFixed(2),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),

                // 4. Received Amount
                pw.TableRow(
                  children: [
                    pw.Container(),
                    pw.Container(),
                    pw.Container(),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        "Received:",
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        receivedAmount.toStringAsFixed(2),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                  ],
                ),

                // 5. Total Balance / Remaining
                pw.TableRow(
                  children: [
                    pw.Container(),
                    pw.Container(),
                    pw.Container(),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        InvoiceTemplateConfig.showPreviousBalanceInInvoice
                            ? "Total Balance:"
                            : "Remaining:",
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        vertical: 5,
                        horizontal: 8,
                      ),
                      child: pw.Text(
                        finalRemaining.toStringAsFixed(2),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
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
    final normalizedParty = Map<String, dynamic>.from(party);
    final rawCustomerDetails = invoice['customer_details'];
    if (rawCustomerDetails != null && rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final Map<String, dynamic> walkin = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        if (walkin['name'] != null && walkin['name'].toString().trim().isNotEmpty) {
          normalizedParty['name'] = walkin['name'].toString().trim();
        }
        if (walkin['father_name'] != null && walkin['father_name'].toString().trim().isNotEmpty) {
          normalizedParty['father_name'] = walkin['father_name'].toString().trim();
        }
        if (walkin['cnic'] != null && walkin['cnic'].toString().trim().isNotEmpty) {
          normalizedParty['cnic'] = walkin['cnic'].toString().trim();
        }
        if (walkin['phone'] != null && walkin['phone'].toString().trim().isNotEmpty) {
          normalizedParty['phone'] = walkin['phone'].toString().trim();
        }
        if (walkin['address'] != null && walkin['address'].toString().trim().isNotEmpty) {
          normalizedParty['address'] = walkin['address'].toString().trim();
        }
      } catch (e) {
        debugPrint('Error parsing customer_details in generateThermalInvoicePdf: $e');
      }
    }
    final pdf = pw.Document();

    final englishFontData = await rootBundle.load(
      "assets/fonts/Roboto-Regular.ttf",
    );
    final englishTtf = pw.Font.ttf(englishFontData);

    final date = DateFormat('dd MMM yyyy hh:mm a').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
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
    final salesman = await _getSalesman(invoice);
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;

    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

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
          fontFallback: _fallbackList,
        ),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Center(
                child: pw.Text(
                  businessName,
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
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
              pw.Text(
                "Invoice #: $invoiceNumber",
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.Text("Date: $date", style: const pw.TextStyle(fontSize: 8)),
              if (InvoiceTemplateConfig.showSalesmanInInvoice)
                pw.Text(
                  "Salesman: $salesman",
                  style: const pw.TextStyle(fontSize: 8),
                ),
              pw.Text(
                "Customer: ${normalizedParty['name'] ?? ''}",
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (normalizedParty['father_name'] != null &&
                  normalizedParty['father_name'].toString().isNotEmpty)
                pw.Text(
                  "S/O: ${normalizedParty['father_name']}",
                  style: const pw.TextStyle(fontSize: 8),
                ),
              if (normalizedParty['cnic'] != null &&
                  normalizedParty['cnic'].toString().isNotEmpty)
                pw.Text(
                  "CNIC: ${normalizedParty['cnic']}",
                  style: const pw.TextStyle(fontSize: 8),
                ),
              if (normalizedParty['phone'] != null &&
                  normalizedParty['phone'].toString().isNotEmpty)
                pw.Text(
                  "Phone: ${normalizedParty['phone']}",
                  style: const pw.TextStyle(fontSize: 8),
                ),
              if (normalizedParty['address'] != null &&
                  normalizedParty['address'].toString().isNotEmpty)
                pw.Text(
                  "Address: ${normalizedParty['address']}",
                  style: const pw.TextStyle(fontSize: 8),
                ),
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
                      border: pw.Border(
                        bottom: pw.BorderSide(
                          width: 0.5,
                          color: PdfColors.black,
                        ),
                      ),
                    ),
                    children: [
                      pw.Text(
                        "Item",
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        "Qty",
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                      pw.Text(
                        "Rate",
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                      pw.Text(
                        "Total",
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      pw.SizedBox(height: 4),
                      pw.SizedBox(),
                      pw.SizedBox(),
                      pw.SizedBox(),
                    ],
                  ),
                  // Table Rows
                  for (var item in items) ...[
                    pw.TableRow(
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              item['product_name'].toString(),
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            () {
                              final attrs = _getItemAttributesDisplay(item);
                              if (attrs.isNotEmpty) {
                                return pw.Text(
                                  attrs,
                                  style: const pw.TextStyle(
                                    fontSize: 6.5,
                                    color: PdfColors.grey700,
                                  ),
                                );
                              }
                              return pw.SizedBox.shrink();
                            }(),
                          ],
                        ),
                        pw.Text(
                          item['quantity'].toString(),
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.center,
                        ),
                        pw.Text(
                          (item['price'] as num).toStringAsFixed(2),
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.right,
                        ),
                        pw.Text(
                          ((item['quantity'] as num) * (item['price'] as num))
                              .toStringAsFixed(2),
                          style: const pw.TextStyle(fontSize: 8),
                          textAlign: pw.TextAlign.right,
                        ),
                      ],
                    ),
                    pw.TableRow(
                      children: [
                        pw.SizedBox(height: 2),
                        pw.SizedBox(),
                        pw.SizedBox(),
                        pw.SizedBox(),
                      ],
                    ),
                  ],
                ],
              ),

              // Divider
              pw.Container(height: 0.5, color: PdfColors.grey500),
              pw.SizedBox(height: 8),

              // Totals
              if (invoice.containsKey('previous_balance') &&
                  InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "Prev Balance:",
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      "${invoice['previous_balance']}",
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              if (InvoiceTemplateConfig.showProductDiscount)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "$discountLabel:",
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      totalDiscount.toStringAsFixed(2),
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              if (InvoiceTemplateConfig.showProductDiscount)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "Total - Discount:",
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      "${invoice['total']}",
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              if ((double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0) > 0)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Returned:", style: const pw.TextStyle(fontSize: 8)),
                    pw.Text(
                      "${invoice['returned_amount']}",
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("Received:", style: const pw.TextStyle(fontSize: 8)),
                  pw.Text(
                    "${invoice['received'] ?? invoice['total']}",
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                ],
              ),
              if (InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Net Balance:",
                        style: pw.TextStyle(
                            fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text(
                      "${invoice['current_balance'] ?? invoice['balance'] ?? '0.00'}",
                      style: pw.TextStyle(
                          fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                )
              else if ((double.tryParse(invoice['total']?.toString() ?? '0') ??
                          0.0) -
                      (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ??
                          0.0) -
                      (double.tryParse(
                              (invoice['received'] ?? '0').toString()) ??
                          0.0) >
                  0.01)
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Balance Due:",
                        style: pw.TextStyle(
                            fontSize: 8, fontWeight: pw.FontWeight.bold)),
                    pw.Text(
                      ((double.tryParse(
                                      invoice['total']?.toString() ?? '0') ??
                                  0.0) -
                              (double.tryParse(invoice['returned_amount']?.toString() ?? '0') ??
                                  0.0) -
                              (double.tryParse(
                                      (invoice['received'] ?? '0').toString()) ??
                                  0.0))
                          .toStringAsFixed(2),
                      style: pw.TextStyle(
                          fontSize: 8, fontWeight: pw.FontWeight.bold),
                    ),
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

    await _handleOutput(pdf, share, "Receipt_$invoiceNumber", context: context);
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

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );
    final boldFont = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final date = DateFormat('dd-MM-yyyy').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );

    final business = await BusinessDao.getById(businessId);
    final businessName = business?['name'] ?? 'KHANBAZ TRADERS';
    final businessAddress =
        business?['address'] ?? 'Miranshah Road Near Brage Petrol Pump';
    final businessPhone = business?['phone'] ?? '03340560088';
    final invoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    String salesmanVal = invoice['salesman']?.toString().trim() ?? '';
    if (salesmanVal.isEmpty) {
      final txId = invoice['id'] ?? invoice['transaction_id'];
      if (txId != null && txId is int) {
        final db = await DatabaseHelper.instance.database;
        final res = await db.query(
          'transactions',
          columns: ['salesman'],
          where: 'id = ?',
          whereArgs: [txId],
          limit: 1,
        );
        if (res.isNotEmpty) {
          salesmanVal = res.first['salesman']?.toString().trim() ?? '';
        }
      }
    }
    final salesman = salesmanVal.isNotEmpty ? salesmanVal : '-';

    final partyName = party['name'] ?? '';
    final partyPhone = party['phone'] ?? '';
    final partyAddress = party['address'] ?? '';
    final partyFather = party['father_name'] ?? '';
    final partyCnic = party['cnic'] ?? '';

    pw.Font? urduFont;
    try {
      urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load(
            'assets/fonts/Noto_Nastaliq_Urdu/static/NotoNastaliqUrdu-Regular.ttf',
          ),
        );
      } catch (_) {}
    }
    final fallbackFonts = <pw.Font>[if (urduFont != null) urduFont];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(12),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          fontFallback: fallbackFonts,
        ),
        build: (pw.Context ctx) {
          final khanbazColumnWidths = <int, pw.TableColumnWidth>{
            0: const pw.FlexColumnWidth(0.7),
            1: const pw.FlexColumnWidth(4.0),
            2: const pw.FlexColumnWidth(2.3),
            3: const pw.FlexColumnWidth(1.0),
            4: const pw.FlexColumnWidth(2.0),
            5: const pw.FlexColumnWidth(2.5),
          };

          final hasPrev =
              InvoiceTemplateConfig.showPreviousBalanceInInvoice &&
              invoice.containsKey('previous_balance') &&
              invoice['previous_balance'] != null;
          final prevBal =
              double.tryParse(invoice['previous_balance']?.toString() ?? '0') ??
              0;
          final invTotal =
              double.tryParse(invoice['total']?.toString() ?? '0') ?? 0;
          final invReceived =
              double.tryParse(invoice['received']?.toString() ?? '0') ?? 0;
          final returnedAmount =
              double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0;
          final discountDetails = _getDiscountDetails(invoice, items);
          final totalDiscount = discountDetails['amount'] as double;
          final discountLabel = discountDetails['label'] as String;

          final finalTotal = hasPrev ? (prevBal + invTotal - returnedAmount) : (invTotal - returnedAmount);
          final finalBalance = hasPrev
              ? (invoice.containsKey('current_balance')
                    ? (double.tryParse(
                            invoice['current_balance']?.toString() ?? '0',
                          ) ??
                          0)
                    : (finalTotal - invReceived))
              : (invTotal - returnedAmount - invReceived);

          return [
            pw.Center(
              child: pw.Text(
                "Invoice",
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            pw.SizedBox(height: 10),
            // Header Top
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      businessName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      businessAddress,
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                    pw.Text(
                      "Phone no.: $businessPhone",
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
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
                              decoration: pw.BoxDecoration(
                                border: pw.Border(
                                  right: const pw.BorderSide(),
                                  bottom: const pw.BorderSide(),
                                ),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    "Invoice No.",
                                    style: const pw.TextStyle(fontSize: 9),
                                  ),
                                  pw.Text(
                                    invoiceNo.toString(),
                                    style: const pw.TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: pw.BoxDecoration(
                                border: pw.Border(
                                  bottom: const pw.BorderSide(),
                                ),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    "Date",
                                    style: const pw.TextStyle(fontSize: 9),
                                  ),
                                  pw.Text(
                                    date,
                                    style: const pw.TextStyle(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(right: pw.BorderSide()),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Text(
                                    "Salesman",
                                    style: const pw.TextStyle(fontSize: 7),
                                  ),
                                  pw.Text(
                                    salesman,
                                    style: const pw.TextStyle(fontSize: 9),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          pw.Expanded(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(4),
                              child: pw.Text(""),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(),
            // Bill To
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text("Bill To", style: const pw.TextStyle(fontSize: 8)),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      partyName.toUpperCase(),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 10,
                      ),
                    ),
                    if (partyFather.toString().isNotEmpty)
                      pw.Text(
                        "S/O: $partyFather",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    if (partyCnic.toString().isNotEmpty)
                      pw.Text(
                        "CNIC: $partyCnic",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    if (partyAddress.toString().isNotEmpty)
                      pw.Text(
                        "Address: $partyAddress",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    if (partyPhone.toString().isNotEmpty)
                      pw.Text(
                        "Contact No. : $partyPhone",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 6),

            // Items Table
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(width: 0.5),
              columnWidths: khanbazColumnWidths,
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                vertical: 2,
                horizontal: 4,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.grey200,
              ),
              cellAlignments: {
                0: pw.Alignment.center,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.center,
                4: pw.Alignment.centerRight,
                5: pw.Alignment.centerRight,
              },
              headers: [
                '#',
                'Item name',
                'Quantity',
                'Unit',
                'Price/ Unit',
                'Amount',
              ],
              data: items.asMap().entries.map((e) {
                final idx = e.key + 1;
                final item = e.value;
                final qty =
                    double.tryParse(item['quantity']?.toString() ?? '1') ?? 1.0;
                final bQty = (item['base_quantity'] != null)
                    ? (double.tryParse(item['base_quantity'].toString()) ?? qty)
                    : qty;
                final price =
                    double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
                final amount = qty * price;

                // Base unit of the product (show base unit not the sub unit)
                final bUnit = (item['base_unit']?.toString().trim().isNotEmpty == true)
                    ? item['base_unit'].toString().trim()
                    : (item['product_unit']?.toString().trim().isNotEmpty == true
                        ? item['product_unit'].toString().trim()
                        : (item['unit']?.toString().trim().isNotEmpty == true
                            ? item['unit'].toString().trim()
                            : 'Ctn'));

                // Sale/sub unit
                final sUnit = (item['sale_unit']?.toString().trim().isNotEmpty == true)
                    ? item['sale_unit'].toString().trim()
                    : (item['product_sub_unit']?.toString().trim().isNotEmpty == true
                        ? item['product_sub_unit'].toString().trim()
                        : bUnit);

                final hasConv = (sUnit.isNotEmpty &&
                    bUnit.isNotEmpty &&
                    (sUnit.toLowerCase() != bUnit.toLowerCase() ||
                        (qty - bQty).abs() > 0.0001));

                String fmtQty(double v) {
                  if (v % 1 == 0) return v.toInt().toString();
                  String s = v.toStringAsFixed(2);
                  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
                  return s;
                }

                final qtyStr = hasConv
                    ? '${fmtQty(qty)} $sUnit (${fmtQty(bQty)} $bUnit)'
                    : fmtQty(qty);

                return [
                  idx.toString(),
                  item['product_name'] ?? 'Item',
                  qtyStr,
                  bUnit,
                  "Rs ${price.toStringAsFixed(2)}",
                  "Rs ${amount.toStringAsFixed(2)}",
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
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        "-",
                        textAlign: pw.TextAlign.center,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        "Total",
                        textAlign: pw.TextAlign.left,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        () {
                          final totalQty = items.fold<double>(
                            0,
                            (p, e) =>
                                p +
                                (double.tryParse(
                                      e['quantity']?.toString() ?? '0',
                                    ) ??
                                    0),
                          );
                          return (totalQty % 1 == 0)
                              ? totalQty.toInt().toString()
                              : totalQty.toStringAsFixed(2);
                        }(),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        "",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        "",
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(2),
                      child: pw.Text(
                        "Rs ${(double.tryParse(invoice['total']?.toString() ?? '0') ?? 0).toStringAsFixed(2)}",
                        textAlign: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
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
                      pw.Text(
                        "Invoice Amount in Words",
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      // Hardcoded placeholder or simple text, since amount-to-words dart library is likely missing
                      pw.Text(
                        "Amount: Rs ${(double.tryParse(invoice['total']?.toString() ?? '0') ?? 0).toStringAsFixed(2)} only",
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  flex: 2,
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 0.5),
                    ),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(4),
                          decoration: const pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(width: 0.5),
                            ),
                            color: PdfColors.grey200,
                          ),
                          width: double.infinity,
                          child: pw.Text(
                            "Amounts",
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        if (hasPrev)
                          _buildKhanbazSummaryRow("Previous Balance", prevBal),
                        if (hasPrev)
                          _buildKhanbazSummaryRow("Sub Total", invTotal),
                        if (returnedAmount > 0)
                          _buildKhanbazSummaryRow("Returned", returnedAmount),
                        if (InvoiceTemplateConfig.showProductDiscount)
                          _buildKhanbazSummaryRow(discountLabel, totalDiscount),
                        _buildKhanbazSummaryRow("Total", finalTotal),
                        _buildKhanbazSummaryRow("Received", invReceived),
                        _buildKhanbazSummaryRow("Balance", finalBalance),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            pw.SizedBox(height: 20),

            // 🔥 Detachable Cut-Line Separator & Receipt placed directly after the balance
            _buildKhanbazReceiptBlock(
              invoiceNo: invoiceNo.toString(),
              date: date,
              partyName: partyName,
              businessName: businessName,
              invoiceAmount: invTotal,
              totalAmount: finalTotal,
              receivedAmount: invReceived,
              balanceAmount: finalBalance,
              urduFont: urduFont,
              fallbackFonts: fallbackFonts,
            ),
          ];
        },
      ),
    );

    await _handleOutput(
      pdf,
      share,
      "Invoice_${invoiceNo.toString().replaceAll('/', '-')}",
      context: context,
    );
  }

  static pw.Widget _buildKhanbazSummaryRow(String label, dynamic amount) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(width: 0.2)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          pw.Text(
            "Rs ${(double.tryParse(amount?.toString() ?? '0') ?? 0).toStringAsFixed(2)}",
            style: const pw.TextStyle(fontSize: 8),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildKhanbazReceiptBlock({
    required String invoiceNo,
    required String date,
    required String partyName,
    required String businessName,
    required double invoiceAmount,
    required double totalAmount,
    required double receivedAmount,
    required double balanceAmount,
    pw.Font? urduFont,
    List<pw.Font> fallbackFonts = const [],
  }) {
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
                  border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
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

              pw.SizedBox(height: 6),

              // Amounts section
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "Invoice Amount: Rs ${invoiceAmount.toStringAsFixed(2)}",
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                    pw.Text(
                      "Total Balance: Rs ${totalAmount.toStringAsFixed(2)}",
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                    pw.Text(
                      "Received: Rs ${receivedAmount.toStringAsFixed(2)}",
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                    pw.Text(
                      "Balance: Rs ${balanceAmount.toStringAsFixed(2)}",
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 6),

              // Acknowledgment Statement
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: pw.Text(
                  "I / We acknowledge receipt of the above-mentioned items in good condition and confirm that the bill amount is correct.",
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey800,
                  ),
                ),
              ),

              // Urdu Disclaimer — font explicitly set + fontFallback on style
              // (same pattern as the working Medical Inventory App)
              if (urduFont != null)
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: pw.Align(
                    alignment: pw.Alignment.centerRight,
                    child: pw.Text(
                      "مال موقع پر چیک کریں بعد میں کمپنی والے زمہ دار نہیں ہونگے",
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(
                        font: urduFont,
                        fontFallback: fallbackFonts,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.red800,
                      ),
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
                            border: pw.Border(top: pw.BorderSide(width: 0.5)),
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
                            border: pw.Border(top: pw.BorderSide(width: 0.5)),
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
  }

  /* ========================= MASTER AUTO INVOICE PDF ========================= */
  static Future<void> generateMasterAutoInvoicePdf({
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
    final boldFont = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    final rawDate =
        invoice['payment_date'] ??
        invoice['display_date'] ??
        invoice['created_at'] ??
        DateTime.now().toIso8601String();
    final parsedDate = DateTime.tryParse(rawDate.toString()) ?? DateTime.now();
    final date = DateFormat('dd-MMM-yyyy').format(parsedDate);
    final printedOn = DateFormat('dd-MMM-yyyy h:mm:ssa').format(DateTime.now());

    final business = await BusinessDao.getById(businessId);
    final businessName =
        settings?['name'] ?? business?['name'] ?? 'MASTER AUTO';
    final businessTagline =
        settings?['tagline'] ??
        business?['tagline'] ??
        'Top Supplier of Auto Parts for Massey Ferguson · Fiat · Ford · Bedford · Toyota Vehicles';
    final businessAddress = settings?['address'] ?? business?['address'] ?? '';
    final businessPhone = settings?['phone'] ?? business?['phone'] ?? '';

    final invoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final partyName = party['name']?.toString() ?? '';
    final partyAddress = party['address']?.toString() ?? '';
    final partyCity = party['city']?.toString() ?? '';
    final partyPhone = party['phone']?.toString() ?? '';
    final billType = invoice['bill_type']?.toString() ?? 'Cash';
    final salesman = await _getSalesman(invoice);

    // Amounts
    final prevBal =
        double.tryParse(invoice['previous_balance']?.toString() ?? '0') ?? 0.0;
    final hasPrev =
        InvoiceTemplateConfig.showPreviousBalanceInInvoice &&
        invoice.containsKey('previous_balance') &&
        invoice['previous_balance'] != null;
    final invTotal =
        double.tryParse(invoice['total']?.toString() ?? '0') ?? 0.0;
    final invReceived =
        double.tryParse(invoice['received']?.toString() ?? '0') ?? 0.0;
    final returnedAmount =
        double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0;
    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final discountLabel = discountDetails['label'] as String;
    final subtotal = discountDetails['subtotal'] as double;
    final totalCharges =
        double.tryParse(invoice['charges']?.toString() ?? '0') ?? 0.0;
    final grandTotal = hasPrev ? (prevBal + invTotal) : invTotal;
    final finalBalance = hasPrev
        ? (invoice.containsKey('current_balance')
              ? (double.tryParse(
                      invoice['current_balance']?.toString() ?? '0',
                    ) ??
                    0.0)
              : (grandTotal - invReceived))
        : (invTotal - invReceived);

    final fmt = NumberFormat('#,##0.00');

    int maxFirstPageWithFooter = 7;
    int maxFirstPageNoFooter = 15;
    int maxNextPageWithFooter = 10;
    int maxNextPageNoFooter = 20;

    List<List<Map<String, dynamic>>> chunks = [];
    if (items.isEmpty) {
      chunks.add([]);
    } else {
      int remaining = items.length;
      int offset = 0;

      if (remaining <= maxFirstPageWithFooter) {
        chunks.add(items);
      } else {
        int takeFirst = remaining > maxFirstPageNoFooter
            ? maxFirstPageNoFooter
            : maxFirstPageWithFooter;
        chunks.add(items.sublist(0, takeFirst));
        offset += takeFirst;
        remaining -= takeFirst;

        while (remaining > 0) {
          if (remaining <= maxNextPageWithFooter) {
            chunks.add(items.sublist(offset, offset + remaining));
            offset += remaining;
            remaining = 0;
          } else {
            int takeNext = remaining > maxNextPageNoFooter
                ? maxNextPageNoFooter
                : maxNextPageWithFooter;
            chunks.add(items.sublist(offset, offset + takeNext));
            offset += takeNext;
            remaining -= takeNext;
          }
        }
      }
    }

    double runningTotal = 0.0;

    for (int pageIndex = 0; pageIndex < chunks.length; pageIndex++) {
      final chunk = chunks[pageIndex];
      final isFirstPage = pageIndex == 0;
      final isLastPage = pageIndex == chunks.length - 1;

      // Calculate chunk total
      double chunkTotal = 0.0;
      for (var item in chunk) {
        final qty = double.tryParse(item['quantity']?.toString() ?? '1') ?? 1.0;
        final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
        chunkTotal += qty * price;
      }

      final double broughtForward = runningTotal;
      runningTotal += chunkTotal;

      List<List<String>> tableData = [];
      if (pageIndex > 0) {
        tableData.add([
          '',
          'Brought Forward',
          '',
          '',
          '',
          'Rs ${fmt.format(broughtForward)}',
        ]);
      }

      int startIndex = 0;
      for (int k = 0; k < pageIndex; k++) {
        startIndex += chunks[k].length;
      }

      for (int i = 0; i < chunk.length; i++) {
        final item = chunk[i];
        final idx = startIndex + i + 1;
        final qty = double.tryParse(item['quantity']?.toString() ?? '1') ?? 1.0;
        final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
        final amount = qty * price;
        final code =
            item['product_code']?.toString() ??
            item['sku']?.toString() ??
            item['item_code']?.toString() ??
            '';
        final name = item['product_name']?.toString() ?? '';
        final productName = code.isNotEmpty ? '$code - $name' : name;
        final unit = (item['sale_unit'] != null &&
                item['sale_unit'].toString().trim().isNotEmpty)
            ? item['sale_unit'].toString().trim()
            : (item['base_unit']?.toString().trim().isNotEmpty == true
                ? item['base_unit'].toString().trim()
                : (item['unit']?.toString().trim().isNotEmpty == true
                    ? item['unit'].toString().trim()
                    : 'Set'));

        tableData.add([
          idx.toString(),
          productName,
          qty.toStringAsFixed(qty.truncateToDouble() == qty ? 0 : 2),
          unit,
          'Rs ${fmt.format(price)}',
          'Rs ${fmt.format(amount)}',
        ]);
      }

      if (!isLastPage) {
        tableData.add([
          '',
          'Total This Page',
          '',
          '',
          '',
          'Rs ${fmt.format(runningTotal)}',
        ]);
      }

      pdf.addPage(
        pw.Page(
          pageFormat: const PdfPageFormat(15 * 28.3465, 20 * 28.3465),
          margin: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          theme: pw.ThemeData.withFont(base: font, bold: boldFont),
          build: (pw.Context ctx) {
            return pw.Column(
              children: [
                if (isFirstPage) ...[
                  // ── HEADER ──────────────────────────────────────────────────────
                  pw.Center(
                    child: pw.Column(
                      children: [
                        pw.Text(
                          businessName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          businessTagline,
                          textAlign: pw.TextAlign.center,
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ),
                  ),

                  pw.Divider(thickness: 0.5, color: PdfColors.grey500),
                  pw.SizedBox(height: 4),

                  // ── SALE INVOICE TITLE + VOUCHER INFO ───────────────────────────
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Sale Invoice',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'Voucher #: $invoiceNo',
                            style: pw.TextStyle(
                              fontSize: 9,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Text(
                            'Date: $date',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          if (InvoiceTemplateConfig.showSalesmanInInvoice)
                            pw.Text(
                              'Salesman: $salesman',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                        ],
                      ),
                    ],
                  ),

                  pw.SizedBox(height: 6),

                  // ── ACCOUNT DETAIL BOX ───────────────────────────────────────────
                  pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        width: 0.5,
                        color: PdfColors.grey600,
                      ),
                    ),
                    child: pw.Column(
                      children: [
                        // Header row
                        pw.Container(
                          color: PdfColors.grey200,
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(
                                'Account Detail',
                                style: pw.TextStyle(
                                  fontSize: 9,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.Text(
                                'Ref #',
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  color: PdfColors.grey700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.Divider(
                          height: 0,
                          thickness: 0.5,
                          color: PdfColors.grey600,
                        ),
                        // Customer name + Bill type
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Row(
                                children: [
                                  pw.Text(
                                    'Customer Name  ',
                                    style: const pw.TextStyle(
                                      fontSize: 8.5,
                                      color: PdfColors.grey700,
                                    ),
                                  ),
                                  pw.Text(
                                    partyName.toUpperCase(),
                                    style: pw.TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              pw.Container(
                                decoration: pw.BoxDecoration(
                                  border: pw.Border.all(
                                    width: 0.5,
                                    color: PdfColors.grey600,
                                  ),
                                ),
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.center,
                                  children: [
                                    pw.Text(
                                      'Bill Type:',
                                      style: const pw.TextStyle(
                                        fontSize: 7.5,
                                        color: PdfColors.grey700,
                                      ),
                                    ),
                                    pw.Text(
                                      billType,
                                      style: pw.TextStyle(
                                        fontSize: 9,
                                        fontWeight: pw.FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Address row
                        if (partyAddress.isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: pw.Row(
                              children: [
                                pw.Text(
                                  'Address  ',
                                  style: const pw.TextStyle(
                                    fontSize: 8.5,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                                pw.Text(
                                  partyAddress,
                                  style: const pw.TextStyle(fontSize: 8.5),
                                ),
                              ],
                            ),
                          ),
                        // City + contact row
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: pw.Row(
                            mainAxisAlignment:
                                pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Row(
                                children: [
                                  if (partyCity.isNotEmpty) ...[
                                    pw.Text(
                                      'City: ',
                                      style: const pw.TextStyle(
                                        fontSize: 8.5,
                                        color: PdfColors.grey700,
                                      ),
                                    ),
                                    pw.Text(
                                      partyCity,
                                      style: const pw.TextStyle(fontSize: 8.5),
                                    ),
                                  ],
                                ],
                              ),
                              if (partyPhone.isNotEmpty)
                                pw.Text(
                                  'Contact Inf: $partyPhone',
                                  style: const pw.TextStyle(
                                    fontSize: 8.5,
                                    color: PdfColors.grey700,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 8),
                ] else ...[
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        businessName.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Page ${pageIndex + 1} of ${chunks.length}',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    ],
                  ),
                  pw.Divider(thickness: 0.5, color: PdfColors.grey500),
                  pw.SizedBox(height: 8),
                ],

                // ── ITEMS TABLE ──────────────────────────────────────────────────
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder.all(
                    width: 0.5,
                    color: PdfColors.grey600,
                  ),
                  columnWidths: {
                    0: const pw.FixedColumnWidth(28), // Sr#
                    1: const pw.FlexColumnWidth(4.5), // Product Name
                    2: const pw.FixedColumnWidth(38), // Qty
                    3: const pw.FixedColumnWidth(32), // Unit
                    4: const pw.FixedColumnWidth(60), // Rate
                    5: const pw.FixedColumnWidth(68), // Total
                  },
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8.5,
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 8.5),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColors.grey200,
                  ),
                  cellAlignment: pw.Alignment.centerRight,
                  headerAlignments: {
                    0: pw.Alignment.center,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.centerRight,
                    5: pw.Alignment.centerRight,
                  },
                  cellAlignments: {
                    0: pw.Alignment.center,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.centerRight,
                    5: pw.Alignment.centerRight,
                  },
                  headers: [
                    'Sr#',
                    'Product Name',
                    'Qty',
                    'Unit',
                    'Rate',
                    'Total',
                  ],
                  data: tableData,
                ),

                if (isLastPage) ...[
                  pw.SizedBox(height: 10),

                  // ── BOTTOM SECTION: Transportation Details + Totals ──────────────
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Transportation Details (left)
                      pw.Expanded(
                        flex: 5,
                        child: pw.Container(
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(
                              width: 0.5,
                              color: PdfColors.grey600,
                            ),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Container(
                                color: PdfColors.grey200,
                                width: double.infinity,
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: pw.Text(
                                  'Transportation Details',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ),
                              pw.Divider(
                                height: 0,
                                thickness: 0.5,
                                color: PdfColors.grey600,
                              ),
                              _buildMasterAutoTransportRow(
                                'Transporter Name',
                                '',
                              ),
                              pw.Divider(
                                height: 0,
                                thickness: 0.5,
                                color: PdfColors.grey300,
                              ),
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: pw.Row(
                                  mainAxisAlignment:
                                      pw.MainAxisAlignment.spaceBetween,
                                  children: [
                                    _buildMasterAutoLabelValue(
                                      'Deliver Date',
                                      date,
                                    ),
                                    _buildMasterAutoLabelValue('TR #', ''),
                                  ],
                                ),
                              ),
                              pw.Divider(
                                height: 0,
                                thickness: 0.5,
                                color: PdfColors.grey300,
                              ),
                              _buildMasterAutoTransportRow('No of Cases', ''),
                              pw.SizedBox(height: 4),
                            ],
                          ),
                        ),
                      ),

                      pw.SizedBox(width: 8),

                      // Totals Summary (right)
                      pw.Expanded(
                        flex: 4,
                        child: pw.Container(
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(
                              width: 0.5,
                              color: PdfColors.grey600,
                            ),
                          ),
                          child: pw.Column(
                            children: [
                              _buildMasterAutoSummaryRow(
                                'Total Bill Amount:',
                                'Rs ${fmt.format(subtotal)}',
                                isBold: false,
                              ),
                              if (InvoiceTemplateConfig.showProductDiscount)
                                _buildMasterAutoSummaryRow(
                                  discountLabel,
                                  'Rs ${fmt.format(totalDiscount)}',
                                  isBold: false,
                                ),
                              if (totalCharges > 0)
                                _buildMasterAutoSummaryRow(
                                  'Total Charges',
                                  'Rs ${fmt.format(totalCharges)}',
                                  isBold: false,
                                ),
                              _buildMasterAutoSummaryRow(
                                InvoiceTemplateConfig.showProductDiscount
                                    ? 'Total - Discount'
                                    : 'Total',
                                'Rs ${fmt.format(invTotal)}',
                                isBold: true,
                              ),
                              if (hasPrev)
                                _buildMasterAutoSummaryRow(
                                  'Previous Balance',
                                  'Rs ${fmt.format(prevBal)}',
                                  isBold: false,
                                ),
                              if (hasPrev)
                                _buildMasterAutoSummaryRow(
                                  'Grand Total',
                                  'Rs ${fmt.format(grandTotal)}',
                                  isBold: true,
                                ),
                              _buildMasterAutoSummaryRow(
                                'Received',
                                'Rs ${fmt.format(invReceived)}',
                                isBold: false,
                              ),
                              _buildMasterAutoSummaryRow(
                                'Remaining',
                                'Rs ${fmt.format(finalBalance)}',
                                isBold: true,
                                isLast: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 15),

                  // ── Address & Contact (Bottom Bordered Box) ──────────────
                  if (businessAddress.isNotEmpty || businessPhone.isNotEmpty)
                    pw.Container(
                      width: double.infinity,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(
                          width: 0.5,
                          color: PdfColors.grey600,
                        ),
                      ),
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          if (businessAddress.isNotEmpty)
                            pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 2),
                              child: pw.Row(
                                children: [
                                  pw.Text(
                                    'Address: ',
                                    style: pw.TextStyle(
                                      fontSize: 9,
                                      fontWeight: pw.FontWeight.bold,
                                    ),
                                  ),
                                  pw.Text(
                                    businessAddress,
                                    style: const pw.TextStyle(fontSize: 9),
                                  ),
                                ],
                              ),
                            ),
                          if (businessPhone.isNotEmpty)
                            pw.Row(
                              children: [
                                pw.Text(
                                  'Contact: ',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                                pw.Text(
                                  businessPhone,
                                  style: const pw.TextStyle(fontSize: 9),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      );
    }

    await _handleOutput(
      pdf,
      share,
      "Invoice_${invoiceNo.toString().replaceAll('/', '-')}",
      context: context,
    );
  }

  static pw.Widget _buildMasterAutoTransportRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: pw.Row(
        children: [
          pw.Text(
            '$label  ',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.Text(value, style: const pw.TextStyle(fontSize: 8.5)),
        ],
      ),
    );
  }

  static pw.Widget _buildMasterAutoLabelValue(String label, String value) {
    return pw.Row(
      children: [
        pw.Text(
          '$label  ',
          style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
        ),
        pw.Text(value, style: const pw.TextStyle(fontSize: 8.5)),
      ],
    );
  }

  static pw.Widget _buildMasterAutoSummaryRow(
    String label,
    String value, {
    bool isBold = false,
    bool isLast = false,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: isBold ? PdfColors.grey100 : PdfColors.white,
        border: isLast
            ? null
            : const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(width: 0.5, color: PdfColors.grey400),
                ),
              ).border,
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> generateSufyanInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    Map<String, dynamic>? settings,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    pw.Font? urduFont;
    try {
      urduFont = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load(
            'assets/fonts/Noto_Nastaliq_Urdu/static/NotoNastaliqUrdu-Regular.ttf',
          ),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNastaliqUrduRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }

    final fallbackFont = urduFont != null ? [urduFont] : <pw.Font>[];

    // Reconcile party balance if ID is present
    final normalizedParty = Map<String, dynamic>.from(party);
    final rawCustomerDetails = invoice['customer_details'];
    if (rawCustomerDetails != null && rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final Map<String, dynamic> walkin = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        if (walkin['name'] != null && walkin['name'].toString().trim().isNotEmpty) {
          normalizedParty['name'] = walkin['name'].toString().trim();
        }
        if (walkin['father_name'] != null && walkin['father_name'].toString().trim().isNotEmpty) {
          normalizedParty['father_name'] = walkin['father_name'].toString().trim();
        }
        if (walkin['cnic'] != null && walkin['cnic'].toString().trim().isNotEmpty) {
          normalizedParty['cnic'] = walkin['cnic'].toString().trim();
        }
        if (walkin['phone'] != null && walkin['phone'].toString().trim().isNotEmpty) {
          normalizedParty['phone'] = walkin['phone'].toString().trim();
        }
        if (walkin['address'] != null && walkin['address'].toString().trim().isNotEmpty) {
          normalizedParty['address'] = walkin['address'].toString().trim();
        }
      } catch (e) {
        debugPrint('Error parsing customer_details in generateSufyanInvoicePdf: $e');
      }
    }
    if (normalizedParty['id'] != null) {
      try {
        final freshBal = await PartyDao.reconcileBalance(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        normalizedParty['balance'] = freshBal;
      } catch (_) {
        final dbParty = await PartyDao.getById(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        if (dbParty != null) {
          normalizedParty['balance'] = dbParty['balance'];
        }
      }
    }
    party = normalizedParty;

    // Data extraction
    final invoiceNumber =
        invoice['invoice_no']?.toString() ??
        invoice['bill_no']?.toString() ??
        'N/A';
    final salesman = await _getSalesman(invoice);
    double _subtotal = 0.0;
    for (var item in items) {
      final qty = double.tryParse(item['quantity']?.toString() ?? '0') ?? 0.0;
      final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
      _subtotal += qty * price;
    }
    final _total = double.tryParse(invoice['total']?.toString() ?? '0') ?? 0.0;
    double totalDiscount =
        double.tryParse(invoice['discount']?.toString() ?? '0') ?? 0.0;
    if (totalDiscount == 0.0 && _subtotal > _total) {
      totalDiscount = _subtotal - _total;
    }
    double discountPercent =
        double.tryParse(invoice['discount_percent']?.toString() ?? '0') ?? 0.0;
    if (discountPercent == 0.0 && invoice['discount_type'] == 'percent') {
      discountPercent =
          double.tryParse(invoice['discount_value']?.toString() ?? '0') ?? 0.0;
    }
    if (discountPercent == 0.0 && _subtotal > 0 && totalDiscount > 0) {
      // Calculate it dynamically if the database didn't save the percentage explicitly
      discountPercent = (totalDiscount / _subtotal) * 100;
    }
    String discountLabel = 'Discount';
    if (discountPercent > 0) {
      // Round to 2 decimal places to avoid floating point precision issues, then format
      double roundedPercent = double.parse(discountPercent.toStringAsFixed(2));
      String formattedPercent = roundedPercent == roundedPercent.toInt()
          ? roundedPercent.toInt().toString()
          : roundedPercent.toStringAsFixed(2);
      discountLabel = 'Discount ($formattedPercent%)';
    } else {
      discountLabel = 'Discount      ';
    }
    final rawDate =
        invoice['payment_date'] ??
        invoice['date'] ??
        DateTime.now().toIso8601String();
    final parsedDate = DateTime.tryParse(rawDate.toString()) ?? DateTime.now();
    final date = DateFormat('dd-MMM-yyyy').format(parsedDate);

    final isPurchase = invoice['type']?.toString().toLowerCase() == 'purchase' ||
        invoice['flow']?.toString().toLowerCase() == 'cashout';
    final partyLabel = isPurchase ? 'Supplier: ' : 'Bill To: ';

    final partyName = party['name']?.toString().trim() ?? 'Walking Customer';
    final partyFather = party['father_name']?.toString().trim() ?? '';
    final partyCnic = party['cnic']?.toString().trim() ?? '';
    final partyPhone = party['phone']?.toString().trim() ?? '';
    final partyAddress = party['address']?.toString().trim() ?? '';

    final invTotal = _total;
    final invReceived = double.tryParse(
      (invoice['received'] ??
              invoice['paid_amount'] ??
              invoice['cash_received'] ??
              invoice['paid'] ??
              '0')
          .toString(),
    ) ?? 0.0;

    double returnedAmount = (invoice['returned_amount'] as num?)?.toDouble() ??
        double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0;
    if (returnedAmount == 0.0 && invoiceNumber.isNotEmpty && !invoiceNumber.startsWith('RET-') && invoiceNumber != 'N/A') {
      try {
        returnedAmount = await TransactionDao.getReturnedTotal(invoiceNumber);
      } catch (_) {}
    }

    final isWalking = partyName.isEmpty || partyName.toLowerCase() == 'walking customer';
    final hasPrev = !isWalking &&
        InvoiceTemplateConfig.showPreviousBalanceInInvoice &&
        (invoice.containsKey('previous_balance') || party['balance'] != null);

    final double prevBal = invoice.containsKey('previous_balance') && invoice['previous_balance'] != null
        ? (double.tryParse(invoice['previous_balance'].toString()) ?? 0.0)
        : (((party['balance'] as num?)?.toDouble() ?? 0.0) - invTotal + invReceived);

    final double netBal = invoice.containsKey('current_balance') && invoice['current_balance'] != null
        ? (double.tryParse(invoice['current_balance'].toString()) ?? 0.0)
        : (hasPrev ? (prevBal + invTotal - invReceived) : (invTotal - invReceived));

    String formatQuantity(double q) =>
        q == q.toInt() ? q.toInt().toString() : q.toStringAsFixed(2);
    String formatCurrency(double c) =>
        NumberFormat.currency(symbol: '', decimalDigits: 0).format(c);

    // Colors
    final primaryRed = PdfColors.black;
    final lightRed = PdfColors.grey300;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: font,
          fontFallback: fallbackFont,
        ),
        build: (pw.Context context) => [
          // Header
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(
                'SUFYAN AND BROTHERS',
                style: pw.TextStyle(
                  color: primaryRed,
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 1),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1,
                ),
                decoration: pw.BoxDecoration(
                  color: primaryRed,
                  borderRadius: pw.BorderRadius.circular(2),
                ),
                child: pw.Text(
                  'WholeSale',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Mandan Road Kakki Adda Bannu City',
                style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
              ),
              pw.Text(
                'Prop: Shahzeb : 0335-5915940, 0300-0744940 | Sufyan: 0334-8482082',
                style: pw.TextStyle(color: primaryRed, fontSize: 7),
              ),
              pw.SizedBox(height: 2),
              pw.Divider(color: primaryRed, thickness: 0.5),
              pw.SizedBox(height: 1),
            ],
          ),

          // Invoice Details (Date, Number, Party)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              // Left: Date & Salesman
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Date: ',
                    style: pw.TextStyle(color: primaryRed, fontSize: 8.5),
                  ),
                  pw.Container(
                    width: 55,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                      ),
                    ),
                    child: pw.Text(
                      date,
                      style: pw.TextStyle(color: primaryRed, fontSize: 8),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  if (InvoiceTemplateConfig.showSalesmanInInvoice) ...[
                    pw.SizedBox(width: 4),
                    pw.Text(
                      'Salesman: ',
                      style: pw.TextStyle(color: primaryRed, fontSize: 8.5),
                    ),
                    pw.Container(
                      width: 55,
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                        ),
                      ),
                      child: pw.Text(
                        salesman,
                        style: pw.TextStyle(color: primaryRed, fontSize: 8),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
              // Right: Invoice Number and Party Details
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'No. ',
                        style: pw.TextStyle(color: primaryRed, fontSize: 8.5),
                      ),
                      pw.Container(
                        constraints: const pw.BoxConstraints(minWidth: 40),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                          ),
                        ),
                        child: pw.Text(
                          invoiceNumber,
                          style: pw.TextStyle(
                            color: primaryRed,
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 2),
                  pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        partyLabel,
                        style: pw.TextStyle(
                          color: primaryRed,
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Container(
                        constraints: const pw.BoxConstraints(minWidth: 85, maxWidth: 170),
                        decoration: pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                          ),
                        ),
                        child: pw.Text(
                          partyName.isNotEmpty ? partyName : 'Walking Customer',
                          style: pw.TextStyle(
                            color: primaryRed,
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                          textAlign: pw.TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                  if (partyFather.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'S/O: ',
                          style: pw.TextStyle(color: primaryRed, fontSize: 8),
                        ),
                        pw.Container(
                          constraints: const pw.BoxConstraints(minWidth: 70, maxWidth: 170),
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                            ),
                          ),
                          child: pw.Text(
                            partyFather,
                            style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (partyCnic.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'CNIC: ',
                          style: pw.TextStyle(color: primaryRed, fontSize: 8),
                        ),
                        pw.Container(
                          constraints: const pw.BoxConstraints(minWidth: 70, maxWidth: 170),
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                            ),
                          ),
                          child: pw.Text(
                            partyCnic,
                            style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (partyPhone.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Phone: ',
                          style: pw.TextStyle(color: primaryRed, fontSize: 8),
                        ),
                        pw.Container(
                          constraints: const pw.BoxConstraints(minWidth: 70, maxWidth: 170),
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                            ),
                          ),
                          child: pw.Text(
                            partyPhone,
                            style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (partyAddress.isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Address: ',
                          style: pw.TextStyle(color: primaryRed, fontSize: 8),
                        ),
                        pw.Container(
                          constraints: const pw.BoxConstraints(minWidth: 70, maxWidth: 170),
                          decoration: pw.BoxDecoration(
                            border: pw.Border(
                              bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                            ),
                          ),
                          child: pw.Text(
                            partyAddress,
                            style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                            textAlign: pw.TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 4),

          // Items Table
          pw.Table(
            border: pw.TableBorder.all(color: primaryRed, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.8), // Sr No#
              1: const pw.FlexColumnWidth(1.2), // Quantity
              2: const pw.FlexColumnWidth(4.5), // Description
              3: const pw.FlexColumnWidth(1.3), // Rate
              4: const pw.FlexColumnWidth(1.7), // Amount (Rupees)
            },
            children: [
              // Table Header
              pw.TableRow(
                decoration: pw.BoxDecoration(color: lightRed),
                children: [
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: pw.Text(
                      'Sr No#',
                      style: pw.TextStyle(
                        color: primaryRed,
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: pw.Text(
                      'Qty',
                      style: pw.TextStyle(
                        color: primaryRed,
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: pw.Text(
                      'Description',
                      style: pw.TextStyle(
                        color: primaryRed,
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: pw.Text(
                      'Rate',
                      style: pw.TextStyle(
                        color: primaryRed,
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                    child: pw.Text(
                      'Amount',
                      style: pw.TextStyle(
                        color: primaryRed,
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),
                ],
              ),
              // Table Rows
              ...items.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value;
                final qty = (item['quantity'] as num?)?.toDouble() ?? 0;
                final price = (item['price'] as num?)?.toDouble() ?? 0;

                double amount = qty * price;

                return pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                      child: pw.Text(
                        '${index + 1}',
                        style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                      child: pw.Text(
                        () {
                          final itemUnit = (item['sale_unit'] != null &&
                                  item['sale_unit'].toString().trim().isNotEmpty)
                              ? item['sale_unit'].toString().trim()
                              : (item['base_unit']?.toString().trim().isNotEmpty == true
                                  ? item['base_unit'].toString().trim()
                                  : (item['unit']?.toString().trim().isNotEmpty == true
                                      ? item['unit'].toString().trim()
                                      : ''));
                          return formatQuantity(qty) +
                              (itemUnit.isNotEmpty ? ' $itemUnit' : '');
                        }(),
                        style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                      child: pw.Text(
                        item['product_name']?.toString() ?? ' ',
                        style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                        textAlign: pw.TextAlign.start,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                      child: pw.Text(
                        formatCurrency(price),
                        style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
                      child: pw.Text(
                        formatCurrency(amount),
                        style: pw.TextStyle(color: primaryRed, fontSize: 7.5),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),

          // Spacing before footer
          pw.SizedBox(height: 6),

          // Footer (Total and Signature)
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              // Total Area
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (hasPrev) ...[
                    // 🔥 Ledger Customer with Previous Balance Enabled:
                    _buildSufyanSummaryRow('Previous Bal', formatCurrency(prevBal)),
                    _buildSufyanSummaryRow('Current Bill', formatCurrency(invTotal)),
                    if (totalDiscount > 0 || InvoiceTemplateConfig.showProductDiscount)
                      _buildSufyanSummaryRow(discountLabel.trim(), formatCurrency(totalDiscount)),
                    _buildSufyanSummaryRow('Paid Amount', formatCurrency(invReceived)),
                    _buildSufyanSummaryRow('Net Balance', formatCurrency(netBal), isHighlight: true),
                  ] else ...[
                    // 🔥 Walking Customer OR Previous Balance Disabled:
                    _buildSufyanSummaryRow('Current Bill', formatCurrency(invTotal)),
                    if (totalDiscount > 0 || InvoiceTemplateConfig.showProductDiscount)
                      _buildSufyanSummaryRow(discountLabel.trim(), formatCurrency(totalDiscount)),
                    if (invReceived > 0)
                      _buildSufyanSummaryRow('Paid Amount', formatCurrency(invReceived)),
                    if ((invTotal - invReceived) > 0.01)
                      _buildSufyanSummaryRow(
                        'Balance Due',
                        formatCurrency((invTotal - invReceived).clamp(0.0, double.infinity)),
                        isHighlight: true,
                      )
                    else if (invReceived >= invTotal && invTotal > 0)
                      _buildSufyanSummaryRow('Status', 'PAID', isHighlight: true),
                  ],
                ],
              ),
              // Signature Line
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    width: 60,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: primaryRed, width: 0.5),
                      ),
                    ),
                  ),
                  pw.Text(
                    ' Signature',
                    style: pw.TextStyle(color: primaryRed, fontSize: 8.5),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    final String title = 'Sufyan_Invoice_$invoiceNumber';
    await _handleOutput(pdf, share, title, context: context);
  }

  static pw.Widget _buildSufyanSummaryRow(
    String label,
    String value, {
    bool isBold = true,
    bool isHighlight = false,
  }) {
    final primaryRed = PdfColors.black;
    final lightRed = PdfColors.grey300;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Container(
            width: 65,
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
            decoration: pw.BoxDecoration(
              color: isHighlight ? primaryRed : lightRed,
              border: pw.Border.all(color: primaryRed, width: 0.5),
            ),
            child: pw.Text(
              label,
              style: pw.TextStyle(
                color: isHighlight ? PdfColors.white : primaryRed,
                fontSize: 8,
                fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
          pw.Container(
            width: 72,
            padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 2),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: primaryRed, width: 0.5),
            ),
            child: pw.Text(
              value,
              style: pw.TextStyle(
                color: primaryRed,
                fontSize: 8,
                fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  static Future<void> generateHassanInvoicePdf({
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
    final boldFont = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );
    pw.Font? urduFont;
    try {
      urduFont = await PdfGoogleFonts.notoNastaliqUrduRegular();
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load("assets/fonts/NotoNastaliqUrdu-Regular.ttf"),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load(
            "assets/fonts/Noto_Nastaliq_Urdu/NotoNastaliqUrdu-VariableFont_wght.ttf",
          ),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
      } catch (_) {}
    }

    final fallbackFonts = <pw.Font>[if (urduFont != null) urduFont];

    final business = await BusinessDao.getById(businessId);
    final businessName = (business?['name']?.toString().isNotEmpty == true)
        ? business!['name'].toString().toUpperCase()
        : 'HASSAN ENTERPRISES';
    final businessSubtitle = 'Pharmaceutical Distributor';
    final businessAddress =
        (business?['address']?.toString().isNotEmpty == true)
        ? business!['address'].toString()
        : 'Street Masjid Ilyas Near Laghari Gate D.I.Khan';
    final businessPhone = (business?['phone']?.toString().isNotEmpty == true)
        ? business!['phone'].toString()
        : '0966-850810';
    final businessEmail = (business?['email']?.toString().isNotEmpty == true)
        ? business!['email'].toString()
        : 'hassanenterprises75@yahoo.com';

    final ownerName = (settings?['owner_name']?.toString().isNotEmpty == true)
        ? settings!['owner_name'].toString()
        : 'Mrs. Sumrah Mahmood';

    final invoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final partyCode = party['code'] ?? party['id']?.toString() ?? '-';
    final partyName = party['name']?.toString() ?? '-';
    final partyAddress = party['address']?.toString() ?? '-';
    final partyPhone = party['phone']?.toString() ?? '';
    final partyCnic = party['cnic']?.toString() ?? '';
    final partyStrn = party['strn']?.toString() ?? '';
    final partyNtn = party['ntn']?.toString() ?? '';

    final dateStr = DateFormat('dd/MM/yyyy       HH:mm:ss').format(
      DateTime.parse(
        invoice['payment_date'] ??
            invoice['display_date'] ??
            invoice['created_at'] ??
            DateTime.now().toIso8601String(),
      ),
    );
    final salesman = await _getSalesman(invoice);
    final summaryNo = invoice['summary_no']?.toString() ?? '0';

    final hassanColumnWidths = <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(0.8), // S.NO
      1: const pw.FlexColumnWidth(3.8), // DESCRIPTION
      2: const pw.FlexColumnWidth(1.4), // BATCH
      3: const pw.FlexColumnWidth(0.9), // QTY
      4: const pw.FlexColumnWidth(0.9), // BON
      5: const pw.FlexColumnWidth(1.5), // TP RATE
      6: const pw.FlexColumnWidth(1.8), // GROSS AMOUNT
      7: const pw.FlexColumnWidth(1.1), // Disc %
      8: const pw.FlexColumnWidth(1.1), // GST %
      9: const pw.FlexColumnWidth(1.4), // FURTHER TAX
      10: const pw.FlexColumnWidth(1.8), // NET TOTAL
    };

    final tableRows = <pw.TableRow>[];

    // Table Header
    tableRows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _buildHassanHeaderCell('S.NO'),
          _buildHassanHeaderCell('DESCRIPTION', align: pw.TextAlign.left),
          _buildHassanHeaderCell('BATCH'),
          _buildHassanHeaderCell('QTY'),
          _buildHassanHeaderCell('BON'),
          _buildHassanHeaderCell('TP\nRATE'),
          _buildHassanHeaderCell('GROSS\nAMOUNT'),
          _buildHassanHeaderCell('Disc\n%'),
          _buildHassanHeaderCell('GST\n%'),
          _buildHassanHeaderCell('FURTHER\nTAX'),
          _buildHassanHeaderCell('NET TOTAL'),
        ],
      ),
    );

    double calcGrossAmount = 0.0;
    double calcDiscount = 0.0;
    double calcSalesTax = 0.0;
    double calcFurtherTax = 0.0;

    for (final e in items.asMap().entries) {
      final idx = e.key + 1;
      final item = e.value;
      final name = item['product_name'] ?? item['name'] ?? 'Item';
      final batch =
          item['batch_number'] ?? item['batch_no'] ?? item['batch'] ?? '0';
      final qty = double.tryParse(item['quantity']?.toString() ?? '1') ?? 1;
      final bonus =
          double.tryParse(
            item['bonus']?.toString() ??
                item['bonus_quantity']?.toString() ??
                '0',
          ) ??
          0;
      final tpRate = double.tryParse(item['price']?.toString() ?? '0') ?? 0;
      final gross = qty * tpRate;
      calcGrossAmount += gross;

      final discPercent =
          double.tryParse(
            item['discount_percent']?.toString() ??
                item['disc_percent']?.toString() ??
                '0',
          ) ??
          0;
      double discAmount = 0.0;
      if (discPercent > 0) {
        discAmount = gross * (discPercent / 100);
      } else if (item['discount'] != null) {
        discAmount = double.tryParse(item['discount'].toString()) ?? 0;
      }
      calcDiscount += discAmount;

      final gstPercent =
          double.tryParse(
            item['gst_percent']?.toString() ?? item['gst']?.toString() ?? '0',
          ) ??
          0;
      final gstAmount = (gross - discAmount) * (gstPercent / 100);
      calcSalesTax += gstAmount;

      final furtherTaxVal =
          double.tryParse(item['further_tax']?.toString() ?? '0') ?? 0;
      calcFurtherTax += furtherTaxVal;

      double itemNetTotal = 0.0;
      if (item['net_total'] != null ||
          item['amount'] != null ||
          item['total'] != null) {
        itemNetTotal =
            double.tryParse(
              item['net_total']?.toString() ??
                  item['amount']?.toString() ??
                  item['total']?.toString() ??
                  '0',
            ) ??
            0;
      }
      if (itemNetTotal == 0) {
        itemNetTotal = (gross - discAmount) + gstAmount + furtherTaxVal;
      }

      tableRows.add(
        pw.TableRow(
          children: [
            _buildHassanCell(idx.toString()),
            _buildHassanCell(name.toString(), align: pw.TextAlign.left),
            _buildHassanCell(batch.toString()),
            _buildHassanCell(qty.toStringAsFixed(0)),
            _buildHassanCell(bonus.toStringAsFixed(0)),
            _buildHassanCell(
              tpRate.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _buildHassanCell(
              gross.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _buildHassanCell(
              discPercent.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _buildHassanCell(
              gstPercent.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _buildHassanCell(
              furtherTaxVal.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
            _buildHassanCell(
              itemNetTotal.toStringAsFixed(2),
              align: pw.TextAlign.right,
            ),
          ],
        ),
      );
    }

    final defaultCompany = items.isNotEmpty
        ? (items.first['company'] ??
                  items.first['company_name'] ??
                  items.first['category'] ??
                  'NUTRABIOTIC PHARMA')
              .toString()
        : 'NUTRABIOTIC PHARMA';

    tableRows.add(
      pw.TableRow(
        children: [
          _buildHassanCell(''),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: pw.Text(
              defaultCompany.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                decoration: pw.TextDecoration.underline,
              ),
            ),
          ),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
          _buildHassanCell(''),
        ],
      ),
    );

    final grossAmount =
        double.tryParse(invoice['gross_amount']?.toString() ?? '') ??
        calcGrossAmount;
    final discountDetails = _getDiscountDetails(invoice, items);
    final discountLabel = discountDetails['label'] as String;
    final discount =
        double.tryParse(invoice['discount']?.toString() ?? '') ?? calcDiscount;
    final salesTax =
        double.tryParse(
          invoice['sales_tax']?.toString() ?? invoice['tax']?.toString() ?? '',
        ) ??
        calcSalesTax;
    final furtherTax =
        double.tryParse(invoice['further_tax']?.toString() ?? '') ??
        calcFurtherTax;
    final total =
        double.tryParse(
          invoice['total']?.toString() ?? invoice['subtotal']?.toString() ?? '',
        ) ??
        (grossAmount - discount + salesTax + furtherTax);
    final advanceTax =
        double.tryParse(invoice['advance_tax']?.toString() ?? '') ??
        (invoice['advance_tax_percent'] != null
            ? total *
                  (double.tryParse(invoice['advance_tax_percent'].toString()) ??
                      0) /
                  100
            : 0.0);
    final netTotalVal =
        double.tryParse(invoice['net_total']?.toString() ?? '') ??
        (total + advanceTax);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          fontFallback: fallbackFonts,
        ),
        build: (pw.Context ctx) {
          return [
            // Top Company Information Header
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  businessName,
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#000080'),
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  businessSubtitle,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 1),
                pw.Text(
                  businessAddress,
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Phone # $businessPhone',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                pw.Text(
                  'Email: $businessEmail',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ],
            ),
            pw.SizedBox(height: 6),

            // Center INVOICE Title Box
            pw.Center(
              child: pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 3,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(width: 1, color: PdfColors.black),
                ),
                child: pw.Text(
                  'INVOICE',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 13,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 8),

            // Middle Boxes: Left (Customer) & Right (Date / Salesman / Summary)
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 5,
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        width: 0.8,
                        color: PdfColors.grey800,
                      ),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.fromLTRB(8, 4, 8, 4),
                          child: pw.Text(
                            '—Customer—',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontWeight: pw.FontWeight.bold,
                              fontStyle: pw.FontStyle.italic,
                            ),
                          ),
                        ),
                        pw.Divider(
                          height: 1,
                          thickness: 0.5,
                          color: PdfColors.grey600,
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Column(
                            children: [
                              _buildHassanInfoRow(
                                'INVOICE NO',
                                invoiceNo.toString(),
                              ),
                              _buildHassanInfoRow('CODE', partyCode),
                              _buildHassanInfoRow('NAME', partyName),
                              _buildHassanInfoRow('ADDRESS', partyAddress),
                              _buildHassanInfoRow('PHONE #', partyPhone),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Expanded(
                  flex: 4,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Container(
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(
                            width: 0.8,
                            color: PdfColors.grey800,
                          ),
                        ),
                        child: pw.Column(
                          children: [
                            _buildHassanRightRow('DATE', dateStr),
                            if (InvoiceTemplateConfig.showSalesmanInInvoice)
                              _buildHassanRightRow('S/MAN.CODE', salesman),
                            _buildHassanRightRow('Summary #', summaryNo),
                            _buildHassanRightRow('C.N.I.C. NO.', partyCnic),
                            _buildHassanRightRow('NAME', ''),
                            _buildHassanRightRow('STRN NO.', partyStrn),
                            _buildHassanRightRow(
                              'N.T.N NO.',
                              partyNtn,
                              isLast: true,
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Page: 1 / 1',
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 10),

            // Items Table
            pw.Table(
              border: pw.TableBorder.all(width: 0.5, color: PdfColors.black),
              columnWidths: hassanColumnWidths,
              children: tableRows,
            ),
            pw.SizedBox(height: 12),

            // Footer Section: Warranty (Left) & Summary Table (Right)
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 5,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'WARRANTY :-',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Form 2 A (see rules 19 & 30). Warranty under section 23 (1) of drug Act 1976\n$ownerName being a person resident in Pakistan carrying business at Above Address\nunder the name of $businessName do hereby give this Warranty that the drug contained\nin this invoice,described as sold by us Do not contravene in any way the provision of section\n23 of Drug Act 1976.',
                        style: const pw.TextStyle(
                          fontSize: 7.5,
                          color: PdfColors.grey800,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        'Note:-',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 9,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'This warranty does not apply Ayurveda,Unani,Cosmeceuticals,\nNutraceuticals,Homeopathic,biochemic system of medicine and\nGeneral items.If any mentiond inthis cash memo/invoice.',
                        style: const pw.TextStyle(
                          fontSize: 7.5,
                          color: PdfColors.grey800,
                        ),
                      ),
                      pw.SizedBox(height: 12),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'FOR     : $businessName',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 9.5,
                            ),
                          ),
                          pw.Text(
                            '(نوٹ:- ایکسپائری کی اطلاع 6 ماہ قبل بل یا بیچ نمبر کے ساتھ دیں)',
                            style: pw.TextStyle(
                              font: urduFont ?? font,
                              fontFallback: fallbackFonts,
                              fontSize: 9,
                            ),
                            textDirection: pw.TextDirection.rtl,
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 28),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'Received:',
                            style: pw.TextStyle(
                              fontSize: 10,
                              fontStyle: pw.FontStyle.italic,
                            ),
                          ),
                          pw.SizedBox(height: 22),
                          pw.Container(
                            width: 140,
                            decoration: const pw.BoxDecoration(
                              border: pw.Border(
                                bottom: pw.BorderSide(
                                  width: 0.5,
                                  color: PdfColors.grey600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  flex: 4,
                  child: pw.Container(
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(width: 1, color: PdfColors.black),
                    ),
                    child: pw.Column(
                      children: [
                        _buildHassanSummaryRow('Gross Amount', grossAmount),
                        if (InvoiceTemplateConfig.showProductDiscount)
                          _buildHassanSummaryRow(discountLabel, discount),
                        _buildHassanSummaryRow('Sales Tax', salesTax),
                        _buildHassanSummaryRow('Further Tax', furtherTax),
                        _buildHassanSummaryRow('Total', total),
                        _buildHassanSummaryRow(
                          'Advance Tax Under\nSection (236H)=2.50%',
                          advanceTax,
                        ),
                        _buildHassanSummaryRow(
                          'Net Total',
                          netTotalVal,
                          isBold: true,
                          borderTop: true,
                        ),
                        if (invoice.containsKey('previous_balance') &&
                            InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                          _buildHassanSummaryRow(
                            'Previous Balance',
                            invoice['previous_balance'],
                          ),
                        if (invoice.containsKey('received') ||
                            invoice.containsKey('previous_balance'))
                          _buildHassanSummaryRow(
                            'Received Amount',
                            invoice['received'] ?? 0,
                          ),
                        if (InvoiceTemplateConfig.showPreviousBalanceInInvoice)
                          _buildHassanSummaryRow(
                            'Current Balance',
                            invoice['current_balance'] ??
                                (netTotalVal +
                                    (double.tryParse(
                                          invoice['previous_balance']
                                                  ?.toString() ??
                                              '0',
                                        ) ??
                                        0) -
                                    (double.tryParse(
                                          invoice['received']?.toString() ??
                                              '0',
                                        ) ??
                                        0)),
                            isBold: true,
                            borderTop: true,
                          )
                        else if ((netTotalVal -
                                (double.tryParse(
                                        invoice['received']?.toString() ??
                                            '0') ??
                                    0)) >
                            0.01)
                          _buildHassanSummaryRow(
                            'Balance Due',
                            netTotalVal -
                                (double.tryParse(
                                        invoice['received']?.toString() ??
                                            '0') ??
                                    0),
                            isBold: true,
                            borderTop: true,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ];
        },
      ),
    );

    await _handleOutput(
      pdf,
      share,
      "Invoice_${invoiceNo.toString().replaceAll('/', '-')}",
      context: context,
    );
  }

  static pw.Widget _buildHassanInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 75,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(value, style: const pw.TextStyle(fontSize: 8.5)),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildHassanRightRow(
    String label,
    String value, {
    bool isLast = false,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        border: isLast
            ? null
            : const pw.Border(
                bottom: pw.BorderSide(width: 0.5, color: PdfColors.grey600),
              ),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 75,
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                right: pw.BorderSide(width: 0.5, color: PdfColors.grey600),
              ),
            ),
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 3,
              ),
              child: pw.Text(value, style: const pw.TextStyle(fontSize: 8)),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildHassanHeaderCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  static pw.Widget _buildHassanCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      child: pw.Text(
        text,
        textAlign: align,
        style: const pw.TextStyle(fontSize: 7.5),
      ),
    );
  }

  static pw.Widget _buildHassanSummaryRow(
    String label,
    dynamic amount, {
    bool isBold = false,
    bool borderTop = false,
  }) {
    final valStr = (double.tryParse(amount?.toString() ?? '0') ?? 0)
        .toStringAsFixed(2);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        border: borderTop
            ? const pw.Border(
                top: pw.BorderSide(width: 0.8, color: PdfColors.black),
              )
            : null,
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: isBold ? 9.5 : 8.5,
                fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.Text(
            valStr,
            style: pw.TextStyle(
              fontSize: isBold ? 9.5 : 8.5,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  /* ========================= CUSTOMER RECOVERY SHEET PDF ========================= */
  static Future<void> generateCustomerRecoverySheet({
    BuildContext? context,
    required List<Map<String, dynamic>> customers,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    // 1. Get business info
    final activeBusinessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(activeBusinessId);
    final business = await BusinessDao.getById(activeBusinessId);
    final businessName =
        settings?['name'] ?? business?['name'] ?? 'AL HAQ TRADERS';
    final businessPhone = settings?['phone'] ?? '';
    final businessAddress = settings?['address'] ?? '';

    // 2. Filter customers with pending balance > 0
    final recoveryList = customers.where((c) {
      final total = (c['total_amount'] as num?)?.toDouble() ?? 0.0;
      final settled = (c['settled_amount'] as num?)?.toDouble() ?? 0.0;
      final pending = total - settled;
      return pending > 0;
    }).toList();

    double grandTotalPending = 0.0;
    for (final c in recoveryList) {
      final total = (c['total_amount'] as num?)?.toDouble() ?? 0.0;
      final settled = (c['settled_amount'] as num?)?.toDouble() ?? 0.0;
      grandTotalPending += (total - settled);
    }

    final nowStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // HEADER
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
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (businessAddress.isNotEmpty)
                      pw.Text(
                        businessAddress,
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    if (businessPhone.isNotEmpty)
                      pw.Text(
                        'Phone: $businessPhone',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'RECOVERY SHEET',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Date: $nowStr',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 16),

            // TABLE
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(25), // S.No
                1: const pw.FixedColumnWidth(35), // CODE (ID)
                2: const pw.FlexColumnWidth(3.0), // Customer Name
                3: const pw.FlexColumnWidth(2.0), // Address
                4: const pw.FlexColumnWidth(1.5), // Debit (Balance)
                5: const pw.FlexColumnWidth(1.0), // Rec 1
                6: const pw.FlexColumnWidth(1.0), // Rec 2
                7: const pw.FlexColumnWidth(1.0), // Rec 3
                8: const pw.FlexColumnWidth(1.2), // Sign
              },
              children: [
                // TABLE HEADER
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _recoveryCell('S.#', isHeader: true),
                    _recoveryCell('CODE', isHeader: true),
                    _recoveryCell('COMPANY NAME', isHeader: true),
                    _recoveryCell('ADDRESS', isHeader: true),
                    _recoveryCell('DEBIT', isHeader: true, alignRight: true),
                    _recoveryCell('REC 1', isHeader: true),
                    _recoveryCell('REC 2', isHeader: true),
                    _recoveryCell('REC 3', isHeader: true),
                    _recoveryCell('SIGN', isHeader: true),
                  ],
                ),
                // DATA ROWS
                for (int i = 0; i < recoveryList.length; i++)
                  () {
                    final c = recoveryList[i];
                    final total =
                        (c['total_amount'] as num?)?.toDouble() ?? 0.0;
                    final settled =
                        (c['settled_amount'] as num?)?.toDouble() ?? 0.0;
                    final pending = total - settled;
                    final code = c['id']?.toString() ?? '-';
                    final name = c['name']?.toString() ?? '-';
                    final address = c['address']?.toString() ?? '-';
                    return pw.TableRow(
                      children: [
                        _recoveryCell('${i + 1}'),
                        _recoveryCell(code),
                        _recoveryCell(name),
                        _recoveryCell(address),
                        _recoveryCell(
                          'Rs ${CurrencyFormatter.format(pending)}',
                          alignRight: true,
                        ),
                        _recoveryCell(''), // Rec 1
                        _recoveryCell(''), // Rec 2
                        _recoveryCell(''), // Rec 3
                        _recoveryCell(''), // Sign
                      ],
                    );
                  }(),
                // TOTAL ROW
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                  children: [
                    _recoveryCell(''), // S.#
                    _recoveryCell(''), // CODE
                    _recoveryCell(
                      'TOTAL RECEIVABLE',
                      isHeader: true,
                    ), // COMPANY NAME
                    _recoveryCell(''), // ADDRESS
                    _recoveryCell(
                      'Rs ${CurrencyFormatter.format(grandTotalPending)}',
                      isHeader: true,
                      alignRight: true,
                    ), // DEBIT
                    _recoveryCell(''), // REC 1
                    _recoveryCell(''), // REC 2
                    _recoveryCell(''), // REC 3
                    _recoveryCell(''), // SIGN
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Customers: ${recoveryList.length}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Recovery Man Signature: _______________________',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
          ];
        },
      ),
    );

    await _handleOutput(
      pdf,
      share,
      'Recovery_Sheet_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.pdf',
      context: context,
    );
  }

  static pw.Widget _recoveryCell(
    String text, {
    bool isHeader = false,
    bool alignRight = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: isHeader ? 8 : 7.5,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static Map<String, dynamic> _getDiscountDetails(
    Map<String, dynamic> invoice,
    List<Map<String, dynamic>> items,
  ) {
    double subtotal = 0.0;
    for (var item in items) {
      final qty = double.tryParse(item['quantity']?.toString() ?? '0') ?? 0.0;
      final price = double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
      subtotal += qty * price;
    }
    final total = double.tryParse(invoice['total']?.toString() ?? '0') ?? 0.0;

    double totalDiscount =
        double.tryParse(invoice['discount']?.toString() ?? '0') ?? 0.0;
    if (totalDiscount == 0.0 && subtotal > total) {
      totalDiscount = subtotal - total;
    }

    double discountPercent =
        double.tryParse(invoice['discount_percent']?.toString() ?? '0') ?? 0.0;
    if (discountPercent == 0.0 && invoice['discount_type'] == 'percent') {
      discountPercent =
          double.tryParse(invoice['discount_value']?.toString() ?? '0') ?? 0.0;
    }
    if (discountPercent == 0.0 && subtotal > 0 && totalDiscount > 0) {
      discountPercent = (totalDiscount / subtotal) * 100;
    }

    String discountLabel = 'Discount';
    if (discountPercent > 0) {
      double roundedPercent = double.parse(discountPercent.toStringAsFixed(2));
      String formattedPercent = roundedPercent == roundedPercent.toInt()
          ? roundedPercent.toInt().toString()
          : roundedPercent.toStringAsFixed(2);
      discountLabel = 'Discount ($formattedPercent%)';
    }

    return {
      'amount': totalDiscount,
      'label': discountLabel,
      'subtotal': subtotal,
    };
  }

  /* ========================= DAILY RECOVERY REPORT PDF ========================= */
  static Future<void> generateDailyRecoveryReportPdf({
    BuildContext? context,
    required DateTimeRange dateRange,
    required List<Map<String, dynamic>> recoveries,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    // 1. Get business info
    final activeBusinessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(activeBusinessId);
    final business = await BusinessDao.getById(activeBusinessId);
    final businessName =
        settings?['name'] ?? business?['name'] ?? 'AL HAQ TRADERS';
    final businessPhone = settings?['phone'] ?? '';
    final businessAddress = settings?['address'] ?? '';

    final startStr = DateFormat('dd MMM yyyy').format(dateRange.start);
    final endStr = DateFormat('dd MMM yyyy').format(dateRange.end);
    final dateStr = startStr == endStr ? startStr : '$startStr to $endStr';
    double totalRecovered = 0;
    for (var r in recoveries) {
      totalRecovered += (r['total'] as num?)?.toDouble() ?? 0.0;
    }

    final englishFontData = await rootBundle.load("assets/fonts/Roboto-Regular.ttf");
    final englishTtf = pw.Font.ttf(englishFontData);
    
    pw.Font? _fallback;
    try {
      _fallback = pw.Font.ttf(
        await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
      );
    } catch (_) {}
    final _fallbackList = _fallback != null ? [_fallback] : <pw.Font>[];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        theme: pw.ThemeData.withFont(
          base: englishTtf,
          fontFallback: _fallbackList,
        ),
        build: (pw.Context context) {
          return [
            // HEADER
            
            // Title & Date
            // HEADER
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
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (businessAddress.isNotEmpty)
                      pw.Text(
                        businessAddress,
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    if (businessPhone.isNotEmpty)
                      pw.Text(
                        'Phone: $businessPhone',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'DAILY RECOVERY REPORT',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Date: $dateStr',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 16),
            pw.SizedBox(height: 20),

            // TABLE
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(25), // S.No
                1: const pw.FixedColumnWidth(70), // DATE/TIME
                2: const pw.FlexColumnWidth(3.0), // CUSTOMER NAME
                3: const pw.FlexColumnWidth(1.5), // PREV BAL
                4: const pw.FlexColumnWidth(1.5), // RECEIVED
                5: const pw.FlexColumnWidth(1.5), // LEFT BAL
                6: const pw.FlexColumnWidth(1.5), // SIGN
              },
              children: [
                // TABLE HEADER
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _recoveryCell('S.#', isHeader: true),
                    _recoveryCell('DATE/TIME', isHeader: true),
                    _recoveryCell('CUSTOMER NAME', isHeader: true),
                    _recoveryCell('PREV BAL', isHeader: true, alignRight: true),
                    _recoveryCell('RECEIVED', isHeader: true, alignRight: true),
                    _recoveryCell('LEFT BAL', isHeader: true, alignRight: true),
                    _recoveryCell('SIGN', isHeader: true),
                  ],
                ),
                // DATA ROWS
                for (int i = 0; i < recoveries.length; i++)
                  () {
                    final r = recoveries[i];
                    final dtStr = (r['payment_date'] ?? r['created_at'])?.toString() ?? '';
                    String timeStr = '';
                    if (dtStr.isNotEmpty) {
                      try {
                        final dt = DateTime.parse(dtStr).toLocal();
                        if (dt.hour == 0 && dt.minute == 0) {
                          timeStr = DateFormat('dd MMM yyyy').format(dt);
                        } else {
                          timeStr = DateFormat('dd MMM, hh:mm a').format(dt);
                        }
                      } catch (_) {
                        timeStr = dtStr.length >= 10 ? dtStr.substring(0, 10) : dtStr;
                      }
                    }
                    
                    final partyName = r['party_name']?.toString() ?? 'Unknown';
                    final prevBal = (r['previous_balance'] as num?)?.toDouble() ?? 0.0;
                    final amount = (r['total'] as num?)?.toDouble() ?? 0.0;
                    final currentBal = (r['current_balance'] as num?)?.toDouble() ?? 0.0;

                    return pw.TableRow(
                      children: [
                        _recoveryCell('${i + 1}'),
                        _recoveryCell(timeStr),
                        _recoveryCell(partyName),
                        _recoveryCell(
                          'Rs ${CurrencyFormatter.format(prevBal)}',
                          alignRight: true,
                        ),
                        _recoveryCell(
                          'Rs ${CurrencyFormatter.format(amount)}',
                          alignRight: true,
                        ),
                        _recoveryCell(
                          'Rs ${CurrencyFormatter.format(currentBal)}',
                          alignRight: true,
                        ),
                        _recoveryCell(''), // Sign
                      ],
                    );
                  }(),
                // TOTAL ROW
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                  children: [
                    _recoveryCell(''), // S.#
                    _recoveryCell(''), // TIME
                    _recoveryCell(
                      'TOTAL RECOVERED',
                      isHeader: true,
                    ), // CUSTOMER NAME
                    _recoveryCell(''), // PREV BAL
                    _recoveryCell(
                      'Rs ${CurrencyFormatter.format(totalRecovered)}',
                      isHeader: true,
                      alignRight: true,
                    ), // RECEIVED
                    _recoveryCell(''), // LEFT BAL
                    _recoveryCell(''), // SIGN
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 40),
            
            // Signatures
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    pw.Container(width: 100, height: 1, color: PdfColors.black),
                    pw.SizedBox(height: 4),
                    pw.Text('Prepared By', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Container(width: 100, height: 1, color: PdfColors.black),
                    pw.SizedBox(height: 4),
                    pw.Text('Checked By', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    await _handleOutput(
      pdf,
      share,
      'Daily_Recovery_$dateStr.pdf',
      context: context,
    );
  }

  static Future<void> generateSalesmanCustomerReportPdf({
    required String salesman,
    required List<Map<String, dynamic>> customers,
    bool share = false,
    BuildContext? context,
  }) async {
    final pdf = pw.Document();
    
    final businessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    
    final bName = settings?['business_name']?.toString() ?? 'Business Name';
    final bPhone = settings?['phone']?.toString() ?? '';
    final bAddress = settings?['address']?.toString() ?? '';
    final bLogoStr = settings?['logo']?.toString() ?? '';
    
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    
    double totalSale = 0.0;
    double totalReceived = 0.0;
    double totalBalance = 0.0;

    for (final c in customers) {
      final sale = (c['total_sale'] as num?)?.toDouble() ?? 0.0;
      final received = (c['received_amount'] as num?)?.toDouble() ?? 0.0;
      final balance = sale - received;
      
      totalSale += sale;
      totalReceived += received;
      totalBalance += balance;
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context ctx) {
          return [
            // HEADER
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      bName,
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    if (bPhone.isNotEmpty) pw.Text('Phone: $bPhone'),
                    if (bAddress.isNotEmpty) pw.Text('Address: $bAddress'),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'SALESMAN REPORT',
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Text('Salesman: $salesman', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
                    pw.Text('Date: $dateStr'),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),

            // TABLE
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(30), // S.No
                1: const pw.FlexColumnWidth(3.0), // CUSTOMER NAME
                2: const pw.FlexColumnWidth(1.5), // PHONE
                3: const pw.FlexColumnWidth(1.5), // TOTAL SALE
                4: const pw.FlexColumnWidth(1.5), // RECEIVED
                5: const pw.FlexColumnWidth(1.5), // BALANCE
              },
              children: [
                // TABLE HEADER
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _recoveryCell('S.#', isHeader: true),
                    _recoveryCell('CUSTOMER NAME', isHeader: true),
                    _recoveryCell('PHONE', isHeader: true),
                    _recoveryCell('TOTAL SALE', isHeader: true, alignRight: true),
                    _recoveryCell('RECEIVED', isHeader: true, alignRight: true),
                    _recoveryCell('BALANCE', isHeader: true, alignRight: true),
                  ],
                ),
                // DATA ROWS
                for (int i = 0; i < customers.length; i++)
                  () {
                    final c = customers[i];
                    final name = c['customer_name']?.toString() ?? '-';
                    final phone = c['customer_phone']?.toString() ?? '-';
                    final sale = (c['total_sale'] as num?)?.toDouble() ?? 0.0;
                    final received = (c['received_amount'] as num?)?.toDouble() ?? 0.0;
                    final balance = sale - received;

                    return pw.TableRow(
                      children: [
                        _recoveryCell('${i + 1}'),
                        _recoveryCell(name),
                        _recoveryCell(phone),
                        _recoveryCell('Rs ${CurrencyFormatter.format(sale)}', alignRight: true),
                        _recoveryCell('Rs ${CurrencyFormatter.format(received)}', alignRight: true),
                        _recoveryCell('Rs ${CurrencyFormatter.format(balance)}', alignRight: true),
                      ],
                    );
                  }(),
                // TOTAL ROW
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                  children: [
                    _recoveryCell(''), // S.#
                    _recoveryCell('TOTAL', isHeader: true), // CUSTOMER NAME
                    _recoveryCell(''), // PHONE
                    _recoveryCell('Rs ${CurrencyFormatter.format(totalSale)}', isHeader: true, alignRight: true),
                    _recoveryCell('Rs ${CurrencyFormatter.format(totalReceived)}', isHeader: true, alignRight: true),
                    _recoveryCell('Rs ${CurrencyFormatter.format(totalBalance)}', isHeader: true, alignRight: true),
                  ],
                ),
              ],
            ),
          ];
        },
      ),
    );

    final cleanSalesmanName = salesman.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    await _handleOutput(
      pdf,
      share,
      'Salesman_Report_$cleanSalesmanName.pdf',
      context: context,
    );
  }
  static Future<void> generateSupplierStockPdf({
    required Map<String, dynamic> party,
    required List<Map<String, dynamic>> stockData,
    required BuildContext context,
    bool share = false,
  }) async {
    final activeBusinessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(activeBusinessId);
    final business = await BusinessDao.getById(activeBusinessId);
    final businessName = settings?['name'] ?? business?['name'] ?? 'AL HAQ TRADERS';
    final businessAddress = settings?['address']?.toString() ?? '';
    final businessPhone = settings?['phone']?.toString() ?? '';

    final pdf = pw.Document();
    final partyName = party['name']?.toString() ?? 'Supplier';
    final nowStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // HEADER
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
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (businessAddress.isNotEmpty)
                      pw.Text(
                        businessAddress,
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    if (businessPhone.isNotEmpty)
                      pw.Text(
                        'Phone: $businessPhone',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'SUPPLIER STOCK REPORT',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Supplier: $partyName',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.black,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Date: $nowStr',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 16),
            pw.Divider(),
            pw.SizedBox(height: 16),

            // TABLE
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(30), // S.No
                1: const pw.FlexColumnWidth(3.0), // PRODUCT NAME
                2: const pw.FlexColumnWidth(1.0), // UNIT
                3: const pw.FlexColumnWidth(1.2), // PURCHASED
                4: const pw.FlexColumnWidth(1.2), // SYSTEM STOCK
              },
              children: [
                // TABLE HEADER
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _recoveryCell('S.#', isHeader: true),
                    _recoveryCell('PRODUCT NAME', isHeader: true),
                    _recoveryCell('UNIT', isHeader: true),
                    _recoveryCell('PURCHASED', isHeader: true, alignRight: true),
                    _recoveryCell('SYSTEM STOCK', isHeader: true, alignRight: true),
                  ],
                ),
                // DATA ROWS
                for (int i = 0; i < stockData.length; i++)
                  () {
                    final item = stockData[i];
                    return pw.TableRow(
                      children: [
                        _recoveryCell('${i + 1}'),
                        _recoveryCell(item['product_name']?.toString() ?? ''),
                        _recoveryCell(item['unit']?.toString() ?? ''),
                        _recoveryCell(
                          (item['total_bought'] as num).toStringAsFixed(2),
                          alignRight: true,
                        ),
                        _recoveryCell(
                          (item['current_stock'] as num).toStringAsFixed(2),
                          alignRight: true,
                        ),
                      ],
                    );
                  }(),
              ],
            ),

            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Products: ${stockData.length}',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Signature: _______________________',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ],
            ),
          ];
        },
      ),
    );

    final safeName = partyName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    await _handleOutput(pdf, share, 'SupplierStock_$safeName.pdf', context: context);
  }

  static Future<void> generateSupplierBatchReportPdf({
    required Map<String, dynamic> party,
    required List<Map<String, dynamic>> reportData,
    required String periodLabel,
    required BuildContext context,
    bool share = false,
  }) async {
    final activeBusinessId = await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(activeBusinessId);
    final business = await BusinessDao.getById(activeBusinessId);
    final businessName = settings?['name'] ?? business?['name'] ?? 'AL HAQ TRADERS';
    final businessAddress = settings?['address']?.toString() ?? '';
    final businessPhone = settings?['phone']?.toString() ?? '';

    final pdf = pw.Document();
    final partyName = party['name']?.toString() ?? 'Supplier';
    final partyPhone = party['phone']?.toString() ?? '';
    final nowStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    final Set<String> distinctBatches = {};
    double totalQuantity = 0.0;
    double grandTotalAmount = 0.0;

    for (final item in reportData) {
      final batchNo = item['container_batch']?.toString().trim() ?? '';
      if (batchNo.isNotEmpty && batchNo != '-') {
        distinctBatches.add(batchNo);
      } else {
        final bId = item['batch_id']?.toString() ?? item['transaction_id']?.toString() ?? '';
        distinctBatches.add(bId);
      }
      totalQuantity += (item['quantity'] as num?)?.toDouble() ?? 0.0;
      grandTotalAmount += (item['total_price'] as num?)?.toDouble() ?? 0.0;
    }

    pw.Widget cell(
      String text, {
      bool isHeader = false,
      bool alignRight = false,
      bool isBold = false,
      double fontSize = 8,
      PdfColor? color,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: pw.Text(
          text,
          textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: isHeader || isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? (isHeader ? PdfColors.black : PdfColors.grey900),
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return [
            // HEADER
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
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (businessAddress.isNotEmpty)
                      pw.Text(
                        businessAddress,
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    if (businessPhone.isNotEmpty)
                      pw.Text(
                        'Phone: $businessPhone',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'SUPPLIER BATCH REPORT',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Supplier: $partyName',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                      ),
                    ),
                    if (partyPhone.isNotEmpty)
                      pw.Text(
                        'Contact: $partyPhone',
                        style: const pw.TextStyle(
                          fontSize: 8,
                          color: PdfColors.grey700,
                        ),
                      ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Period: $periodLabel',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.Text(
                      'Generated: $nowStr',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Divider(),
            pw.SizedBox(height: 8),

            // SUMMARY CARDS ROW
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Total Batches', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('${distinctBatches.length}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    ],
                  ),
                  pw.Container(height: 20, width: 0.5, color: PdfColors.grey400),
                  pw.Column(
                    children: [
                      pw.Text('Total Quantity', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text(totalQuantity.toStringAsFixed(2), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    ],
                  ),
                  pw.Container(height: 20, width: 0.5, color: PdfColors.grey400),
                  pw.Column(
                    children: [
                      pw.Text('Total Purchases', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('Rs ${CurrencyFormatter.format(grandTotalAmount)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),

            // TABLE
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
              columnWidths: {
                0: const pw.FixedColumnWidth(24), // S.No
                1: const pw.FlexColumnWidth(1.2), // Date
                2: const pw.FlexColumnWidth(1.4), // Batch / Container
                3: const pw.FlexColumnWidth(2.6), // Product
                4: const pw.FlexColumnWidth(1.0), // Qty
                5: const pw.FlexColumnWidth(1.1), // Unit Price
                6: const pw.FlexColumnWidth(1.3), // Total Price
              },
              children: [
                // TABLE HEADER
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    cell('S.#', isHeader: true),
                    cell('DATE', isHeader: true),
                    cell('CONTAINER / BATCH', isHeader: true),
                    cell('PRODUCT NAME', isHeader: true),
                    cell('QTY', isHeader: true, alignRight: true),
                    cell('UNIT PRICE', isHeader: true, alignRight: true),
                    cell('TOTAL (RS)', isHeader: true, alignRight: true),
                  ],
                ),
                // DATA ROWS
                for (int i = 0; i < reportData.length; i++)
                  () {
                    final item = reportData[i];
                    final rawDate = item['transaction_date']?.toString() ?? '';
                    String formattedDate = rawDate;
                    if (rawDate.isNotEmpty) {
                      try {
                        formattedDate = DateFormat('dd-MM-yyyy').format(DateTime.parse(rawDate));
                      } catch (_) {}
                    }

                    final containerBatch = item['container_batch']?.toString() ?? '-';
                    final productName = item['product_name']?.toString() ?? '';
                    final qty = (item['quantity'] as num?)?.toDouble() ?? 0.0;
                    final unit = item['unit']?.toString() ?? '';
                    final qtyStr = unit.isNotEmpty ? '${qty.toStringAsFixed(2)} $unit' : qty.toStringAsFixed(2);
                    final unitPrice = (item['unit_price'] as num?)?.toDouble() ?? 0.0;
                    final totalPrice = (item['total_price'] as num?)?.toDouble() ?? 0.0;

                    return pw.TableRow(
                      children: [
                        cell('${i + 1}'),
                        cell(formattedDate),
                        cell(containerBatch),
                        cell(productName),
                        cell(qtyStr, alignRight: true),
                        cell(unitPrice.toStringAsFixed(2), alignRight: true),
                        cell(totalPrice.toStringAsFixed(2), alignRight: true, isBold: true),
                      ],
                    );
                  }(),
                // TOTAL FOOTER ROW
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                  children: [
                    cell(''),
                    cell(''),
                    cell('TOTAL', isHeader: true),
                    cell(''),
                    cell(totalQuantity.toStringAsFixed(2), isHeader: true, alignRight: true),
                    cell(''),
                    cell('Rs ${grandTotalAmount.toStringAsFixed(2)}', isHeader: true, alignRight: true),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 24),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Total Records: ${reportData.length}',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  'Signature: _______________________',
                  style: const pw.TextStyle(fontSize: 8),
                ),
              ],
            ),
          ];
        },
      ),
    );

    final safeName = partyName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (context.mounted) {
      await _handleOutput(pdf, share, 'SupplierBatchReport_$safeName.pdf', context: context);
    }
  }

  /// =========================================================
  /// GENERATE INVESTOR FINANCIAL & STOCK REPORT PDF
  /// =========================================================
  static Future<void> generateInvestorReportPdf({
    required BuildContext context,
    required Map<String, dynamic> investor,
    required Map<String, dynamic> summary,
    required List<Map<String, dynamic>> transactions,
    required List<Map<String, dynamic>> products,
    required String dateRangeLabel,
    bool share = false,
  }) async {
    final pdf = pw.Document();

    final activeBizId = await UserDao.getActiveBusinessId();
    final business = await BusinessDao.getById(activeBizId);
    final settings = await BusinessSettingsDao.getSettings(activeBizId);

    final bizName = business?['name']?.toString().toUpperCase() ?? 'BUSINESS NAME';
    final bizPhone = settings?['phone']?.toString() ?? '';
    final bizAddress = settings?['address']?.toString() ?? '';

    final investorName = investor['name']?.toString() ?? 'Investor';
    final investorPhone = investor['phone']?.toString() ?? '';

    final totalInvested = (summary['total_invested'] as num?)?.toDouble() ?? 0.0;
    final totalProfit = (summary['total_profit'] as num?)?.toDouble() ?? 0.0;
    final totalWithdrawal = (summary['total_withdrawal'] as num?)?.toDouble() ?? 0.0;
    final totalLoss = (summary['total_loss'] as num?)?.toDouble() ?? 0.0;
    final currentBalance = (summary['closing_balance'] ?? summary['net_balance'] ?? summary['current_balance'] as num?)?.toDouble() ?? 0.0;

    final nowStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    pw.Widget cell(
      String text, {
      bool isHeader = false,
      bool alignRight = false,
      bool isBold = false,
      PdfColor? textColor,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: pw.Text(
          text,
          textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
          style: pw.TextStyle(
            fontSize: isHeader ? 8 : 7.5,
            fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: textColor ?? (isHeader ? PdfColors.black : PdfColors.grey900),
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context ctx) {
          return [
            // HEADER
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      bizName,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue900,
                      ),
                    ),
                    if (bizAddress.isNotEmpty)
                      pw.Text(
                        bizAddress,
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                    if (bizPhone.isNotEmpty)
                      pw.Text(
                        'Phone: $bizPhone',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.blue800,
                        borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                      ),
                      child: pw.Text(
                        'INVESTOR FINANCIAL REPORT',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Investor: $investorName',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.black,
                      ),
                    ),
                    if (investorPhone.isNotEmpty)
                      pw.Text(
                        'Contact: $investorPhone',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                      ),
                    pw.Text(
                      'Period: $dateRangeLabel',
                      style: pw.TextStyle(
                        fontSize: 8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey800,
                      ),
                    ),
                    pw.Text(
                      'Generated: $nowStr',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ],
            ),
            pw.Divider(thickness: 1, color: PdfColors.blue900),
            pw.SizedBox(height: 6),

            // SUMMARY KPI CARDS
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Total Invested', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('Rs ${CurrencyFormatter.format(totalInvested)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                    ],
                  ),
                  pw.Container(height: 20, width: 0.5, color: PdfColors.grey400),
                  pw.Column(
                    children: [
                      pw.Text('Total Profit', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('Rs ${CurrencyFormatter.format(totalProfit)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.green800)),
                    ],
                  ),
                  pw.Container(height: 20, width: 0.5, color: PdfColors.grey400),
                  pw.Column(
                    children: [
                      pw.Text('Payback / Withdrawn', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('Rs ${CurrencyFormatter.format(totalWithdrawal + totalLoss)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.orange900)),
                    ],
                  ),
                  pw.Container(height: 20, width: 0.5, color: PdfColors.grey400),
                  pw.Column(
                    children: [
                      pw.Text('Current Net Balance', style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
                      pw.SizedBox(height: 2),
                      pw.Text('Rs ${CurrencyFormatter.format(currentBalance)}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: currentBalance >= 0 ? PdfColors.green900 : PdfColors.red900)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // SECTION 1: DATE-WISE TRANSACTIONS
            pw.Text(
              'TRANSACTION & LEDGER HISTORY',
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blue900,
              ),
            ),
            pw.SizedBox(height: 4),

            if (transactions.isEmpty)
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                child: pw.Text('No transactions found in this period.', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
              )
            else
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: {
                  0: const pw.FixedColumnWidth(22), // S.#
                  1: const pw.FlexColumnWidth(1.2), // Date
                  2: const pw.FlexColumnWidth(1.1), // Type
                  3: const pw.FlexColumnWidth(2.6), // Note / Ref
                  4: const pw.FlexColumnWidth(1.4), // Amount
                  5: const pw.FlexColumnWidth(1.4), // Balance
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      cell('S.#', isHeader: true),
                      cell('DATE', isHeader: true),
                      cell('TYPE', isHeader: true),
                      cell('NOTE / DESCRIPTION', isHeader: true),
                      cell('AMOUNT (RS)', isHeader: true, alignRight: true),
                      cell('BALANCE (RS)', isHeader: true, alignRight: true),
                    ],
                  ),
                  for (int i = 0; i < transactions.length; i++)
                    () {
                      final tx = transactions[i];
                      final rawDate = tx['transaction_date']?.toString() ?? tx['created_at']?.toString() ?? '';
                      String formattedDate = rawDate;
                      if (rawDate.isNotEmpty) {
                        try {
                          formattedDate = DateFormat('dd-MM-yyyy').format(DateTime.parse(rawDate));
                        } catch (_) {}
                      }

                      final type = tx['type']?.toString().toUpperCase() ?? 'DEPOSIT';
                      final note = tx['note']?.toString() ?? '-';
                      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                      final isPositive = type == 'DEPOSIT' || type == 'PROFIT';
                      final runningBal = (tx['running_balance'] as num?)?.toDouble() ?? 0.0;

                      return pw.TableRow(
                        children: [
                          cell('${i + 1}'),
                          cell(formattedDate),
                          cell(type, isBold: true, textColor: isPositive ? PdfColors.green800 : PdfColors.red800),
                          cell(note.isNotEmpty ? note : '-'),
                          cell('${isPositive ? '+' : '-'} ${CurrencyFormatter.format(amount)}', alignRight: true, isBold: true, textColor: isPositive ? PdfColors.green900 : PdfColors.red900),
                          cell(CurrencyFormatter.format(runningBal), alignRight: true),
                        ],
                      );
                    }(),
                ],
              ),

            pw.SizedBox(height: 16),

            // SECTION 2: PRODUCT-WISE BREAKDOWN
            if (products.isNotEmpty) ...[
              pw.Text(
                'PRODUCT & STOCK BATCH BREAKDOWN',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue900,
                ),
              ),
              pw.SizedBox(height: 4),

              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
                columnWidths: {
                  0: const pw.FixedColumnWidth(22), // S.#
                  1: const pw.FlexColumnWidth(1.2), // Batch
                  2: const pw.FlexColumnWidth(2.2), // Product
                  3: const pw.FlexColumnWidth(1.1), // Rec Qty
                  4: const pw.FlexColumnWidth(1.1), // Sold Qty
                  5: const pw.FlexColumnWidth(1.1), // Rem Qty
                  6: const pw.FlexColumnWidth(1.3), // Invested
                  7: const pw.FlexColumnWidth(1.3), // Sales
                  8: const pw.FlexColumnWidth(1.3), // Profit
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      cell('S.#', isHeader: true),
                      cell('BATCH', isHeader: true),
                      cell('PRODUCT', isHeader: true),
                      cell('REC QTY', isHeader: true, alignRight: true),
                      cell('SOLD', isHeader: true, alignRight: true),
                      cell('REMAIN', isHeader: true, alignRight: true),
                      cell('INVEST (RS)', isHeader: true, alignRight: true),
                      cell('SALES (RS)', isHeader: true, alignRight: true),
                      cell('PROFIT (RS)', isHeader: true, alignRight: true),
                    ],
                  ),
                  for (int i = 0; i < products.length; i++)
                    () {
                      final p = products[i];
                      final batchNo = p['container_no']?.toString() ?? '-';
                      final pName = p['product_name']?.toString() ?? '';
                      final unit = p['unit']?.toString() ?? '';
                      final recQty = (p['received_qty'] as num?)?.toDouble() ?? 0.0;
                      final soldQty = (p['sold_qty'] as num?)?.toDouble() ?? 0.0;
                      final remQty = (p['remaining_qty'] as num?)?.toDouble() ?? 0.0;
                      final investment = (p['total_investment'] as num?)?.toDouble() ?? 0.0;
                      final sales = (p['sales_revenue'] as num?)?.toDouble() ?? 0.0;
                      final profit = (p['realized_profit'] as num?)?.toDouble() ?? 0.0;

                      return pw.TableRow(
                        children: [
                          cell('${i + 1}'),
                          cell(batchNo),
                          cell(pName),
                          cell('${recQty.toStringAsFixed(1)} $unit', alignRight: true),
                          cell('${soldQty.toStringAsFixed(1)} $unit', alignRight: true),
                          cell('${remQty.toStringAsFixed(1)} $unit', alignRight: true),
                          cell(CurrencyFormatter.format(investment), alignRight: true),
                          cell(CurrencyFormatter.format(sales), alignRight: true),
                          cell(CurrencyFormatter.format(profit), alignRight: true, isBold: true, textColor: profit >= 0 ? PdfColors.green800 : PdfColors.red800),
                        ],
                      );
                    }(),
                  // TOTAL ROW
                  () {
                    double totRec = 0;
                    double totSold = 0;
                    double totRem = 0;
                    double totInv = 0;
                    double totSales = 0;
                    double totProf = 0;
                    for (var p in products) {
                      totRec += (p['received_qty'] as num?)?.toDouble() ?? 0;
                      totSold += (p['sold_qty'] as num?)?.toDouble() ?? 0;
                      totRem += (p['remaining_qty'] as num?)?.toDouble() ?? 0;
                      totInv += (p['total_investment'] as num?)?.toDouble() ?? 0;
                      totSales += (p['sales_revenue'] as num?)?.toDouble() ?? 0;
                      totProf += (p['realized_profit'] as num?)?.toDouble() ?? 0;
                    }
                    return pw.TableRow(
                      decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                      children: [
                        cell(''),
                        cell(''),
                        cell('TOTAL', isHeader: true),
                        cell(totRec.toStringAsFixed(1), isHeader: true, alignRight: true),
                        cell(totSold.toStringAsFixed(1), isHeader: true, alignRight: true),
                        cell(totRem.toStringAsFixed(1), isHeader: true, alignRight: true),
                        cell(CurrencyFormatter.format(totInv), isHeader: true, alignRight: true),
                        cell(CurrencyFormatter.format(totSales), isHeader: true, alignRight: true),
                        cell(CurrencyFormatter.format(totProf), isHeader: true, alignRight: true, textColor: totProf >= 0 ? PdfColors.green900 : PdfColors.red900),
                      ],
                    );
                  }(),
                ],
              ),
              pw.SizedBox(height: 14),
            ],

            pw.SizedBox(height: 12),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Verified by Management',
                  style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                ),
                pw.Text(
                  'Investor Signature: _______________________',
                  style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey800),
                ),
              ],
            ),
          ];
        },
      ),
    );

    final safeName = investorName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (context.mounted) {
      await _handleOutput(pdf, share, 'InvestorReport_$safeName.pdf', context: context);
    }
  }

  /* ========================= SALMAN MOBILE (BANNU) INVOICE PDF ========================= */
  static Future<void> generateSalmanMobileInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    dynamic settings,
    BuildContext? context,
  }) async {
    items = _mergeDuplicateItems(items);
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );
    final boldFont = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    pw.Font? condensedFont;
    try {
      condensedFont = pw.Font.ttf(
        await rootBundle.load("assets/fonts/Roboto_Condensed-Regular.ttf"),
      );
    } catch (_) {}

    pw.Font? urduFont;
    try {
      urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNastaliqUrduRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNastaliqUrdu-Regular.ttf'),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load(
            'assets/fonts/Noto_Nastaliq_Urdu/static/NotoNastaliqUrdu-Regular.ttf',
          ),
        );
      } catch (_) {}
    }

    final fallbackList = <pw.Font>[if (urduFont != null) urduFont];

    // Normalize party and one-time customer details
    final normalizedParty = Map<String, dynamic>.from(party);
    final rawCustomerDetails = invoice['customer_details'];
    if (rawCustomerDetails != null && rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final Map<String, dynamic> walkin = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        if (walkin['name'] != null && walkin['name'].toString().trim().isNotEmpty) {
          normalizedParty['name'] = walkin['name'].toString().trim();
        }
        if (walkin['father_name'] != null && walkin['father_name'].toString().trim().isNotEmpty) {
          normalizedParty['father_name'] = walkin['father_name'].toString().trim();
        }
        if (walkin['cnic'] != null && walkin['cnic'].toString().trim().isNotEmpty) {
          normalizedParty['cnic'] = walkin['cnic'].toString().trim();
        }
        if (walkin['phone'] != null && walkin['phone'].toString().trim().isNotEmpty) {
          normalizedParty['phone'] = walkin['phone'].toString().trim();
        }
        if (walkin['address'] != null && walkin['address'].toString().trim().isNotEmpty) {
          normalizedParty['address'] = walkin['address'].toString().trim();
        }
      } catch (e) {
        debugPrint('Error parsing customer_details in generateSalmanMobileInvoicePdf: $e');
      }
    }

    final business = await BusinessDao.getById(businessId);
    final bName = settings?['name'] ?? business?['name'];
    final businessName = (bName != null && bName.toString().trim().isNotEmpty && bName != 'Business Name')
        ? bName.toString().trim()
        : 'Salman Mobile';
    final titleFontSize = businessName.length > 18
        ? 11.0
        : (businessName.length > 14 ? 13.0 : 15.0);

    final bAddress = settings?['address'] ?? business?['address'];
    final businessAddress = (bAddress != null && bAddress.toString().trim().isNotEmpty)
        ? bAddress.toString().trim()
        : 'Shop # 12 Pennel Plaza, Ground Floor Bannu';

    final bPhone = settings?['phone'] ?? business?['phone'];
    final propPhone1 = (bPhone != null && bPhone.toString().trim().isNotEmpty)
        ? bPhone.toString().trim()
        : '0331-27172278';
    const propPhone2 = '0335-8566589';

    final rawDate = invoice['payment_date'] ??
        invoice['display_date'] ??
        invoice['created_at'] ??
        DateTime.now().toIso8601String();
    final parsedDate = DateTime.tryParse(rawDate.toString()) ?? DateTime.now();
    final dateStr = DateFormat('dd-MM-yyyy').format(parsedDate);

    final prefix = settings?['invoice_prefix'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no'] ?? '83'}';

    final partyName = normalizedParty['name']?.toString() ?? '';
    final partyFather = normalizedParty['father_name']?.toString() ?? '';
    final partyCnic = normalizedParty['cnic']?.toString() ?? '';
    final partyPhone = normalizedParty['phone']?.toString() ?? '';
    final partyAddress = normalizedParty['address']?.toString() ?? '';

    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;
    final invTotal = double.tryParse(invoice['total']?.toString() ?? '0') ?? 0.0;
    final invReceived = double.tryParse(
      (invoice['received'] ?? invoice['paid_amount'] ?? invoice['paid'] ?? '0').toString(),
    ) ?? 0.0;
    final returnedAmount = double.tryParse(invoice['returned_amount']?.toString() ?? '0') ?? 0.0;
    final billBalance = (invTotal - returnedAmount - invReceived).clamp(0.0, double.infinity);

    final isPurchase = invoice['type']?.toString().toLowerCase() == 'purchase' ||
        invoice['flow']?.toString().toLowerCase() == 'cashout';

    final fmt = NumberFormat('#,##0');

    // Color definitions from sample bill
    final maroonColor = PdfColor.fromHex('#781628');
    final accentOrange = PdfColor.fromHex('#EA580C');
    final goldColor = PdfColor.fromHex('#FBBF24');
    final borderRed = PdfColor.fromHex('#781628');
    final headerTextColor = PdfColor.fromHex('#781628');
    final waGreen = PdfColor.fromHex('#25D366');

    // Exact continuous S-wave SVG ribbon background matching printed pad
    const salmanHeaderWaveSvg =
        '''<svg width="268" height="58" viewBox="0 0 268 58" xmlns="http://www.w3.org/2000/svg">
  <!-- 1. Cream outer wave ribbon -->
  <path d="M 166,0 C 169,20 197,44 182,58 L 192,58 C 207,44 179,20 176,0 Z" fill="#FDE68A" />
  <!-- 2. Orange wave ribbon -->
  <path d="M 153,0 C 156,20 184,44 169,58 L 182,58 C 197,44 169,20 166,0 Z" fill="#EA580C" />
  <!-- 3. Maroon main body -->
  <path d="M 3,0 L 153,0 C 156,20 184,44 169,58 L 3,58 Q 0,58 0,55 L 0,3 Q 0,0 3,0 Z" fill="#781628" />
</svg>''';

    pw.Widget buildPhoneIllustrations() {
      return pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          // Coral / Red iPhone
          pw.Container(
            width: 13,
            height: 25,
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#E11D48'),
              borderRadius: pw.BorderRadius.circular(2.5),
              border: pw.Border.all(color: PdfColor.fromHex('#9F1239'), width: 0.5),
            ),
            padding: const pw.EdgeInsets.all(1),
            child: pw.Stack(
              children: [
                // Raised Camera Bump
                pw.Align(
                  alignment: pw.Alignment.topLeft,
                  child: pw.Container(
                    width: 5.5,
                    height: 6.5,
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#BE123C'),
                      borderRadius: pw.BorderRadius.circular(1.2),
                    ),
                    padding: const pw.EdgeInsets.all(0.6),
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                      children: [
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Container(
                              width: 1.6,
                              height: 1.6,
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromHex('#4C0519'),
                                shape: pw.BoxShape.circle,
                              ),
                              child: pw.Center(
                                child: pw.Container(
                                  width: 0.5,
                                  height: 0.5,
                                  decoration: const pw.BoxDecoration(
                                    color: PdfColors.white,
                                    shape: pw.BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            pw.Container(
                              width: 0.8,
                              height: 0.8,
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromHex('#FEF08A'),
                                shape: pw.BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Container(
                              width: 1.6,
                              height: 1.6,
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromHex('#4C0519'),
                                shape: pw.BoxShape.circle,
                              ),
                              child: pw.Center(
                                child: pw.Container(
                                  width: 0.5,
                                  height: 0.5,
                                  decoration: const pw.BoxDecoration(
                                    color: PdfColors.white,
                                    shape: pw.BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            pw.Container(
                              width: 1.6,
                              height: 1.6,
                              decoration: pw.BoxDecoration(
                                color: PdfColor.fromHex('#4C0519'),
                                shape: pw.BoxShape.circle,
                              ),
                              child: pw.Center(
                                child: pw.Container(
                                  width: 0.5,
                                  height: 0.5,
                                  decoration: const pw.BoxDecoration(
                                    color: PdfColors.white,
                                    shape: pw.BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                // Center Emblem
                pw.Align(
                  alignment: pw.Alignment.center,
                  child: pw.Container(
                    width: 2,
                    height: 2.5,
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#BE123C'),
                      borderRadius: pw.BorderRadius.circular(0.8),
                    ),
                  ),
                ),
                // Right Specular Highlight Line
                pw.Positioned(
                  top: 2,
                  bottom: 2,
                  right: 0.8,
                  child: pw.Container(
                    width: 0.5,
                    color: PdfColor.fromHex('#FDA4AF'),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(width: 3),
          // Black Leather Phone Wallet/Folio Case
          pw.Container(
            width: 13,
            height: 25,
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#18181B'),
              borderRadius: pw.BorderRadius.circular(2.5),
              border: pw.Border.all(color: PdfColor.fromHex('#09090B'), width: 0.5),
            ),
            child: pw.Stack(
              children: [
                // Vertical Spine Crease
                pw.Positioned(
                  left: 1.5,
                  top: 1,
                  bottom: 1,
                  child: pw.Container(
                    width: 0.5,
                    color: PdfColor.fromHex('#27272A'),
                  ),
                ),
                // Camera Cutout
                pw.Positioned(
                  top: 1.5,
                  left: 3,
                  child: pw.Container(
                    width: 4.5,
                    height: 3,
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#09090B'),
                      borderRadius: pw.BorderRadius.circular(0.8),
                    ),
                  ),
                ),
                // Horizontal Stitched Card Slots
                pw.Positioned(
                  left: 3,
                  right: 2,
                  top: 8.5,
                  child: pw.Container(height: 0.5, color: PdfColor.fromHex('#3F3F46')),
                ),
                pw.Positioned(
                  left: 3,
                  right: 2,
                  top: 13.5,
                  child: pw.Container(height: 0.5, color: PdfColor.fromHex('#3F3F46')),
                ),
                pw.Positioned(
                  left: 3,
                  right: 2,
                  top: 18.5,
                  child: pw.Container(height: 0.5, color: PdfColor.fromHex('#3F3F46')),
                ),
              ],
            ),
          ),
        ],
      );
    }

    pw.Widget buildWhatsAppBadge() {
      const waSvg =
          '''<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><circle cx="12" cy="12" r="11" fill="#25D366"/><path fill="#FFFFFF" d="M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51h-.57c-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413z"/></svg>''';
      return pw.SvgImage(
        svg: waSvg,
        width: 6.5,
        height: 6.5,
      );
    }

    // Page format: 10 cm width x 20 cm height (matches pad size in image)
    pdf.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(10 * 28.3465, 20 * 28.3465),
        margin: const pw.EdgeInsets.fromLTRB(8, 6, 8, 8),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          italic: font,
          boldItalic: boldFont,
          fontFallback: [if (urduFont != null) urduFont],
        ),
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // =================== HEADER BANNER ===================
              pw.Container(
                height: 58,
                width: double.infinity,
                child: pw.Stack(
                  children: [
                    // Vector Wave Background
                    pw.Positioned.fill(
                      child: pw.SvgImage(
                        svg: salmanHeaderWaveSvg,
                        fit: pw.BoxFit.fill,
                      ),
                    ),
                    // Foreground Banner Content
                    pw.Positioned.fill(
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          // Left Column: Business Name, Sale & Purchase, Address
                          pw.Container(
                            width: 146,
                            padding: const pw.EdgeInsets.fromLTRB(6, 4, 10, 4),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                pw.Text(
                                  businessName,
                                  style: pw.TextStyle(
                                    color: PdfColors.white,
                                    fontSize: titleFontSize,
                                    fontWeight: pw.FontWeight.bold,
                                    font: condensedFont ?? boldFont,
                                  ),
                                  maxLines: 1,
                                ),
                                pw.SizedBox(height: 1.5),
                                pw.Text(
                                  isPurchase ? 'PURCHASE SLIP / خریداری سلپ' : 'SALE & PURCHASE',
                                  style: pw.TextStyle(
                                    color: goldColor,
                                    fontSize: isPurchase ? 7.5 : 8.5,
                                    fontWeight: pw.FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                pw.SizedBox(height: 2),
                                pw.Text(
                                  businessAddress,
                                  style: const pw.TextStyle(
                                    color: PdfColors.white,
                                    fontSize: 5.5,
                                  ),
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          // Wave clearance spacer
                          pw.SizedBox(width: 32),
                          // Right Column: Contacts at top, dual smartphones below
                          pw.Expanded(
                            child: pw.Padding(
                              padding: const pw.EdgeInsets.only(top: 2, right: 4, bottom: 2),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.center,
                                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                                children: [
                                  // Contacts
                                  pw.Column(
                                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                                    children: [
                                      pw.Text(
                                        'Prop: Salman Mirzali Khel',
                                        style: pw.TextStyle(
                                          fontSize: 5.5,
                                          fontWeight: pw.FontWeight.bold,
                                          fontStyle: pw.FontStyle.italic,
                                        ),
                                        maxLines: 1,
                                      ),
                                      pw.SizedBox(height: 0.8),
                                      pw.Row(
                                        mainAxisSize: pw.MainAxisSize.min,
                                        children: [
                                          buildWhatsAppBadge(),
                                          pw.SizedBox(width: 2),
                                          pw.Text(
                                            propPhone1,
                                            style: pw.TextStyle(
                                              fontSize: 5.5,
                                              fontWeight: pw.FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      pw.SizedBox(height: 0.8),
                                      pw.Text(
                                        'Mubasher Khan',
                                        style: pw.TextStyle(
                                          fontSize: 5.5,
                                          fontWeight: pw.FontWeight.bold,
                                          fontStyle: pw.FontStyle.italic,
                                        ),
                                        maxLines: 1,
                                      ),
                                      pw.SizedBox(height: 0.8),
                                      pw.Row(
                                        mainAxisSize: pw.MainAxisSize.min,
                                        children: [
                                          buildWhatsAppBadge(),
                                          pw.SizedBox(width: 2),
                                          pw.Text(
                                            propPhone2,
                                            style: pw.TextStyle(
                                              fontSize: 5.5,
                                              fontWeight: pw.FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  // Dual phones side-by-side
                                  buildPhoneIllustrations(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),

              // =================== NO & DATE ROW ===================
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'No..',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: headerTextColor,
                    ),
                  ),
                  pw.SizedBox(width: 4),
                  pw.Container(
                    width: 70,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 0.75)),
                    ),
                    child: pw.Text(
                      invoiceNumber,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#312E81'), // Stamp style
                      ),
                    ),
                  ),
                  pw.Spacer(),
                  pw.Text(
                    'Date ',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: headerTextColor,
                    ),
                  ),
                  pw.Container(
                    width: 75,
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.black, width: 0.75)),
                    ),
                    child: pw.Text(
                      dateStr,
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 4),

              // =================== NAME / SELLER LINE ===================
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    isPurchase ? 'Seller ' : 'Name ',
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      color: headerTextColor,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.only(left: 4, bottom: 1),
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey700, width: 0.75)),
                      ),
                      child: pw.Text(
                        partyName.isNotEmpty ? partyName : (isPurchase ? 'Walk-in Seller' : 'Walk-in Customer'),
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              if (partyFather.isNotEmpty || partyCnic.isNotEmpty || partyPhone.isNotEmpty || partyAddress.isNotEmpty)
                pw.Container(
                  margin: const pw.EdgeInsets.only(top: 3, bottom: 3),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F8FAFC'),
                    borderRadius: pw.BorderRadius.circular(2),
                    border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1'), width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        children: [
                          if (partyFather.isNotEmpty) ...[
                            pw.Text('S/O: ', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                            pw.Text(partyFather, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black)),
                            pw.SizedBox(width: 8),
                          ],
                          if (partyCnic.isNotEmpty) ...[
                            pw.Text('CNIC: ', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                            pw.Text(partyCnic, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black)),
                            pw.SizedBox(width: 8),
                          ],
                          if (partyPhone.isNotEmpty) ...[
                            pw.Text('Ph: ', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                            pw.Text(partyPhone, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black)),
                          ],
                        ],
                      ),
                      if (partyAddress.isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Row(
                          children: [
                            pw.Text('Addr: ', style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                            pw.Expanded(
                              child: pw.Text(
                                partyAddress,
                                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              pw.SizedBox(height: 3),

              // =================== TABLE HEADER ===================
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderRed, width: 0.75),
                ),
                child: pw.Row(
                  children: [
                    pw.Container(
                      width: 28,
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        'Qty.',
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
                      ),
                    ),
                    pw.Container(width: 0.75, height: 14, color: borderRed),
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                        alignment: pw.Alignment.center,
                        child: pw.Text(
                          'Description',
                          style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
                        ),
                      ),
                    ),
                    pw.Container(width: 0.75, height: 14, color: borderRed),
                    pw.Container(
                      width: 44,
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        'RATE',
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
                      ),
                    ),
                    pw.Container(width: 0.75, height: 14, color: borderRed),
                    pw.Container(
                      width: 46,
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        'AMOUNT',
                        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: headerTextColor),
                      ),
                    ),
                  ],
                ),
              ),

              // =================== TABLE BODY (With continuous vertical gridlines) ===================
              pw.Expanded(
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.Border(
                      left: pw.BorderSide(color: borderRed, width: 0.75),
                      right: pw.BorderSide(color: borderRed, width: 0.75),
                      bottom: pw.BorderSide(color: borderRed, width: 0.75),
                    ),
                  ),
                  child: pw.Stack(
                    children: [
                      // Continuous Vertical Column Dividers
                      pw.Positioned(left: 28, top: 0, bottom: 0, child: pw.Container(width: 0.75, color: borderRed)),
                      pw.Positioned(right: 90.75, top: 0, bottom: 0, child: pw.Container(width: 0.75, color: borderRed)),
                      pw.Positioned(right: 46, top: 0, bottom: 0, child: pw.Container(width: 0.75, color: borderRed)),

                      // Items rows & empty space
                      pw.Column(
                        children: [
                          ...items.map((item) {
                            final qty = (item['quantity'] as num?)?.toDouble() ?? 1.0;
                            final price = (item['price'] as num?)?.toDouble() ?? 0.0;
                            final amount = qty * price;
                            final attrEntries = _getItemAttributesList(item);

                            return pw.Container(
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.4)),
                              ),
                              child: pw.Row(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  pw.Container(
                                    width: 28,
                                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                                    alignment: pw.Alignment.topCenter,
                                    child: pw.Text(
                                      qty.toStringAsFixed(qty.truncateToDouble() == qty ? 0 : 2),
                                      style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
                                    ),
                                  ),
                                  pw.Container(width: 0.75),
                                  pw.Expanded(
                                    child: pw.Padding(
                                      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.5),
                                      child: pw.Column(
                                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                                        children: [
                                          pw.Text(
                                            item['product_name']?.toString() ?? '',
                                            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                                          ),
                                          if (attrEntries.isNotEmpty) ...[
                                            pw.SizedBox(height: 2),
                                            ...attrEntries.map((e) {
                                              return pw.Padding(
                                                padding: const pw.EdgeInsets.only(top: 1.5),
                                                child: pw.Row(
                                                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                                                  children: [
                                                    pw.Text(
                                                      '${e.key}: ',
                                                      style: pw.TextStyle(
                                                        fontSize: 7,
                                                        fontWeight: pw.FontWeight.bold,
                                                        color: PdfColors.black,
                                                      ),
                                                    ),
                                                    pw.Expanded(
                                                      child: pw.Text(
                                                        e.value,
                                                        style: const pw.TextStyle(
                                                          fontSize: 7,
                                                          color: PdfColors.black,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  pw.Container(width: 0.75),
                                  pw.Container(
                                    width: 44,
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                                    alignment: pw.Alignment.topRight,
                                    child: pw.Text(
                                      fmt.format(price),
                                      style: const pw.TextStyle(fontSize: 7.5),
                                    ),
                                  ),
                                  pw.Container(width: 0.75),
                                  pw.Container(
                                    width: 46,
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                                    alignment: pw.Alignment.topRight,
                                    child: pw.Text(
                                      fmt.format(amount),
                                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // =================== TOTAL & FINANCIAL SUMMARY ===================
              pw.Container(
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    left: pw.BorderSide(color: borderRed, width: 0.75),
                    right: pw.BorderSide(color: borderRed, width: 0.75),
                    bottom: pw.BorderSide(color: borderRed, width: 0.75),
                  ),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    // Signature in bottom row opposite Total
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.only(left: 20, top: 2, bottom: 2),
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Text(
                          isPurchase ? "Seller's Signature" : 'Signature',
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            fontStyle: pw.FontStyle.italic,
                            color: headerTextColor,
                          ),
                        ),
                      ),
                    ),
                    // Right Total Summary Box
                    pw.Container(
                      width: 90.75,
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          left: pw.BorderSide(color: borderRed, width: 0.75),
                        ),
                      ),
                      child: pw.Column(
                        children: [
                          // Total Row
                          pw.Row(
                            children: [
                              pw.Container(
                                width: 44,
                                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                                alignment: pw.Alignment.center,
                                child: pw.Text(
                                  'Total',
                                  style: pw.TextStyle(
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: headerTextColor,
                                  ),
                                ),
                              ),
                              pw.Container(width: 0.75, height: 14, color: borderRed),
                              pw.Container(
                                width: 46,
                                padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                                alignment: pw.Alignment.centerRight,
                                child: pw.Text(
                                  fmt.format(invTotal),
                                  style: pw.TextStyle(
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (totalDiscount > 0) ...[
                            pw.Container(height: 0.5, color: borderRed),
                            pw.Row(
                              children: [
                                pw.Container(
                                  width: 44,
                                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                  alignment: pw.Alignment.center,
                                  child: pw.Text('Discount', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),
                                ),
                                pw.Container(width: 0.75, height: 11, color: borderRed),
                                pw.Container(
                                  width: 46,
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                  alignment: pw.Alignment.centerRight,
                                  child: pw.Text(fmt.format(totalDiscount), style: const pw.TextStyle(fontSize: 6.5)),
                                ),
                              ],
                            ),
                          ],
                          if (InvoiceTemplateConfig.showPreviousBalanceInInvoice &&
                              invoice.containsKey('previous_balance') &&
                              invoice['previous_balance'] != null) ...[
                            pw.Container(height: 0.5, color: borderRed),
                            pw.Row(
                              children: [
                                pw.Container(
                                  width: 44,
                                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                  alignment: pw.Alignment.center,
                                  child: pw.Text('Prev. Bal', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),
                                ),
                                pw.Container(width: 0.75, height: 11, color: borderRed),
                                pw.Container(
                                  width: 46,
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                  alignment: pw.Alignment.centerRight,
                                  child: pw.Text(
                                    fmt.format(double.tryParse(invoice['previous_balance'].toString()) ?? 0.0),
                                    style: const pw.TextStyle(fontSize: 6.5),
                                  ),
                                ),
                              ],
                            ),
                            pw.Container(height: 0.5, color: borderRed),
                            pw.Row(
                              children: [
                                pw.Container(
                                  width: 44,
                                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                  alignment: pw.Alignment.center,
                                  child: pw.Text('Received', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),
                                ),
                                pw.Container(width: 0.75, height: 11, color: borderRed),
                                pw.Container(
                                  width: 46,
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                  alignment: pw.Alignment.centerRight,
                                  child: pw.Text(fmt.format(invReceived), style: const pw.TextStyle(fontSize: 6.5)),
                                ),
                              ],
                            ),
                            pw.Container(height: 0.5, color: borderRed),
                            pw.Row(
                              children: [
                                pw.Container(
                                  width: 44,
                                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                  alignment: pw.Alignment.center,
                                  child: pw.Text('Net Bal', style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: borderRed)),
                                ),
                                pw.Container(width: 0.75, height: 11, color: borderRed),
                                pw.Container(
                                  width: 46,
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                  alignment: pw.Alignment.centerRight,
                                  child: pw.Text(
                                    fmt.format(invoice.containsKey('current_balance') && invoice['current_balance'] != null
                                        ? (double.tryParse(invoice['current_balance'].toString()) ?? 0.0)
                                        : ((double.tryParse(invoice['previous_balance'].toString()) ?? 0.0) + invTotal - invReceived)),
                                    style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: borderRed),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (invReceived > 0 || billBalance > 0.01) ...[
                            if (invReceived > 0) ...[
                              pw.Container(height: 0.5, color: borderRed),
                              pw.Row(
                                children: [
                                  pw.Container(
                                    width: 44,
                                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                    alignment: pw.Alignment.center,
                                    child: pw.Text('Received', style: const pw.TextStyle(fontSize: 6.5, color: PdfColors.grey800)),
                                  ),
                                  pw.Container(width: 0.75, height: 11, color: borderRed),
                                  pw.Container(
                                    width: 46,
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                    alignment: pw.Alignment.centerRight,
                                    child: pw.Text(fmt.format(invReceived), style: const pw.TextStyle(fontSize: 6.5)),
                                  ),
                                ],
                              ),
                            ],
                            if (billBalance > 0.01) ...[
                              pw.Container(height: 0.5, color: borderRed),
                              pw.Row(
                                children: [
                                  pw.Container(
                                    width: 44,
                                    padding: const pw.EdgeInsets.symmetric(vertical: 2),
                                    alignment: pw.Alignment.center,
                                    child: pw.Text('Balance', style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: borderRed)),
                                  ),
                                  pw.Container(width: 0.75, height: 11, color: borderRed),
                                  pw.Container(
                                    width: 46,
                                    padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                                    alignment: pw.Alignment.centerRight,
                                    child: pw.Text(fmt.format(billBalance), style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: borderRed)),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 4),

              // =================== FOOTER NOTE IN URDU ===================
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderRed, width: 0.75),
                  borderRadius: pw.BorderRadius.circular(2),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      'اس کے بعد دکاندار ذمہ دار نہیں ہوگا',
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(
                        font: urduFont ?? font,
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: headerTextColor,
                      ),
                    ),
                    pw.Text(
                      ' موقع پر چیک کر لیں۔ ',
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(
                        font: urduFont ?? font,
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: headerTextColor,
                      ),
                    ),
                    pw.Text(
                      'PTA',
                      style: pw.TextStyle(
                        font: boldFont,
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: headerTextColor,
                      ),
                    ),
                    pw.Text(
                      'نوٹ: سکرین، ٹچ، کیمرہ، واٹر پیک اور ',
                      textDirection: pw.TextDirection.rtl,
                      style: pw.TextStyle(
                        font: urduFont ?? font,
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: headerTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    final safeNumber = invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (context == null || context.mounted) {
      await _handleOutput(pdf, share, 'Invoice_$safeNumber.pdf', context: context);
    }
  }


  // ===========================================================================
  // RAZA AND AHMAD TRADERS INVOICE TEMPLATE (رضا اینڈ احمد ٹریڈرز)
  // Replicating the authentic printed blue-ink bill pad from Bannu / KP.
  // ===========================================================================
  static Future<pw.Document> buildRazaInvoiceDocument({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    required dynamic businessId,
    dynamic settings,
  }) async {
    items = _mergeDuplicateItems(items);
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );
    final boldFont = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    pw.Font? urduFont;
    try {
      urduFont = pw.Font.ttf(
        await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
      );
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
      } catch (_) {}
    }

    final fallbackList = <pw.Font>[if (urduFont != null) urduFont];

    // Helper to render properly reshaped Urdu text with RTL direction
    pw.Widget uText(
      String text, {
      pw.TextStyle? style,
      pw.TextAlign? textAlign,
      pw.EdgeInsets? padding,
    }) {
      final resolvedUrdu = urduFont ?? font;
      final widget = pw.Text(
        UrduReshaper.reshape(text),
        textDirection: pw.TextDirection.rtl,
        textAlign: textAlign,
        style: style != null
            ? style.copyWith(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontItalic: resolvedUrdu,
                fontBoldItalic: resolvedUrdu,
                fontFallback: fallbackList,
              )
            : pw.TextStyle(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontFallback: fallbackList,
              ),
      );
      if (padding != null) {
        return pw.Padding(padding: padding, child: widget);
      }
      return widget;
    }

    // Helper for branch contact lines with name and phone number
    pw.Widget contactLine(String label, String phone) {
      return pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            phone,
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey900),
          ),
          pw.SizedBox(width: 3),
          uText(
            label,
            style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey900),
          ),
        ],
      );
    }

    // Normalize party and one-time customer details
    final normalizedParty = Map<String, dynamic>.from(party);
    final rawCustomerDetails = invoice['customer_details'];
    if (rawCustomerDetails != null && rawCustomerDetails.toString().trim().isNotEmpty) {
      try {
        final Map<String, dynamic> walkin = (rawCustomerDetails is Map)
            ? Map<String, dynamic>.from(rawCustomerDetails)
            : jsonDecode(rawCustomerDetails.toString());
        if (walkin['name'] != null && walkin['name'].toString().trim().isNotEmpty) {
          normalizedParty['name'] = walkin['name'].toString().trim();
        }
        if (walkin['phone'] != null && walkin['phone'].toString().trim().isNotEmpty) {
          normalizedParty['phone'] = walkin['phone'].toString().trim();
        }
        if (walkin['address'] != null && walkin['address'].toString().trim().isNotEmpty) {
          normalizedParty['address'] = walkin['address'].toString().trim();
        }
      } catch (e) {
        debugPrint('Error parsing customer_details in generateRazaInvoicePdf: $e');
      }
    }

    if (normalizedParty['id'] != null) {
      try {
        final freshBal = await PartyDao.reconcileBalance(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        normalizedParty['balance'] = freshBal;
      } catch (_) {
        final dbParty = await PartyDao.getById(
          normalizedParty['id'] is int
              ? normalizedParty['id'] as int
              : int.tryParse(normalizedParty['id'].toString()) ?? 0,
        );
        if (dbParty != null && dbParty['balance'] != null) {
          normalizedParty['balance'] = dbParty['balance'];
        }
      }
    }

    // Template specific brand name
    const businessName = 'رضا اینڈ احمد ٹریڈرز';

    final rawDate = invoice['payment_date'] ??
        invoice['display_date'] ??
        invoice['created_at'] ??
        DateTime.now().toIso8601String();
    final parsedDate = DateTime.tryParse(rawDate.toString()) ?? DateTime.now();
    final formattedDate = DateFormat('dd/MM/yyyy').format(parsedDate);

    final rawInvoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final invoiceNumber = rawInvoiceNo.toString().isNotEmpty && rawInvoiceNo.toString() != '-'
        ? rawInvoiceNo.toString()
        : '011068';

    String salesmanVal = invoice['salesman']?.toString().trim() ?? '';
    if (salesmanVal.isEmpty) {
      final txId = invoice['id'] ?? invoice['transaction_id'];
      if (txId != null && txId is int) {
        try {
          final db = await DatabaseHelper.instance.database;
          final res = await db.query(
            'transactions',
            columns: ['salesman'],
            where: 'id = ?',
            whereArgs: [txId],
            limit: 1,
          );
          if (res.isNotEmpty) {
            salesmanVal = res.first['salesman']?.toString().trim() ?? '';
          }
        } catch (_) {}
      }
    }
    final salesman = salesmanVal.isNotEmpty ? salesmanVal : '-';

    final partyName = normalizedParty['name']?.toString().trim() ?? '';
    final partyPhone = normalizedParty['phone']?.toString().trim() ?? '';
    final partyAddress = normalizedParty['address']?.toString().trim() ?? '';

    final double billTotal = (invoice['total'] as num?)?.toDouble() ??
        items.fold<double>(
          0.0,
          (sum, it) =>
              sum +
              ((it['quantity'] as num?)?.toDouble() ?? 0.0) *
                  ((it['price'] as num?)?.toDouble() ?? 0.0),
        );

    final double invReceived = (invoice['received'] as num?)?.toDouble() ??
        (invoice['paid_amount'] as num?)?.toDouble() ??
        (invoice['cash_received'] as num?)?.toDouble() ??
        (invoice['paid'] as num?)?.toDouble() ??
        0.0;

    double returnedAmount = (invoice['returned_amount'] as num?)?.toDouble() ??
        double.tryParse(invoice['returned_amount']?.toString() ?? '0') ??
        0.0;
    if (returnedAmount == 0.0 && invoiceNumber.isNotEmpty && !invoiceNumber.startsWith('RET-') && invoiceNumber != 'N/A') {
      try {
        returnedAmount = await TransactionDao.getReturnedTotal(invoiceNumber);
      } catch (_) {}
    }

    final isWalking = partyName.isEmpty || partyName.toLowerCase() == 'walking customer';
    final hasPrev = !isWalking &&
        InvoiceTemplateConfig.showPreviousBalanceInInvoice &&
        (invoice.containsKey('previous_balance') || normalizedParty['balance'] != null);

    final double prevBal = invoice.containsKey('previous_balance') && invoice['previous_balance'] != null
        ? (double.tryParse(invoice['previous_balance'].toString()) ?? 0.0)
        : (((normalizedParty['balance'] as num?)?.toDouble() ?? 0.0) - billTotal + invReceived);

    final double finalRemaining = hasPrev
        ? (prevBal + (billTotal - returnedAmount - invReceived))
        : (billTotal - returnedAmount - invReceived);

    final discountDetails = _getDiscountDetails(invoice, items);
    final totalDiscount = discountDetails['amount'] as double;

    String formatQuantity(num q) =>
        q == q.toInt() ? q.toInt().toString() : q.toStringAsFixed(2);
    String formatCurrency(num c) =>
        NumberFormat('#,##0', 'en_US').format(c);

    // Deep blue / navy theme matching printed bill book
    final navy = PdfColor.fromHex('#1E3A8A');
    final darkNavy = PdfColor.fromHex('#0F172A');
    final borderBlue = PdfColor.fromHex('#2563EB');
    final lightNavyBg = PdfColor.fromHex('#F8FAFC');
    final stampRed = PdfColor.fromHex('#DC2626');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
          fontFallback: fallbackList,
        ),
        build: (pw.Context ctx) {
          final columnWidths = <int, pw.TableColumnWidth>{
            0: const pw.FlexColumnWidth(2.2),
            1: const pw.FlexColumnWidth(1.6),
            2: const pw.FlexColumnWidth(4.8),
            3: const pw.FlexColumnWidth(1.4),
            4: const pw.FlexColumnWidth(1.0),
          };

          return [
            // ================= HEADER CONTAINER =================
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderBlue, width: 1.5),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                children: [
                  // Top Title & Emblem
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        // Left: Emblem / Tag box
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: borderBlue, width: 1),
                            borderRadius: pw.BorderRadius.circular(4),
                            color: lightNavyBg,
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.center,
                            children: [
                              uText(
                                'تھوک و پرچون ڈیلر',
                                style: pw.TextStyle(
                                  color: navy,
                                  fontSize: 11,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                              pw.SizedBox(height: 2),
                              uText(
                                'چائے، چینی، گھی، آٹا، صابن',
                                style: pw.TextStyle(
                                  color: darkNavy,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Right: Big Urdu Title + English Subtitle
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            uText(
                              businessName,
                              style: pw.TextStyle(
                                color: navy,
                                fontSize: 28,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'RAZA & AHMAD TRADERS',
                              style: pw.TextStyle(
                                color: borderBlue,
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  pw.Divider(color: borderBlue, thickness: 1, height: 1),

                  // 2 Branch Columns (Kohat Road Main Branch & Merian Gate Branch)
                  pw.Table(
                    border: pw.TableBorder(
                      verticalInside: pw.BorderSide(color: borderBlue, width: 1),
                    ),
                    columnWidths: const {
                      0: pw.FlexColumnWidth(1),
                      1: pw.FlexColumnWidth(1),
                    },
                    children: [
                      pw.TableRow(
                        children: [
                          // Branch: Merian Gate (Left column in LTR)
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                uText(
                                  'شاپ نمبر 3 میریان گیٹ بنوں',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: navy,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Row(
                                  mainAxisSize: pw.MainAxisSize.min,
                                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                                  children: [
                                    pw.Column(
                                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                                      children: [
                                        pw.Text('0334-0959652', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        pw.Text('0334-0312301', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                      ],
                                    ),
                                    pw.SizedBox(width: 6),
                                    uText(
                                      'رضا A اینڈ تواب A:',
                                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey900),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Branch: Main Branch (Right column in LTR)
                          pw.Padding(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.center,
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                uText(
                                  'شاپ نمبر 1 (مین برانچ) کوہاٹ روڈ بنوں',
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: navy,
                                  ),
                                ),
                                pw.SizedBox(height: 3),
                                pw.Table(
                                  tableWidth: pw.TableWidth.min,
                                  defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
                                  columnWidths: const {
                                    0: pw.IntrinsicColumnWidth(),
                                    1: pw.FixedColumnWidth(6),
                                    2: pw.IntrinsicColumnWidth(),
                                  },
                                  children: [
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0332-0959652', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.Align(
                                          alignment: pw.Alignment.centerRight,
                                          child: uText('حکمت A:', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        ),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0336-5311042', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.Align(
                                          alignment: pw.Alignment.centerRight,
                                          child: uText('اینڈ صدام A:', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        ),
                                      ],
                                    ),
                                    pw.TableRow(
                                      children: [
                                        pw.Text('0928-620010', style: const pw.TextStyle(fontSize: 7.8, color: PdfColors.grey900)),
                                        pw.SizedBox(),
                                        pw.SizedBox(),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  pw.Divider(color: borderBlue, thickness: 1, height: 1),

                  // Tagline banner with parallel lines
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 4),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Container(width: 30, height: 1.5, color: borderBlue),
                        pw.SizedBox(width: 6),
                        uText(
                          'ہمارے ہاں چائے، چینی، آٹا، گھی، اور صابن تھوک و پرچون ریٹ پر دستیاب ہے',
                          style: pw.TextStyle(
                            color: navy,
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Container(width: 30, height: 1.5, color: borderBlue),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 8),

            // ================= META & CUSTOMER DETAILS =================
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                // Date (Left - value on left of Urdu label)
                pw.Row(
                  children: [
                    pw.Text(formattedDate, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(width: 6),
                    uText('تاریخ:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                  ],
                ),
                // Red Stamped Serial Number (Center)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: stampRed, width: 1.5),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    invoiceNumber.padLeft(6, '0'),
                    style: pw.TextStyle(
                      color: stampRed,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                // Bill No (Right - value on left of Urdu label)
                pw.Row(
                  children: [
                    pw.Text(invoiceNumber, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.SizedBox(width: 6),
                    uText('نمبر:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                  ],
                ),
              ],
            ),

            pw.SizedBox(height: 6),

            // Customer Name & Info line (Right aligned matching Urdu reading order)
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 2),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: borderBlue, width: 0.8),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  if (partyAddress.isNotEmpty) ...[
                    pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        uText(partyAddress, style: pw.TextStyle(fontSize: 9.5, color: darkNavy)),
                        pw.SizedBox(width: 4),
                        uText('پتہ:', style: pw.TextStyle(fontSize: 9.5, color: navy, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                    pw.SizedBox(width: 14),
                  ],
                  if (partyPhone.isNotEmpty) ...[
                    pw.Row(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.Text(partyPhone, style: pw.TextStyle(fontSize: 9.5, color: darkNavy)),
                        pw.SizedBox(width: 4),
                        uText('فون:', style: pw.TextStyle(fontSize: 9.5, color: navy, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                    pw.SizedBox(width: 14),
                  ],
                  uText(
                    partyName.isNotEmpty ? partyName : 'واک اِن کسٹمر (Walk-in)',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 10.5,
                      color: darkNavy,
                    ),
                  ),
                  pw.SizedBox(width: 6),
                  uText('نام:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: navy)),
                ],
              ),
            ),

            pw.SizedBox(height: 8),

            // ================= ITEMS TABLE =================
            pw.Table(
              border: pw.TableBorder.all(color: borderBlue, width: 1),
              columnWidths: columnWidths,
              children: [
                // Header Row (RTL ordering matching physical bill pad)
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightNavyBg),
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText('رقم', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText('ریٹ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText('تفصیل', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText('تعداد', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5, color: navy)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText('نمبر شمار', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5, color: navy)),
                    ),
                  ],
                ),

                // Data Rows
                ...items.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final item = entry.value;
                  final qty = (item['quantity'] as num?)?.toDouble() ?? 1.0;
                  final price = (item['price'] as num?)?.toDouble() ?? 0.0;
                  final lineTotal = qty * price;
                  final unit = (InvoiceTemplateConfig.showProductUnit && item['base_unit'] != null && item['base_unit'].toString().isNotEmpty)
                      ? ' (${item['base_unit']})'
                      : '';
                  final name = '${item['product_name'] ?? item['name'] ?? ''}$unit';

                  return pw.TableRow(
                    children: [
                      // رقم
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                        alignment: pw.Alignment.centerRight,
                        child: pw.Text(formatCurrency(lineTotal), style: const pw.TextStyle(fontSize: 9.5)),
                      ),
                      // ریٹ
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        alignment: pw.Alignment.center,
                        child: pw.Text(formatCurrency(price), style: const pw.TextStyle(fontSize: 9.5)),
                      ),
                      // تفصیل
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        alignment: pw.Alignment.centerRight,
                        child: uText(name, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
                      ),
                      // تعداد
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        alignment: pw.Alignment.center,
                        child: pw.Text(formatQuantity(qty), style: const pw.TextStyle(fontSize: 9.5)),
                      ),
                      // نمبر شمار
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4),
                        alignment: pw.Alignment.center,
                        child: pw.Text('$idx', style: const pw.TextStyle(fontSize: 9)),
                      ),
                    ],
                  );
                }),

                // Blank padding rows up to 17 rows to replicate physical pad exactly
                ...List.generate(
                  items.length < 17 ? (17 - items.length) : 0,
                  (i) {
                    final rowNum = items.length + i + 1;
                    return pw.TableRow(
                      children: [
                        pw.Container(height: 19),
                        pw.Container(height: 19),
                        pw.Container(height: 19),
                        pw.Container(height: 19),
                        pw.Container(
                          height: 19,
                          alignment: pw.Alignment.center,
                          child: pw.Text('$rowNum', style: pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600)),
                        ),
                      ],
                    );
                  },
                ),

                // Table Bottom Row: Signature, Total Label & Total Amount
                pw.TableRow(
                  decoration: pw.BoxDecoration(color: lightNavyBg),
                  children: [
                    // Under رقم: Total Amount Box
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                      alignment: pw.Alignment.centerRight,
                      child: pw.Text(
                        formatCurrency(billTotal),
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: navy),
                      ),
                    ),
                    // Under ریٹ: ٹوٹل
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5),
                      alignment: pw.Alignment.center,
                      child: uText(
                        'ٹوٹل',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: navy),
                      ),
                    ),
                    // Under تفصیل: Signature line & Salesman
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          if (InvoiceTemplateConfig.showSalesmanInInvoice && salesman != '-')
                            uText('سیلزمین: $salesman', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))
                          else
                            pw.SizedBox(),
                          pw.Row(
                            children: [
                              pw.Text('_____________________ ', style: const pw.TextStyle(color: PdfColors.grey700)),
                              uText('دستخط:', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    pw.Container(),
                    pw.Container(),
                  ],
                ),
              ],
            ),

            // ================= ACCOUNT LEDGER SUMMARY (IF APPLICABLE) =================
            if (hasPrev || totalDiscount > 0 || invReceived > 0) ...[
              pw.SizedBox(height: 6),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Optional Footer note
                  pw.Expanded(
                    child: settings?['invoice_footer'] != null && settings['invoice_footer'].toString().isNotEmpty
                        ? pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 4),
                            child: uText(
                              settings['invoice_footer'].toString(),
                              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
                            ),
                          )
                        : pw.SizedBox(),
                  ),
                  pw.SizedBox(width: 20),
                  // Accounting Breakdown Box
                  pw.Container(
                    width: 220,
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderBlue, width: 1),
                      borderRadius: pw.BorderRadius.circular(4),
                      color: lightNavyBg,
                    ),
                    child: pw.Column(
                      children: [
                        if (totalDiscount > 0)
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(bottom: pw.BorderSide(color: borderBlue, width: 0.5)),
                            ),
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text('-${formatCurrency(totalDiscount)}', style: const pw.TextStyle(fontSize: 9)),
                                uText('رعایت (Discount):', style: const pw.TextStyle(fontSize: 9)),
                              ],
                            ),
                          ),
                        if (hasPrev)
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(bottom: pw.BorderSide(color: borderBlue, width: 0.5)),
                            ),
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(formatCurrency(prevBal), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                                uText('سابقہ بقایا:', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                              ],
                            ),
                          ),
                        if (hasPrev)
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(bottom: pw.BorderSide(color: borderBlue, width: 0.5)),
                            ),
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(formatCurrency(prevBal + billTotal - totalDiscount), style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                                uText('کل رقم:', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                              ],
                            ),
                          ),
                        if (invReceived > 0)
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(bottom: pw.BorderSide(color: borderBlue, width: 0.5)),
                            ),
                            child: pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(formatCurrency(invReceived), style: const pw.TextStyle(fontSize: 9, color: PdfColors.green800)),
                                uText('وصول رقم:', style: const pw.TextStyle(fontSize: 9, color: PdfColors.green800)),
                              ],
                            ),
                          ),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          color: navy,
                          child: pw.Row(
                            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                            children: [
                              pw.Text(formatCurrency(finalRemaining), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                              uText('صافی بقایا:', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ];
        },
      ),
    );

    return pdf;
  }

  static Future<void> generateRazaInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = await buildRazaInvoiceDocument(
      party: party,
      invoice: invoice,
      items: items,
      businessId: businessId,
      settings: settings,
    );

    final rawInvoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final invoiceNumber = rawInvoiceNo.toString().isNotEmpty && rawInvoiceNo.toString() != '-'
        ? rawInvoiceNo.toString()
        : '011068';
    final safeNumber = invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (context == null || context.mounted) {
      await _handleOutput(pdf, share, 'Raza_Ahmad_Invoice_$safeNumber.pdf', context: context);
    }
  }

  // ===========================================================================
  // INAM KHATTAK IRON STORE LATAMBER TEMPLATE (Authentic Urdu Bill Pad)
  // ===========================================================================
  static Future<pw.Document> buildInamKhattakInvoiceDocument({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    required dynamic businessId,
    dynamic settings,
  }) async {
    items = _mergeDuplicateItems(items);
    final pdf = pw.Document();

    final font = pw.Font.ttf(
      await rootBundle.load("assets/fonts/Roboto-Regular.ttf"),
    );

    pw.Font? urduFont;
    try {
      urduFont = pw.Font.ttf(
        await rootBundle.load('assets/fonts/Amiri-Regular.ttf'),
      );
    } catch (_) {}
    if (urduFont == null) {
      try {
        urduFont = pw.Font.ttf(
          await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'),
        );
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.amiriRegular();
      } catch (_) {}
    }
    if (urduFont == null) {
      try {
        urduFont = await PdfGoogleFonts.notoNaskhArabicRegular();
      } catch (_) {}
    }

    final fallbackList = <pw.Font>[if (urduFont != null) urduFont];

    pw.Widget uText(
      String text, {
      pw.TextStyle? style,
      pw.TextAlign? textAlign,
    }) {
      final resolvedUrdu = urduFont ?? font;
      return pw.Text(
        UrduReshaper.reshape(text),
        textDirection: pw.TextDirection.rtl,
        textAlign: textAlign,
        style: style != null
            ? style.copyWith(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontItalic: resolvedUrdu,
                fontBoldItalic: resolvedUrdu,
                fontFallback: fallbackList,
              )
            : pw.TextStyle(
                font: resolvedUrdu,
                fontNormal: resolvedUrdu,
                fontBold: resolvedUrdu,
                fontFallback: fallbackList,
              ),
      );
    }

    pw.Widget smartText(
      String text, {
      pw.TextStyle? style,
      pw.TextAlign? textAlign,
    }) {
      final hasUrdu = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]').hasMatch(text);
      if (hasUrdu) {
        return uText(text, style: style, textAlign: textAlign);
      }
      return pw.Text(
        text,
        textAlign: textAlign,
        style: style != null
            ? style.copyWith(fontFallback: fallbackList)
            : pw.TextStyle(font: font, fontFallback: fallbackList),
      );
    }

    // Authentic navy-blue bill pad palette
    const navy = PdfColor.fromInt(0xFF1F2B6C);
    const softBlueBg = PdfColor.fromInt(0xFFE8ECF8);
    const lightRowBg = PdfColor.fromInt(0xFFF6F8FD);
    const borderBlue = PdfColor.fromInt(0xFF34458C);

    final rawDate = invoice['transaction_date'] ?? invoice['created_at'] ?? DateTime.now().toIso8601String();
    String formattedDate = '-';
    try {
      formattedDate = DateFormat('dd/MM/yyyy').format(DateTime.parse(rawDate.toString()));
    } catch (_) {}

    final rawInvoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final invoiceNumber = rawInvoiceNo.toString().isNotEmpty && rawInvoiceNo.toString() != '-'
        ? rawInvoiceNo.toString()
        : '14531';

    final partyName = (party['name'] ?? 'Walk-in Customer').toString();
    final partyPhone = (party['phone'] ?? '').toString().trim();
    final partyAddress = (party['address'] ?? '').toString().trim();

    final rawTotal = (invoice['total'] as num?)?.toDouble() ?? 0.0;
    final discount = (invoice['discount'] as num?)?.toDouble() ?? 0.0;
    final received = (invoice['received'] ?? invoice['paid_amount'] as num?)?.toDouble() ?? 0.0;
    final prevBalance = (invoice['previous_balance'] as num?)?.toDouble() ?? 0.0;
    final netBalance = prevBalance + rawTotal - received;

    double labourCharge = (invoice['labour_charge'] as num?)?.toDouble() ??
        double.tryParse(invoice['labour_charge']?.toString() ?? '0') ??
        0.0;
    double transportCharge = (invoice['transport_charge'] as num?)?.toDouble() ??
        double.tryParse(invoice['transport_charge']?.toString() ?? '0') ??
        0.0;

    if (labourCharge == 0.0 && transportCharge == 0.0) {
      final rawTxId = invoice['transaction_id'] ?? invoice['id'];
      final int? txId = rawTxId is int
          ? rawTxId
          : int.tryParse(rawTxId?.toString() ?? '');
      if (txId != null && txId > 0) {
        try {
          final dbCharges = await TransactionDao.getTransactionCharges(txId);
          for (final c in dbCharges) {
            final cType = (c['charge_type'] ?? '').toString().toLowerCase();
            final amt = (c['amount'] as num?)?.toDouble() ?? 0.0;
            if (amt > 0) {
              if (cType == 'labour') {
                labourCharge += amt;
              } else if (cType == 'transport') {
                transportCharge += amt;
              }
            }
          }
        } catch (_) {}
      }
    }

    String fmtNum(num v) {
      if (v % 1 == 0) return v.toInt().toString();
      return v.toStringAsFixed(2);
    }

    // Build table rows (minimum 20 rows on A4 so the bill pad fills the full page)
    final totalRows = items.length > 20 ? items.length : 20;
    final List<pw.TableRow> tableRows = [
      // Header Row (RTL: left-to-right in PDF table = Amount | Rate | Description | Qty | No.)
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: navy),
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: pw.Center(
              child: uText('رقم', style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: pw.Center(
              child: uText('ریٹ', style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            child: pw.Center(
              child: uText('تفصیل', style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
            child: pw.Center(
              child: uText('تعداد', style: pw.TextStyle(color: PdfColors.white, fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: pw.Center(
              child: uText('نمبر', style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ),
          ),
        ],
      ),
    ];

    for (int i = 0; i < totalRows; i++) {
      final hasItem = i < items.length;
      final item = hasItem ? items[i] : null;

      String qtyText = '';
      String descText = '';
      String rateText = '';
      String amountText = '';

      if (item != null) {
        final qty = (item['quantity'] as num?)?.toDouble() ?? 0.0;
        final unit = (item['sale_unit'] ?? item['base_unit'] ?? '').toString().trim();
        final rate = (item['price'] as num?)?.toDouble() ?? 0.0;
        final lineTotal = (item['total'] as num?)?.toDouble() ?? (qty * rate);

        qtyText = unit.isNotEmpty ? '${fmtNum(qty)} $unit' : fmtNum(qty);
        descText = (item['product_name'] ?? item['name'] ?? '').toString();
        rateText = fmtNum(rate);
        amountText = fmtNum(lineTotal);
      }

      tableRows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(
            color: i % 2 == 1 ? lightRowBg : PdfColors.white,
          ),
          children: [
            pw.Container(
              height: 25,
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4),
              child: pw.Text(
                amountText,
                style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black, fontFallback: fallbackList),
              ),
            ),
            pw.Container(
              height: 25,
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4),
              child: pw.Text(
                rateText,
                style: pw.TextStyle(fontSize: 10.5, color: PdfColors.black, fontFallback: fallbackList),
              ),
            ),
            pw.Container(
              height: 25,
              alignment: pw.Alignment.centerRight,
              padding: const pw.EdgeInsets.symmetric(horizontal: 6),
              child: smartText(
                descText,
                style: const pw.TextStyle(fontSize: 10.5, color: PdfColors.black),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Container(
              height: 25,
              alignment: pw.Alignment.center,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4),
              child: smartText(
                qtyText,
                style: const pw.TextStyle(fontSize: 10, color: PdfColors.black),
              ),
            ),
            pw.Container(
              height: 25,
              color: navy,
              alignment: pw.Alignment.center,
              child: pw.Text(
                '${i + 1}',
                style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        theme: pw.ThemeData.withFont(base: font, bold: font, fontFallback: fallbackList),
        build: (ctx) => [
          // ================= HEADER BANNER =================
          pw.Container(
            decoration: pw.BoxDecoration(
              color: softBlueBg,
              border: pw.Border.all(color: borderBlue, width: 1.5),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 6),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      // Left decorative steel rebar stack graphic (matching bill pad)
                      pw.Container(
                        width: 68,
                        height: 46,
                        padding: const pw.EdgeInsets.all(4),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          border: pw.Border.all(color: borderBlue, width: 0.8),
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                          children: [
                            for (int r = 0; r < 4; r++)
                              pw.Row(
                                mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                                children: [
                                  for (int c = 0; c < 6; c++)
                                    pw.Container(
                                      width: 7,
                                      height: 7,
                                      decoration: pw.BoxDecoration(
                                        color: (r + c) % 2 == 0 ? navy : borderBlue,
                                        shape: pw.BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 8),
                      // Right Store Title & Tagline
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            uText(
                              'انعام خٹک آئرن سٹور لتمبر',
                              style: pw.TextStyle(
                                color: navy,
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                              ),
                              textAlign: pw.TextAlign.right,
                            ),
                            pw.SizedBox(height: 3),
                            uText(
                              'ہمارے ہاں ہر قسم کے گارڈر، ٹی آئرن، سریا، پلاسٹک اور پینٹ بازار سے با رعایت دستیاب ہے۔',
                              style: pw.TextStyle(
                                color: navy,
                                fontSize: 9.5,
                              ),
                              textAlign: pw.TextAlign.right,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Dark Blue Phone & Serial Number Strip
                pw.Container(
                  color: navy,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Row(
                        children: [
                          pw.Text(
                            invoiceNumber,
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.SizedBox(width: 4),
                          uText(
                            'نمبر:',
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.Row(
                        children: [
                          pw.Text(
                            '0315-9402614 / 0345-9772898',
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                          ),
                          pw.SizedBox(width: 5),
                          uText(
                            'انعام خٹک:',
                            style: pw.TextStyle(color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 6),

          // ================= CUSTOMER & DATE LINE =================
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Row(
                children: [
                  pw.Text(
                    formattedDate,
                    style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy),
                  ),
                  pw.SizedBox(width: 4),
                  uText('تاریخ:', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: navy)),
                ],
              ),
              pw.Expanded(
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Flexible(
                      child: smartText(
                        [
                          partyName,
                          if (partyPhone.isNotEmpty) partyPhone,
                          if (partyAddress.isNotEmpty) partyAddress,
                        ].join(' - '),
                        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    uText('بل بنام:', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: navy)),
                  ],
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 5),

          // ================= 5-COLUMN RTL TABLE =================
          pw.Table(
            border: pw.TableBorder.all(color: borderBlue, width: 0.9),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.5), // رقم (Amount)
              1: pw.FlexColumnWidth(1.3), // ریٹ (Rate)
              2: pw.FlexColumnWidth(4.0), // تفصیل (Description)
              3: pw.FlexColumnWidth(1.2), // تعداد (Qty)
              4: pw.FixedColumnWidth(24), // نمبر (No.)
            },
            children: tableRows,
          ),

          // ================= TOTAL & SUMMARY BAR =================
          pw.Table(
            border: pw.TableBorder.all(color: borderBlue, width: 0.9),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.5),
              1: pw.FlexColumnWidth(6.5),
            },
            children: [
              if (labourCharge > 0)
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        fmtNum(labourCharge),
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black, fontFallback: fallbackList),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('مزدوری (Labour Charges)', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                    ),
                  ],
                ),
              if (transportCharge > 0)
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        fmtNum(transportCharge),
                        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black, fontFallback: fallbackList),
                      ),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3.5, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('کرایہ / ٹرانسپورٹ (Transport Charges)', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                    ),
                  ],
                ),
              pw.TableRow(
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      fmtNum(rawTotal),
                      style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: navy),
                    ),
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                    color: navy,
                    alignment: pw.Alignment.center,
                    child: uText(
                      'ٹوٹل رقم',
                      style: pw.TextStyle(color: PdfColors.white, fontSize: 10, fontWeight: pw.FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (discount > 0)
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(fmtNum(discount), style: const pw.TextStyle(fontSize: 9)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('رعایت (Discount)', style: pw.TextStyle(fontSize: 9, color: navy)),
                    ),
                  ],
                ),
              if (received > 0)
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(fmtNum(received), style: const pw.TextStyle(fontSize: 9)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('وصول (Paid)', style: pw.TextStyle(fontSize: 9, color: navy)),
                    ),
                  ],
                ),
              if (InvoiceTemplateConfig.showPreviousBalanceInInvoice && prevBalance != 0)
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(fmtNum(prevBalance), style: const pw.TextStyle(fontSize: 9)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('سابقہ بقایا (Previous Balance)', style: pw.TextStyle(fontSize: 9, color: navy)),
                    ),
                  ],
                ),
              if (InvoiceTemplateConfig.showPreviousBalanceInInvoice && (prevBalance != 0 || received > 0))
                pw.TableRow(
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(fmtNum(netBalance), style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                    ),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                      alignment: pw.Alignment.centerRight,
                      child: uText('کل بقایا (Net Balance)', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                    ),
                  ],
                ),
            ],
          ),

          pw.SizedBox(height: 16),

          // ================= FOOTER (SIGNATURE & ADDRESS) =================
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Row(
                children: [
                  pw.Container(width: 75, height: 1, color: borderBlue),
                  pw.SizedBox(width: 4),
                  uText('دستخط', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: navy)),
                ],
              ),
              uText(
                'کالج کالونی نزد باچا محل لتمبر',
                style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: navy),
              ),
            ],
          ),
        ],
      ),
    );

    return pdf;
  }

  static Future<void> generateInamKhattakInvoicePdf({
    required Map<String, dynamic> party,
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    bool share = false,
    required dynamic businessId,
    dynamic settings,
    BuildContext? context,
  }) async {
    final pdf = await buildInamKhattakInvoiceDocument(
      party: party,
      invoice: invoice,
      items: items,
      businessId: businessId,
      settings: settings,
    );

    final rawInvoiceNo = invoice['invoice_no'] ?? invoice['bill_no'] ?? '-';
    final invoiceNumber = rawInvoiceNo.toString().isNotEmpty && rawInvoiceNo.toString() != '-'
        ? rawInvoiceNo.toString()
        : '14531';
    final safeNumber = invoiceNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    if (context == null || context.mounted) {
      await _handleOutput(pdf, share, 'Inam_Khattak_Invoice_$safeNumber.pdf', context: context);
    }
  }
}

