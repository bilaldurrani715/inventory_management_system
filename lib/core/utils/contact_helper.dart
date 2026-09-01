import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

class ContactHelper {
  static Future<Map<String, String>?> pickContact() async {
    try {
      final status = await Permission.contacts.request();
      if (status.isGranted) {
        final contact = await FlutterContacts.native.showPicker();
        if (contact != null) {
          final fullContact = await FlutterContacts.get(
            contact.id!,
            properties: {ContactProperty.phone},
          );
          if (fullContact != null) {
            String phone = '';
            if (fullContact.phones.isNotEmpty) {
              phone = fullContact.phones.first.number.replaceAll(RegExp(r'[^\d+]'), '');
            }
            return {
              'name': fullContact.displayName ?? '',
              'phone': phone,
            };
          }
        }
      }
    } catch (e) {
      // Error handled safely
    }
    return null;
  }
}
