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
      final qty = (item['base_quantity'] ?? item['quantity'] ?? 0).toString();
      final unit = item['base_unit'] ?? '';
      final price = item['price'] ?? 0;
      final amount = (double.tryParse(qty) ?? 0) * (price as num);
      
      buffer.writeln('• $qty $unit x $name');
      buffer.writeln('  @ Rs ${_currency.format(price)} = Rs ${_currency.format(amount)}');
    }
    
    buffer.writeln('--------------------------------');
    buffer.writeln('*Total Amount:* Rs ${_currency.format(total)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('Thank you for your business!');

    final text = buffer.toString();
    final encodedText = Uri.encodeComponent(text);

    // If we have a phone number, clean it up
    String phoneParam = '';
    if (partyPhone != null && partyPhone.isNotEmpty) {
      // Remove all non-numeric characters except +
      final cleanPhone = partyPhone.replaceAll(RegExp(r'[^\d+]'), '');
      if (cleanPhone.isNotEmpty) {
        phoneParam = 'phone=$cleanPhone&';
      }
    }

    // Try whatsapp:// first (works on mobile if app installed)
    final waAppUrl = Uri.parse('whatsapp://send?${phoneParam}text=$encodedText');
    
    try {
      final launched = await launchUrl(waAppUrl, mode: LaunchMode.externalApplication);
      if (!launched) throw Exception('App launch failed');
    } catch (e) {
      // Fallback to wa.me (works on desktop and mobile web)
      // Note: wa.me expects the phone number in the path: wa.me/1234567890?text=...
      String webUrl = 'https://wa.me/';
      if (partyPhone != null && partyPhone.isNotEmpty) {
        final cleanPhone = partyPhone.replaceAll(RegExp(r'[^\d]'), ''); // wa.me wants no +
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
        throw Exception('Could not launch WhatsApp. Please make sure it is installed.');
      }
    }
  }
}
