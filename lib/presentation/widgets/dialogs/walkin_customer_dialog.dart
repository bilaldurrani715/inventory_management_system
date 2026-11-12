import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';

class WalkInCustomerDialog extends StatefulWidget {
  final Map<String, String>? initialDetails;
  final bool isSupplier;

  const WalkInCustomerDialog({
    super.key,
    this.initialDetails,
    this.isSupplier = false,
  });

  static Future<Map<String, String>?> show(
    BuildContext context, {
    Map<String, String>? initialDetails,
    bool isSupplier = false,
  }) {
    return showDialog<Map<String, String>?>(
      context: context,
      builder: (_) => WalkInCustomerDialog(
        initialDetails: initialDetails,
        isSupplier: isSupplier,
      ),
    );
  }

  @override
  State<WalkInCustomerDialog> createState() => _WalkInCustomerDialogState();
}

class _WalkInCustomerDialogState extends State<WalkInCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _fatherNameCtrl;
  late final TextEditingController _cnicCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialDetails?['name'] ?? '');
    _fatherNameCtrl = TextEditingController(text: widget.initialDetails?['father_name'] ?? '');
    _cnicCtrl = TextEditingController(text: widget.initialDetails?['cnic'] ?? '');
    _phoneCtrl = TextEditingController(text: widget.initialDetails?['phone'] ?? '');
    _addressCtrl = TextEditingController(text: widget.initialDetails?['address'] ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _fatherNameCtrl.dispose();
    _cnicCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _importContact() async {
    final contact = await ContactHelper.pickContact();
    if (contact != null && mounted) {
      setState(() {
        if (contact['name']?.isNotEmpty ?? false) {
          _nameCtrl.text = contact['name']!;
        }
        if (contact['phone']?.isNotEmpty ?? false) {
          _phoneCtrl.text = contact['phone']!;
        }
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final result = <String, String>{
      'name': _nameCtrl.text.trim(),
      'father_name': _fatherNameCtrl.text.trim(),
      'cnic': _cnicCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
    };

    // If completely empty, treat as cancellation or empty
    if (result.values.every((v) => v.isEmpty)) {
      Navigator.pop(context, <String, String>{});
      return;
    }

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final hasInitial = widget.initialDetails != null &&
        widget.initialDetails!.values.any((v) => v.isNotEmpty);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0D9488).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.person_pin_outlined, color: Color(0xFF0D9488), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isSupplier ? 'Walk-in Seller Info' : 'Walk-in Customer Info',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  widget.isSupplier ? 'Saved for this Purchase Slip only' : 'Saved for this Bill / Invoice only',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.import_contacts, color: Color(0xFF0D9488)),
            tooltip: 'Import from Contacts',
            onPressed: _importContact,
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDFA),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFCCFBF1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16, color: Color(0xFF0D9488)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.isSupplier
                              ? 'These details will print directly on this purchase slip without creating a permanent account ledger.'
                              : 'These details will print directly on this invoice without creating a permanent account ledger.',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF115E59), height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: widget.isSupplier ? 'Seller Name *' : 'Customer Name *',
                    hintText: 'e.g. Ali Ahmed',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return widget.isSupplier ? 'Seller name is required' : 'Customer name is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _fatherNameCtrl,
                  decoration: const InputDecoration(
                    labelText: "Father's Name (S/O)",
                    hintText: 'e.g. Muhammad Ahmed',
                    prefixIcon: Icon(Icons.person_outline, size: 20),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cnicCtrl,
                  decoration: const InputDecoration(
                    labelText: 'CNIC / National ID No',
                    hintText: 'e.g. 35202-1234567-1',
                    prefixIcon: Icon(Icons.badge_outlined, size: 20),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  keyboardType: TextInputType.text,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Phone No',
                    hintText: 'e.g. 0300-1234567',
                    prefixIcon: Icon(Icons.phone_outlined, size: 20),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'e.g. Shop 4, Main Bazar, Lahore',
                    prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (hasInitial)
          TextButton.icon(
            icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
            label: const Text('Remove', style: TextStyle(color: Colors.red)),
            onPressed: () => Navigator.pop(context, <String, String>{}),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.check, size: 18),
          label: Text(widget.isSupplier ? 'Save for Slip' : 'Save for Bill'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0D9488),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: _submit,
        ),
      ],
    );
  }
}

