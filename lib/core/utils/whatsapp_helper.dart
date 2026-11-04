import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';

class WhatsAppHelper {
  static final _currency = NumberFormat('#,##0.00');

  static Future<void> shareInvoiceSummary({
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> party,
  }) async {
    final businessId = invoice['business_id'] ?? await UserDao.getActiveBusinessId();
    final settings = await BusinessSettingsDao.getSettings(businessId);
    final business = await BusinessDao.getById(businessId);

    final businessName = business?['name'] ?? 'Our Business';
    final prefix = settings?['invoice_prefix'] ?? '';
    final invoiceNumber = '$prefix${invoice['bill_no']}';
    
    final dateStr = invoice['payment_date'] ?? invoice['display_date'] ?? invoice['created_at'];
    final date = dateStr != null 
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(dateStr))
        : '';

    final total = invoice['total'] ?? 0;
    
    final partyName = party['name'] ?? 'Customer';
    final partyPhone = party['phone']?.toString().trim();

    final buffer = StringBuffer();
    buffer.writeln('*Invoice Summary*');
    buffer.writeln('--------------------------------');
    buffer.writeln('*From:* $businessName');
    buffer.writeln('*To:* $partyName');
    buffer.writeln('*Invoice No:* $invoiceNumber');
    if (date.isNotEmpty) buffer.writeln('*Date:* $date');
    buffer.writeln('--------------------------------');
    buffer.writeln('*Items:*');
    
    for (var item in items) {
      final name = item['product_name'] ?? 'Item';
      final saleQty = item['quantity'] ?? item['base_quantity'] ?? 0;
      final numQty = (saleQty as num).toDouble();
      final unit = (item['sale_unit'] != null && item['sale_unit'].toString().trim().isNotEmpty)
          ? item['sale_unit'].toString().trim()
          : (item['base_unit']?.toString().trim() ?? '');
      final price = (item['price'] as num?)?.toDouble() ?? 0.0;
      final amount = numQty * price;
      final qtyStr = numQty % 1 == 0 ? numQty.toInt().toString() : numQty.toStringAsFixed(2);
      
      buffer.writeln('• $qtyStr $unit x $name');
      buffer.writeln('  @ Rs ${_currency.format(price)} = Rs ${_currency.format(amount)}');
    }
    
    buffer.writeln('--------------------------------');
    buffer.writeln('*Total Amount:* Rs ${_currency.format(total)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('Thank you for your business!');

    await shareText(text: buffer.toString(), phone: partyPhone);
  }

  static Future<void> shareText({
    required String text,
    String? phone,
  }) async {
    final encodedText = Uri.encodeComponent(text);

    String phoneParam = '';
    if (phone != null && phone.trim().isNotEmpty) {
      final cleanPhone = phone.replaceAll(RegExp(r'[^\d+]'), '');
      if (cleanPhone.isNotEmpty) {
        phoneParam = 'phone=$cleanPhone&';
      }
    }

    final waAppUrl = Uri.parse('whatsapp://send?${phoneParam}text=$encodedText');

    try {
      final launched = await launchUrl(waAppUrl, mode: LaunchMode.externalApplication);
      if (!launched) throw Exception('App launch failed');
    } catch (e) {
      String webUrl = 'https://wa.me/';
      if (phone != null && phone.trim().isNotEmpty) {
        String cleanPhone = phone.replaceAll(RegExp(r'[^\d]'), '');
        if (cleanPhone.startsWith('03') && cleanPhone.length == 11) {
          cleanPhone = '92${cleanPhone.substring(1)}';
        }
        webUrl += '$cleanPhone?text=$encodedText';
      } else {
        webUrl += '?text=$encodedText';
      }

      final waWebUrl = Uri.parse(webUrl);
      try {
        final launchedWeb = await launchUrl(waWebUrl, mode: LaunchMode.externalApplication);
        if (!launchedWeb) {
          throw Exception('Web launch failed');
        }
      } catch (e2) {
        throw Exception('Could not launch WhatsApp. Please make sure WhatsApp or a web browser is available.');
      }
    }
  }

  static Future<void> sharePartyLedgerSummary({
    required Map<String, dynamic> party,
    required bool isCustomer,
    required double totalBusiness,
    required double totalCash,
    required double balance,
    String? customMessage,
    String? targetPhone,
  }) async {
    final businessId = await UserDao.getActiveBusinessId();
    final business = await BusinessDao.getById(businessId);
    final businessName = business?['name'] ?? 'Our Business';

    final partyName = party['name'] ?? 'Party';
    final phone = (targetPhone != null && targetPhone.trim().isNotEmpty)
        ? targetPhone.trim()
        : (party['phone']?.toString().trim());

    final isZero = balance.abs() < 0.001;
    final balanceStr = isZero
        ? 'Rs 0.00'
        : (balance < 0
            ? '- Rs ${_currency.format(balance.abs())}'
            : 'Rs ${_currency.format(balance.abs())}');

    final balanceLabel = isZero
        ? 'Balance / بقایا'
        : (isCustomer
            ? (balance > 0 ? 'Receivable Balance (وصول طلب)' : 'Payable / Advance (پیشگی ادائیگی)')
            : (balance > 0 ? 'Payable Balance (قابل ادا)' : 'Receivable / Advance (پیشگی وصولی)'));

    final buffer = StringBuffer();
    buffer.writeln('📋 *Account Statement / کھاتہ تفصیل*');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🏢 *Business:* $businessName');
    buffer.writeln('👤 *${isCustomer ? 'Customer' : 'Supplier'}:* $partyName');
    buffer.writeln('📅 *Date:* ${DateFormat('dd MMM yyyy').format(DateTime.now())}');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('💰 *${isCustomer ? "Total Sales (کل فروخت)" : "Total Purchases (کل خریداری)"}:* Rs ${_currency.format(totalBusiness)}');
    buffer.writeln('💵 *${isCustomer ? "Total Received (کل وصولی)" : "Total Paid (کل ادائیگی)"}:* Rs ${_currency.format(totalCash)}');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('⚖️ *$balanceLabel:* $balanceStr');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');

    if (customMessage != null && customMessage.trim().isNotEmpty) {
      buffer.writeln();
      buffer.writeln('💬 *Note / پیغام:*');
      buffer.writeln(customMessage.trim());
      buffer.writeln();
    }

    buffer.writeln('Thank you for doing business with us! 🙏');

    await shareText(text: buffer.toString(), phone: phone);
  }
}
