import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';

class AddPartyDialog extends StatefulWidget {
  final int businessId;
  final String type; // 'customer' or 'supplier'
  final Function(Map<String, dynamic>) onPartyAdded;

  const AddPartyDialog({
    super.key,
    required this.businessId,
    required this.type,
    required this.onPartyAdded,
  });

  @override
  State<AddPartyDialog> createState() => _AddPartyDialogState();
}

class _AddPartyDialogState extends State<AddPartyDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _fatherNameCtrl = TextEditingController();
  final _cnicCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController();
  bool _isLoading = false;
  bool _askFatherName = false;
  bool _askCnic = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await BusinessSettingsDao.getSettings(widget.businessId);
      if (settings != null && mounted) {
        setState(() {
          _askFatherName = (settings['ask_customer_father_name'] ?? 0) == 1;
          _askCnic = (settings['ask_customer_cnic'] ?? 0) == 1;
        });
      }
    } catch (_) {}
  }

  Future<void> _importContact() async {
    final contact = await ContactHelper.pickContact();
    if (contact != null) {
      if (mounted) {
        setState(() {
          _nameCtrl.text = contact['name'] ?? '';
          if (contact['phone']?.isNotEmpty ?? false) {
            _phoneCtrl.text = contact['phone']!;
          }
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      final name = _nameCtrl.text.trim();
      final fatherName = _fatherNameCtrl.text.trim();
      final cnic = _cnicCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final address = _addressCtrl.text.trim();
      final balance = double.tryParse(_balanceCtrl.text) ?? 0.0;
      
      final partyId = await PartyDao.insertParty(
        businessId: widget.businessId,
        name: name,
        type: widget.type,
        phone: phone.isNotEmpty ? phone : null,
        address: address.isNotEmpty ? address : null,
        fatherName: fatherName.isNotEmpty ? fatherName : null,
        cnic: cnic.isNotEmpty ? cnic : null,
        previousBalance: balance,
      );
      
      final newParty = {
        'id': partyId,
        'name': name,
        'father_name': fatherName.isNotEmpty ? fatherName : null,
        'cnic': cnic.isNotEmpty ? cnic : null,
        'phone': phone,
        'address': address,
        'type': widget.type,
        'balance': balance,
      };
      
      if (mounted) {
        Navigator.pop(context);
        widget.onPartyAdded(newParty);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer = widget.type == 'customer';

    return AlertDialog(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(isCustomer 
              ? (AppLocalizations.of(context)?.addCustomer ?? 'Add Customer')
              : (AppLocalizations.of(context)?.addSupplier ?? 'Add Supplier')),
          IconButton(
            icon: const Icon(Icons.contacts, color: Colors.blue),
            tooltip: 'Import from Contacts',
            onPressed: _importContact,
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: isCustomer ? 'Customer Name *' : 'Supplier Name *',
                  hintText: (AppLocalizations.of(context)?.enterCustomerSupplierName ?? 'Enter name'),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.import_contacts),
                    onPressed: _importContact,
                    tooltip: 'Import Contact',
                  ),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  hintText: 'e.g. 03000000000',
                  prefixIcon: Icon(Icons.phone_outlined, size: 20),
                ),
                keyboardType: TextInputType.phone,
              ),
              if (isCustomer) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _fatherNameCtrl,
                  decoration: InputDecoration(
                    labelText: _askFatherName ? "Father's Name *" : "Father's Name (optional)",
                    hintText: 'e.g. Abdul Rehman',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                  ),
                  validator: (v) {
                    if (_askFatherName && (v == null || v.trim().isEmpty)) {
                      return "Father's name is required for this business";
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cnicCtrl,
                  decoration: InputDecoration(
                    labelText: _askCnic ? 'CNIC / National ID *' : 'CNIC / National ID (optional)',
                    hintText: 'e.g. 35202-1234567-1',
                    prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                  ),
                  keyboardType: TextInputType.text,
                  validator: (v) {
                    if (_askCnic && (v == null || v.trim().isEmpty)) {
                      return 'CNIC / National ID is required for this business';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                  hintText: 'Enter address',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _balanceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Opening Balance (optional)',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined, size: 20),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _save,
          child: _isLoading ? const CircularProgressIndicator() : Text(AppLocalizations.of(context)?.save ?? 'Save'),
        ),
      ],
    );
  }
}
