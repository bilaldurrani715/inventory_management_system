import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/data/daos/product_custom_fields_dao.dart';
import 'package:inventory_management_system/services/pdf_service.dart';

class BusinessSettingsScreen extends StatefulWidget {
  final int businessId;
  const BusinessSettingsScreen({super.key, required this.businessId});

  @override
  State<BusinessSettingsScreen> createState() => _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState extends State<BusinessSettingsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = true;

  final _prefixCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _currencyCtrl = TextEditingController();
  final _secretPasswordCtrl = TextEditingController();
  String _template = 'Standard';
  bool _taxEnabled = false;
  double _taxPercentage = 0.0;
  bool _showCustomDetails = true;

  // Custom Fields
  List<Map<String, dynamic>> _customFields = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    final settings = await BusinessSettingsDao.getSettings(widget.businessId);
    if (settings != null) {
      _prefixCtrl.text = settings['invoice_prefix'] ?? '';
      _phoneCtrl.text = settings['phone'] ?? '';
      _addressCtrl.text = settings['address'] ?? '';
      _footerCtrl.text = settings['invoice_footer'] ?? '';
      _secretPasswordCtrl.text = settings['secret_password'] ?? '';
      _currencyCtrl.text = settings['currency'] ?? 'PKR';
      _template = settings['invoice_template'] ?? 'Standard';
      if (_template == 'classic') _template = 'Standard';
      if (_template == 'modern') _template = 'Modern';
      if (_template == 'thermal_80mm') _template = 'Thermal 80mm';
      if (_template == 'najid_urdu') _template = 'Najid Urdu';
      _taxEnabled = (settings['tax_enabled'] ?? 0) == 1;
      _taxPercentage = (settings['tax_percentage'] ?? 0.0) as double;
      _showCustomDetails = (settings['show_custom_details'] ?? 1) == 1;
    }

