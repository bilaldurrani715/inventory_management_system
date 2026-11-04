import 'package:flutter/material.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:inventory_management_system/data/daos/business_settings_dao.dart';
import 'package:inventory_management_system/data/daos/product_custom_fields_dao.dart';
import 'package:inventory_management_system/data/daos/business_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';

class BusinessSettingsScreen extends StatefulWidget {
  final int businessId;
  const BusinessSettingsScreen({super.key, required this.businessId});

  @override
  State<BusinessSettingsScreen> createState() => _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState extends State<BusinessSettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _loading = true;

  final _prefixCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _salesmenListCtrl = TextEditingController();
  final _currencyCtrl = TextEditingController();
  final _secretPasswordCtrl = TextEditingController();
  bool _obscureSecretPassword = true;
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
      _salesmenListCtrl.text = settings['salesmen_list'] ?? '';
      _secretPasswordCtrl.text = settings['secret_password'] ?? '';
      _currencyCtrl.text = settings['currency'] ?? 'PKR';
      _template = settings['invoice_template'] ?? 'Standard';
      if (_template == 'classic') _template = 'Standard';
      if (_template == 'modern') _template = 'Modern';
      if (_template == 'thermal_80mm') _template = 'Thermal 80mm';
      if (_template == 'najid_urdu' || _template == 'Najid Urdu') _template = 'Najid Fancy Showroom';
      
      final validTemplates = [
        if (InvoiceTemplateConfig.showDefaultTemplates) 'Standard',
        if (InvoiceTemplateConfig.showDefaultTemplates) 'Modern',
        if (InvoiceTemplateConfig.showDefaultTemplates) 'Minimal',
        if (InvoiceTemplateConfig.showDefaultTemplates) 'Thermal 80mm',
        if (InvoiceTemplateConfig.showNajidTemplate) 'Najid Fancy Showroom',
        if (InvoiceTemplateConfig.showKhanbazTemplate) 'Khanbaz',
        if (InvoiceTemplateConfig.showHassanTemplate) 'Hassan Enterprises',
        if (InvoiceTemplateConfig.showMasterAutoTemplate) 'Master Auto',
        if (InvoiceTemplateConfig.showSufyanTemplate) 'Sufyan and Brothers',
      ];
      if (!validTemplates.contains(_template)) {
        _template = validTemplates.isNotEmpty ? validTemplates.first : 'Sufyan and Brothers';
      }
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
      'salesmen_list': _salesmenListCtrl.text.trim(),
      'secret_password': _secretPasswordCtrl.text,
      'currency': _currencyCtrl.text,
      'invoice_template': _template,
      'tax_enabled': _taxEnabled ? 1 : 0,
      'tax_percentage': _taxPercentage,
      'show_custom_details': _showCustomDetails ? 1 : 0,
    });
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.settingsSaved ?? 'Settings saved',
          ),
        ),
      );
  }


  Future<void> _deleteBusiness() async {
    final passwordCtrl = TextEditingController();
    bool obscureDialogPass = true;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning, color: Colors.red),
                SizedBox(width: 8),
                Text('Warning!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Are you sure you want to delete this business? All data related to this business will be hidden. This action cannot be undone.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscureDialogPass,
                  decoration: InputDecoration(
                    labelText: 'Enter Secret Password to Confirm',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureDialogPass
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () => setDialogState(
                        () => obscureDialogPass = !obscureDialogPass,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  if (passwordCtrl.text != _secretPasswordCtrl.text) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Incorrect secret password!'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text(
                  'Yes, Delete',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirm == true) {
      await BusinessDao.deleteBusiness(widget.businessId);
      final businesses = await UserDao.getAllBusinesses();
      if (businesses.isNotEmpty) {
        await UserDao.setActiveBusinessId(businesses.first['id'] as int);
      } else {
        await UserDao.clearActiveBusinessId();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Business deleted successfully!'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.dashboard, (route) => false);
      }
    }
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
              title: Text(
                AppLocalizations.of(context)?.addCustomField ??
                    'Add Custom Field',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Field Name (e.g. Brand)',
                    ),
                  ),
                  SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: type,
                    items: [
                      DropdownMenuItem(
                        value: 'text',
                        child: Text(
                          AppLocalizations.of(context)?.text ?? 'Text',
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'number',
                        child: Text(
                          AppLocalizations.of(context)?.number ?? 'Number',
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'date',
                        child: Text(
                          AppLocalizations.of(context)?.date ?? 'Date',
                        ),
                      ),
                    ],
                    onChanged: (val) => setDialogState(() => type = val!),
                    decoration: const InputDecoration(labelText: 'Field Type'),
                  ),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    title: Text(
                      AppLocalizations.of(context)?.requiredAlt ?? 'Required?',
                    ),
                    value: isRequired,
                    onChanged: (val) => setDialogState(() => isRequired = val!),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel'),
                ),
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
                  child: Text(AppLocalizations.of(context)?.add ?? 'Add'),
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
        title: Text(
          AppLocalizations.of(context)?.businessSettings ?? 'Business Settings',
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(
              text:
                  AppLocalizations.of(context)?.generalInvoice ??
                  'General & Invoice',
            ),
            Tab(
              text:
                  AppLocalizations.of(context)?.productCustomFields ??
                  'Product Custom Fields',
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [_buildGeneralTab(), _buildCustomFieldsTab()],
            ),
    );
  }

  Widget _buildGeneralTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          AppLocalizations.of(context)?.businessDetails ?? 'Business Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _phoneCtrl,
          decoration: const InputDecoration(
            labelText: 'Contact Number',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _addressCtrl,
          decoration: const InputDecoration(
            labelText: 'Business Address',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          AppLocalizations.of(context)?.securitySettings ?? 'Security Settings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _secretPasswordCtrl,
          obscureText: _obscureSecretPassword,
          decoration: InputDecoration(
            labelText: 'Business Default Secret Code (Fallback)',
            helperText: 'Fallback code if a Super Admin or user has not set their personal code',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(
                _obscureSecretPassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () {
                setState(() {
                  _obscureSecretPassword = !_obscureSecretPassword;
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          AppLocalizations.of(context)?.invoiceSettings ?? 'Invoice Settings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _prefixCtrl,
          decoration: const InputDecoration(
            labelText: 'Invoice Prefix (e.g. INV-)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _footerCtrl,
          decoration: InputDecoration(
            labelText: 'Invoice Footer Message',
            border: OutlineInputBorder(),
          ),
        ),
        if (InvoiceTemplateConfig.showSalesmanInInvoice) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _salesmenListCtrl,
            decoration: const InputDecoration(
              labelText: 'Salesmen / Order Bookers (Comma Separated, e.g. Ali Khan, Faheem K, Usman)',
              helperText: 'Enter names of salesmen separated by commas. These will be selectable when creating new transactions.',
              border: OutlineInputBorder(),
            ),
          ),
        ],
        SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _template,
          items: [
            if (InvoiceTemplateConfig.showDefaultTemplates)
              DropdownMenuItem(
                value: 'Standard',
                child: Text(
                  AppLocalizations.of(context)?.standardClassic ??
                      'Standard (Classic)',
                ),
              ),
            if (InvoiceTemplateConfig.showDefaultTemplates)
              DropdownMenuItem(
                value: 'Modern',
                child: Text(
                  AppLocalizations.of(context)?.modernColoredStylish ??
                      'Modern (Colored & Stylish)',
                ),
              ),
            if (InvoiceTemplateConfig.showDefaultTemplates)
              DropdownMenuItem(
                value: 'Minimal',
                child: Text(
                  AppLocalizations.of(context)?.minimalCleanSimple ??
                      'Minimal (Clean & Simple)',
                ),
              ),
            if (InvoiceTemplateConfig.showDefaultTemplates)
              DropdownMenuItem(
                value: 'Thermal 80mm',
                child: Text(
                  AppLocalizations.of(context)?.thermal80mmPos ??
                      'Thermal 80mm (POS)',
                ),
              ),
            if (InvoiceTemplateConfig.showNajidTemplate)
              DropdownMenuItem(
                value: 'Najid Fancy Showroom',
                child: Text('Najid Fancy Showroom'),
              ),
            if (InvoiceTemplateConfig.showKhanbazTemplate)
              DropdownMenuItem(
                value: 'Khanbaz',
                child: Text('Khanbaz Traders (Classic Grid)'),
              ),
            if (InvoiceTemplateConfig.showHassanTemplate)
              const DropdownMenuItem(
                value: 'Hassan Enterprises',
                child: Text('Hassan Enterprises (Pharma Distributor)'),
              ),
            if (InvoiceTemplateConfig.showMasterAutoTemplate)
              const DropdownMenuItem(
                value: 'Master Auto',
                child: Text('Master Auto (Sale Invoice)'),
              ),
            if (InvoiceTemplateConfig.showSufyanTemplate)
              const DropdownMenuItem(
                value: 'Sufyan and Brothers',
                child: Text('Sufyan and Brothers'),
              ),
          ],
          onChanged: (val) => setState(() => _template = val!),
          decoration: const InputDecoration(
            labelText: 'Invoice Template',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        if (_template == 'Standard' && InvoiceTemplateConfig.showDefaultTemplates)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                AppLocalizations.of(context)?.previewStandardTemplate ??
                    'Preview Standard Template',
              ),
              onPressed: () {
                PdfService.generateStandardInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {'bill_no': 'TEST-001', 'total': 1500},
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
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
        if (_template == 'Modern' && InvoiceTemplateConfig.showDefaultTemplates)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                AppLocalizations.of(context)?.previewModernTemplate ??
                    'Preview Modern Template',
              ),
              onPressed: () {
                PdfService.generateModernInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {'bill_no': 'TEST-001', 'total': 1500},
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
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
        if (_template == 'Minimal' && InvoiceTemplateConfig.showDefaultTemplates)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                AppLocalizations.of(context)?.previewMinimalTemplate ??
                    'Preview Minimal Template',
              ),
              onPressed: () {
                PdfService.generateMinimalInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {'bill_no': 'TEST-001', 'total': 1500},
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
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
        if (_template == 'Najid Fancy Showroom' && InvoiceTemplateConfig.showNajidTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text('Preview Najid Fancy Showroom Template'),
              onPressed: () {
                PdfService.generateNajidInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                    'received': 1000,
                    'balance': 500,
                  },
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
                  ],
                  share: true,
                );
              },
            ),
          ),
        if (_template == 'Thermal 80mm' && InvoiceTemplateConfig.showDefaultTemplates)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(
                AppLocalizations.of(context)?.previewThermal80mmTemplate ??
                    'Preview Thermal 80mm Template',
              ),
              onPressed: () {
                PdfService.generateThermalInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                    'received': 1000,
                    'balance': 500,
                  },
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
                  ],
                  share: true,
                );
              },
            ),
          ),
        if (_template == 'Khanbaz' && InvoiceTemplateConfig.showKhanbazTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text('Preview Khanbaz Traders Template'),
              onPressed: () {
                PdfService.generateKhanbazInvoicePdf(
                  party: {
                    'name': 'John Doe',
                    'phone': '123-456-7890',
                    'address': '123 Sample St',
                  },
                  invoice: {
                    'bill_no': 'TEST-001',
                    'total': 1500,
                    'received': 1000,
                    'balance': 500,
                  },
                  items: [
                    {
                      'quantity': 2,
                      'product_name': 'Computer Chair',
                      'price': 500,
                    },
                    {
                      'quantity': 1,
                      'product_name': 'Office Table',
                      'price': 500,
                    },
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
        if (_template == 'Hassan Enterprises' && InvoiceTemplateConfig.showHassanTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Hassan Enterprises (Pharma) Template'),
              onPressed: () {
                PdfService.generateHassanInvoicePdf(
                  party: {
                    'code': '2139',
                    'name': 'AL-HAFIZ MS',
                    'phone': '0300-1234567',
                    'address': 'Near muryali bilal abad',
                  },
                  invoice: {
                    'invoice_no': '6920',
                    'salesman': '0',
                    'summary_no': '0',
                    'gross_amount': 7968.75,
                    'discount': 2390.63,
                    'sales_tax': 0.0,
                    'further_tax': 0.0,
                    'total': 5578.00,
                    'advance_tax': 199.22,
                    'net_total': 5777.00,
                  },
                  items: [
                    {
                      'quantity': 4,
                      'product_name': 'PRU-RIM 120ML SYP',
                      'batch_number': '0',
                      'bonus': 0,
                      'price': 246.50,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                    {
                      'quantity': 1,
                      'product_name': 'PRU-RIM 120ML SYP',
                      'batch_number': '324',
                      'bonus': 0,
                      'price': 246.50,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                    {
                      'quantity': 5,
                      'product_name': 'IROBAT SYP',
                      'batch_number': '1178',
                      'bonus': 0,
                      'price': 246.50,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                    {
                      'quantity': 5,
                      'product_name': 'ISOMER SYP',
                      'batch_number': 'NS-638',
                      'bonus': 0,
                      'price': 505.75,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                    {
                      'quantity': 3,
                      'product_name': 'CIDONIL 120ML SYP',
                      'batch_number': 'NB-839',
                      'bonus': 0,
                      'price': 212.50,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                    {
                      'quantity': 5,
                      'product_name': 'SOMYARA CAP',
                      'batch_number': '26E057',
                      'bonus': 0,
                      'price': 467.50,
                      'discount_percent': 30.0,
                      'gst_percent': 0.0,
                      'further_tax': 0.0,
                      'company': 'NUTRABIOTIC PHARMA',
                    },
                  ],
                  share: true,
                  businessId: widget.businessId,
                  settings: {
                    'invoice_prefix': _prefixCtrl.text,
                    'invoice_footer': _footerCtrl.text,
                    'phone': _phoneCtrl.text,
                    'address': _addressCtrl.text,
                    'owner_name': 'Mrs. Sumrah Mahmood',
                  },
                );
              },
            ),
          ),
        if (_template == 'Master Auto' && InvoiceTemplateConfig.showMasterAutoTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Master Auto Template'),
              onPressed: () {
                PdfService.generateMasterAutoInvoicePdf(
                  party: {
                    'name': 'MASTER AUTOS BANNU',
                    'phone': '03369157172 - 03160196657',
                    'address': 'GTS ADDA BANNU',
                    'city': 'BANNU',
                  },
                  invoice: {
                    'invoice_no': 'SI-13191',
                    'bill_type': 'Cash',
                    'total': 17000,
                    'received': 17000,
                    'discount': 0,
                    'charges': 0,
                  },
                  items: [
                    {
                      'product_code': '240/N-(3-PCS)',
                      'product_name': 'AUTO MAIZER PAIP',
                      'brand': 'SPACO',
                      'quantity': 4,
                      'base_unit': 'Set',
                      'price': 1400,
                    },
                    {
                      'product_code': '260-TURBO N/M(3-PCS)',
                      'product_name': 'AUTO MAIZER PAIP',
                      'brand': 'SPACO',
                      'quantity': 2,
                      'base_unit': 'Set',
                      'price': 1500,
                    },
                    {
                      'product_code': '480/N-(3-PCS)',
                      'product_name': 'AUTO MAIZER PAIP',
                      'brand': 'SPACO',
                      'quantity': 4,
                      'base_unit': 'Set',
                      'price': 1400,
                    },
                    {
                      'product_code': '540/N-(4-PCS)',
                      'product_name': 'AUTO MAIZER PAIP',
                      'brand': 'SPACO',
                      'quantity': 2,
                      'base_unit': 'Set',
                      'price': 1400,
                    },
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
        if (_template == 'Sufyan and Brothers' && InvoiceTemplateConfig.showSufyanTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Sufyan and Brothers Template'),
              onPressed: () {
                PdfService.generateSufyanInvoicePdf(
                  party: {
                    'name': 'Ali Customer',
                    'phone': '0300-1234567',
                    'address': 'Kakki Adda Bannu',
                    'city': 'BANNU',
                  },
                  invoice: {
                    'invoice_no': '1076',
                    'bill_type': 'Cash',
                    'total': 5300,
                    'received': 0,
                    'discount': 0,
                    'charges': 0,
                  },
                  items: [
                    {
                      'product_name': 'Item 1',
                      'quantity': 2,
                      'base_unit': 'Pcs',
                      'price': 1500,
                    },
                    {
                      'product_name': 'Item 2',
                      'quantity': 1,
                      'base_unit': 'Pcs',
                      'price': 2300,
                    },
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
          
        const SizedBox(height: 32),
        Text(
          AppLocalizations.of(context)?.regionalTax ?? 'Regional & Tax',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _currencyCtrl,
          decoration: const InputDecoration(
            labelText: 'Currency Symbol',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: Text(
            AppLocalizations.of(context)?.enableGlobalTax ??
                'Enable Global Tax?',
          ),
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
        Text(
          AppLocalizations.of(context)?.productSettings ?? 'Product Settings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          title: Text(
            AppLocalizations.of(context)?.showCustomFieldsInAppLists ??
                'Show Custom Fields in App Lists?',
          ),
          subtitle: Text(
            AppLocalizations.of(
                  context,
                )?.ifDisabledCustomDetailsWillOnlyBeVisibleWhenYouViewOrEditAProduct ??
                'If disabled, custom details will only be visible when you view or edit a product.',
          ),
          value: _showCustomDetails,
          onChanged: (val) => setState(() => _showCustomDetails = val),
        ),

        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _saveGeneralSettings,
          style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
          child: Text(
            AppLocalizations.of(context)?.saveGeneralSettings ??
                'Save General Settings',
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _deleteBusiness,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red.shade50,
            foregroundColor: Colors.red,
            padding: const EdgeInsets.all(16),
            elevation: 0,
            side: const BorderSide(color: Colors.red, width: 1),
          ),
          child: const Text('Delete Business'),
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
              Text(
                AppLocalizations.of(context)?.definedFields ?? 'Defined Fields',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: _showAddFieldDialog,
                icon: const Icon(Icons.add),
                label: Text(
                  AppLocalizations.of(context)?.addField ?? 'Add Field',
                ),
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
                subtitle: Text(
                  'Type: ${field['type']} | Required: ${field['is_required'] == 1 ? 'Yes' : 'No'}',
                ),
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
    _salesmenListCtrl.dispose();
    _currencyCtrl.dispose();
    _secretPasswordCtrl.dispose();
    super.dispose();
  }
}