    _customFields = await ProductCustomFieldsDao.getFields(widget.businessId);
    
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveGeneralSettings() async {
    await BusinessSettingsDao.saveSettings(widget.businessId, {
      'invoice_prefix': _prefixCtrl.text,
      'phone': _phoneCtrl.text,
      'address': _addressCtrl.text,
      'invoice_footer': _footerCtrl.text,
      'secret_password': _secretPasswordCtrl.text,
      'currency': _currencyCtrl.text,
      'invoice_template': _template,
      'tax_enabled': _taxEnabled ? 1 : 0,
      'tax_percentage': _taxPercentage,
      'show_custom_details': _showCustomDetails ? 1 : 0,
    });
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  void _showAddFieldDialog() {
    final nameCtrl = TextEditingController();
    String type = 'text';
    bool isRequired = false;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Custom Field'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Field Name (e.g. Brand)'),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    items: const [
                      DropdownMenuItem(value: 'text', child: Text('Text')),
                      DropdownMenuItem(value: 'number', child: Text('Number')),
                      DropdownMenuItem(value: 'date', child: Text('Date')),
                    ],
                    onChanged: (val) => setDialogState(() => type = val!),
                    decoration: const InputDecoration(labelText: 'Field Type'),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    title: const Text('Required?'),
                    value: isRequired,
                    onChanged: (val) => setDialogState(() => isRequired = val!),
                  ),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () async {
                    if (nameCtrl.text.isEmpty) return;
                    await ProductCustomFieldsDao.addField({
                      'business_id': widget.businessId,
                      'name': nameCtrl.text,
                      'type': type,
                      'is_required': isRequired ? 1 : 0,
                      'sort_order': _customFields.length,
                    });
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    _loadData();
                  },
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteField(int id) async {
    await ProductCustomFieldsDao.deleteField(id);
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Settings'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'General & Invoice'),
            Tab(text: 'Product Custom Fields'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildGeneralTab(),
                _buildCustomFieldsTab(),
              ],
            ),
    );
  }

  Widget _buildGeneralTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Business Details', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        TextFormField(
          controller: _phoneCtrl,
          decoration: const InputDecoration(labelText: 'Contact Number', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _addressCtrl,
          decoration: const InputDecoration(labelText: 'Business Address', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 32),
        const Text('Security Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        TextFormField(
          controller: _secretPasswordCtrl,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Secret Password (for product buy price)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 32),
        const Text('Invoice Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        TextField(
          controller: _prefixCtrl,
          decoration: const InputDecoration(labelText: 'Invoice Prefix (e.g. INV-)', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _footerCtrl,
          decoration: const InputDecoration(labelText: 'Invoice Footer Message', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _template,
          items: const [
            DropdownMenuItem(value: 'Standard', child: Text('Standard (Classic)')),
            DropdownMenuItem(value: 'Modern', child: Text('Modern (Colored & Stylish)')),
            DropdownMenuItem(value: 'Minimal', child: Text('Minimal (Clean & Simple)')),
            DropdownMenuItem(value: 'Thermal 80mm', child: Text('Thermal 80mm (POS)')),
            DropdownMenuItem(value: 'Najid Urdu', child: Text('Najid Urdu (Custom RTL)')),
          ],
          onChanged: (val) => setState(() => _template = val!),
          decoration: const InputDecoration(labelText: 'Invoice Template', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        if (_template == 'Standard')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Standard Template'),
              onPressed: () {
                PdfService.generateStandardInvoicePdf(
                  party: {'name': 'John Doe'},
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                  },
                  items: [
                    {'quantity': 2, 'product_name': 'Computer Chair', 'price': 500},
                    {'quantity': 1, 'product_name': 'Office Table', 'price': 500},
                  ],
                  share: true,
                  businessId: widget.businessId,
                  settings: {
                    'invoice_prefix': _prefixCtrl.text,
                    'invoice_footer': _footerCtrl.text,
                    'phone': _phoneCtrl.text,
                    'address': _addressCtrl.text,
                  },
                );
              },
            ),
          ),
        if (_template == 'Modern')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Modern Template'),
              onPressed: () {
                PdfService.generateModernInvoicePdf(
                  party: {'name': 'John Doe'},
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                  },
                  items: [
                    {'quantity': 2, 'product_name': 'Computer Chair', 'price': 500},
                    {'quantity': 1, 'product_name': 'Office Table', 'price': 500},
                  ],
                  share: true,
                  businessId: widget.businessId,
                  settings: {
                    'invoice_prefix': _prefixCtrl.text,
                    'invoice_footer': _footerCtrl.text,
                    'phone': _phoneCtrl.text,
                    'address': _addressCtrl.text,
                  },
                );
              },
            ),
          ),
        if (_template == 'Minimal')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Minimal Template'),
              onPressed: () {
                PdfService.generateMinimalInvoicePdf(
                  party: {'name': 'John Doe'},
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                  },
                  items: [
                    {'quantity': 2, 'product_name': 'Computer Chair', 'price': 500},
                    {'quantity': 1, 'product_name': 'Office Table', 'price': 500},
                  ],
                  share: true,
                  businessId: widget.businessId,
                  settings: {
                    'invoice_prefix': _prefixCtrl.text,
                    'invoice_footer': _footerCtrl.text,
                    'phone': _phoneCtrl.text,
                    'address': _addressCtrl.text,
                  },
                );
              },
            ),
          ),
        if (_template == 'Najid Urdu')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Najid Urdu Template'),
              onPressed: () {
                PdfService.generateNajidInvoicePdf(
                  party: {'name': 'John Doe'},
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                    'received': 1000,
                    'balance': 500,
                  },
                  items: [
                    {'quantity': 2, 'product_name': 'Computer Chair', 'price': 500},
                    {'quantity': 1, 'product_name': 'Office Table', 'price': 500},
                  ],
                  share: true,
                );
              },
            ),
          ),
        if (_template == 'Thermal 80mm')
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Thermal 80mm Template'),
              onPressed: () {
                PdfService.generateThermalInvoicePdf(
                  party: {'name': 'John Doe'},
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                    'received': 1000,
                    'balance': 500,
                  },
                  items: [
                    {'quantity': 2, 'product_name': 'Computer Chair', 'price': 500},
                    {'quantity': 1, 'product_name': 'Office Table', 'price': 500},
                  ],
                  share: true,
                );
              },
            ),
          ),
        const SizedBox(height: 32),
        const Text('Regional & Tax', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        TextField(
          controller: _currencyCtrl,
          decoration: const InputDecoration(labelText: 'Currency Symbol', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Enable Global Tax?'),
          value: _taxEnabled,
          onChanged: (val) => setState(() => _taxEnabled = val),
        ),
        if (_taxEnabled)
          Slider(
            value: _taxPercentage,
            min: 0,
            max: 50,
            divisions: 100,
            label: '${_taxPercentage.toStringAsFixed(1)}%',
            onChanged: (val) => setState(() => _taxPercentage = val),
          ),
        const SizedBox(height: 24),
        const Text('Product Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SwitchListTile(
          title: const Text('Show Custom Fields in App Lists?'),
          subtitle: const Text('If disabled, custom details will only be visible when you view or edit a product.'),
          value: _showCustomDetails,
          onChanged: (val) => setState(() => _showCustomDetails = val),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _saveGeneralSettings,
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
          child: const Text('Save General Settings'),
        ),
      ],
    );
  }

  Widget _buildCustomFieldsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Defined Fields', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ElevatedButton.icon(
                onPressed: _showAddFieldDialog,
                icon: const Icon(Icons.add),
                label: const Text('Add Field'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _customFields.length,
            itemBuilder: (context, index) {
              final field = _customFields[index];
              return ListTile(
                title: Text(field['name']),
                subtitle: Text('Type: ${field['type']} | Required: ${field['is_required'] == 1 ? 'Yes' : 'No'}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _deleteField(field['id']),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _prefixCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _footerCtrl.dispose();
    _currencyCtrl.dispose();
    _secretPasswordCtrl.dispose();
    super.dispose();
  }
}
