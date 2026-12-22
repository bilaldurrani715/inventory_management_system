import 'package:inventory_management_system/data/daos/sale_custom_fields_dao.dart';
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
  String _businessType = 'GENERAL';
  bool _askCustomerFatherName = false;
  bool _askCustomerCnic = false;
  bool _enableImeiSerial = false;
  bool _printImeiOnInvoice = true;
  AppLocalizations? get loc => AppLocalizations.of(context);

  // Custom Fields
  List<Map<String, dynamic>> _customFields = [];
  List<Map<String, dynamic>> _saleCustomFields = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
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
        if (InvoiceTemplateConfig.showSalmanMobileTemplate) 'Salman Mobile',
        if (InvoiceTemplateConfig.showRazaTemplate) 'Raza and Ahmad',
        if (InvoiceTemplateConfig.showInamKhattakTemplate) 'Inam Khattak',
      ];
      if (!validTemplates.contains(_template)) {
        _template = validTemplates.isNotEmpty ? validTemplates.first : 'Sufyan and Brothers';
      }
      _taxEnabled = (settings['tax_enabled'] ?? 0) == 1;
      _taxPercentage = (settings['tax_percentage'] ?? 0.0) as double;
      _showCustomDetails = (settings['show_custom_details'] ?? 1) == 1;
      _businessType = settings['business_type'] ?? 'GENERAL';
      _askCustomerFatherName = (settings['ask_customer_father_name'] ?? 0) == 1;
      _askCustomerCnic = (settings['ask_customer_cnic'] ?? 0) == 1;
      _enableImeiSerial = (settings['enable_imei_serial'] ?? 0) == 1;
      _printImeiOnInvoice = (settings['print_imei_on_invoice'] ?? 1) == 1;
    }

    _customFields = await ProductCustomFieldsDao.getFields(widget.businessId);
    _saleCustomFields = await SaleCustomFieldsDao.getFields(widget.businessId);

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
      'business_type': _businessType,
      'ask_customer_father_name': _askCustomerFatherName ? 1 : 0,
      'ask_customer_cnic': _askCustomerCnic ? 1 : 0,
      'enable_imei_serial': _enableImeiSerial ? 1 : 0,
      'print_imei_on_invoice': _printImeiOnInvoice ? 1 : 0,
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
            title: Row(
              children: [
                const Icon(Icons.warning, color: Colors.red),
                const SizedBox(width: 8),
                Text(loc?.warning ?? 'Warning!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  loc?.deleteBusinessConfirmMsg ?? 'Are you sure you want to delete this business? All data related to this business will be hidden. This action cannot be undone.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: passwordCtrl,
                  obscureText: obscureDialogPass,
                  decoration: InputDecoration(
                    labelText: loc?.enterSecretPasswordToConfirm ?? 'Enter Secret Password to Confirm',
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
                child: Text(loc?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () {
                  if (passwordCtrl.text != _secretPasswordCtrl.text) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(loc?.incorrectSecretPassword ?? 'Incorrect secret password!'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text(
                  loc?.yesDelete ?? 'Yes, Delete',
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
          SnackBar(
            content: Text(loc?.businessDeletedSuccessfully ?? 'Business deleted successfully!'),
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
                      labelText: loc?.fieldNameBrand ?? 'Field Name (e.g. Brand)',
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
                    decoration: InputDecoration(labelText: loc?.fieldType ?? 'Field Type'),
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
            Tab(
              text: loc?.saleInvoiceAttributes ?? 'Sale Invoice Attributes',
            ),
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
                _buildSaleCustomFieldsTab(),
              ],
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
          decoration: InputDecoration(
            labelText: loc?.contactNumber ?? 'Contact Number',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _addressCtrl,
          decoration: InputDecoration(
            labelText: loc?.businessAddress ?? 'Business Address',
            border: const OutlineInputBorder(),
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
            labelText: loc?.businessDefaultSecretCodeFallback ?? 'Business Default Secret Code (Fallback)',
            helperText: loc?.fallbackCodeIfSuperAdminNotSet ?? 'Fallback code if a Super Admin or user has not set their personal code',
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
          decoration: InputDecoration(
            labelText: loc?.invoicePrefixEg ?? 'Invoice Prefix (e.g. INV-)',
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _footerCtrl,
          decoration: InputDecoration(
            labelText: loc?.invoiceFooterMessage ?? 'Invoice Footer Message',
            border: OutlineInputBorder(),
          ),
        ),
        if (InvoiceTemplateConfig.showSalesmanInInvoice) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _salesmenListCtrl,
            decoration: InputDecoration(
              labelText: loc?.salesmenOrderBookersCommaSeparated ?? 'Salesmen / Order Bookers (Comma Separated, e.g. Ali Khan, Faheem K, Usman)',
              helperText: loc?.enterNamesOfSalesmenSeparatedByCommas ?? 'Enter names of salesmen separated by commas. These will be selectable when creating new transactions.',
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
                child: Text(loc?.najidFancyShowroom ?? 'Najid Fancy Showroom'),
              ),
            if (InvoiceTemplateConfig.showKhanbazTemplate)
              DropdownMenuItem(
                value: 'Khanbaz',
                child: Text(loc?.khanbazTradersClassicGrid ?? 'Khanbaz Traders (Classic Grid)'),
              ),
            if (InvoiceTemplateConfig.showHassanTemplate)
              DropdownMenuItem(
                value: 'Hassan Enterprises',
                child: Text(loc?.hassanEnterprisesPharma ?? 'Hassan Enterprises (Pharma Distributor)'),
              ),
            if (InvoiceTemplateConfig.showMasterAutoTemplate)
              DropdownMenuItem(
                value: 'Master Auto',
                child: Text(loc?.masterAutoSaleInvoice ?? 'Master Auto (Sale Invoice)'),
              ),
            if (InvoiceTemplateConfig.showSufyanTemplate)
              DropdownMenuItem(
                value: 'Sufyan and Brothers',
                child: Text(loc?.sufyanAndBrothers ?? 'Sufyan and Brothers'),
              ),
            if (InvoiceTemplateConfig.showSalmanMobileTemplate)
              DropdownMenuItem(
                value: 'Salman Mobile',
                child: Text(loc?.salmanMobileBannu ?? 'Salman Mobile (Bannu Sale & Purchase)'),
              ),
            if (InvoiceTemplateConfig.showRazaTemplate)
              DropdownMenuItem(
                value: 'Raza and Ahmad',
                child: Text(loc?.razaAndAhmadTraders ?? 'Raza and Ahmad Traders'),
              ),
            if (InvoiceTemplateConfig.showInamKhattakTemplate)
              const DropdownMenuItem(
                value: 'Inam Khattak',
                child: Text('Inam Khattak Iron Store'),
              ),
          ],
          onChanged: (val) => setState(() => _template = val!),
          decoration: InputDecoration(
            labelText: loc?.invoiceTemplate ?? 'Invoice Template',
            border: const OutlineInputBorder(),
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
              label: Text(loc?.previewNajidFancyShowroomTemplate ?? 'Preview Najid Fancy Showroom Template'),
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
              label: Text(loc?.previewKhanbazTradersTemplate ?? 'Preview Khanbaz Traders Template'),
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
              label: Text(loc?.previewHassanEnterprisesTemplate ?? 'Preview Hassan Enterprises (Pharma) Template'),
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
              label: Text(loc?.previewMasterAutoTemplate ?? 'Preview Master Auto Template'),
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
              label: Text(loc?.previewSufyanAndBrothersTemplate ?? 'Preview Sufyan and Brothers Template'),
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
        if (_template == 'Salman Mobile' && InvoiceTemplateConfig.showSalmanMobileTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(loc?.previewSalmanMobileTemplate ?? 'Preview Salman Mobile Template'),
              onPressed: () {
                PdfService.generateSalmanMobileInvoicePdf(
                  party: {
                    'name': 'Ali Khan',
                    'father_name': 'Muhammad Khan',
                    'cnic': '35202-1234567-1',
                    'phone': '0300-1234567',
                    'address': 'Bannu City',
                  },
                  invoice: {
                    'bill_no': '83',
                    'created_at': DateTime.now().toIso8601String(),
                    'total': 135000.0,
                    'paid_amount': 135000.0,
                    'discount': 0.0,
                  },
                  items: [
                    {
                      'product_name': 'iPhone 15 Pro Max',
                      'quantity': 1,
                      'price': 135000.0,
                      'custom_attributes': '{"Model": "256GB Natural Titanium", "IMEI": "358291048291048", "Warranty": "10 Months"}',
                      'serial_no': '358291048291048',
                    },
                  ],
                  businessId: widget.businessId,
                  settings: {
                    'name': 'Salman Mobile',
                    'phone': _phoneCtrl.text.isNotEmpty ? _phoneCtrl.text : '0331-27172278',
                    'address': _addressCtrl.text.isNotEmpty ? _addressCtrl.text : 'Shop # 12 Pennel Plaza, Ground Floor Bannu',
                  },
                  context: context,
                );
              },
            ),
          ),
        if (_template == 'Raza and Ahmad' && InvoiceTemplateConfig.showRazaTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(loc?.previewRazaTemplate ?? 'Preview Raza and Ahmad Template'),
              onPressed: () {
                PdfService.generateRazaInvoicePdf(
                  party: {
                    'name': 'Haji Muhammad Khan',
                    'phone': '0333-1234567',
                    'address': 'Main Bazar Bannu City',
                  },
                  invoice: {
                    'bill_no': '011068',
                    'created_at': DateTime.now().toIso8601String(),
                    'total': 48500.0,
                    'paid_amount': 40000.0,
                    'received': 40000.0,
                  },
                  items: [
                    {
                      'product_name': 'چائے سپریم (Supreme Tea 1kg)',
                      'quantity': 5,
                      'price': 1450.0,
                      'base_unit': 'Pcs',
                    },
                    {
                      'product_name': 'حبیب کوکنگ آئل (Habib Oil 5L)',
                      'quantity': 2,
                      'price': 2850.0,
                      'base_unit': 'Tin',
                    },
                    {
                      'product_name': 'چینی (Sugar 50kg Bag)',
                      'quantity': 10,
                      'price': 3550.0,
                      'base_unit': 'Bag',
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
                  context: context,
                );
              },
            ),
          ),
        if (_template == 'Inam Khattak' && InvoiceTemplateConfig.showInamKhattakTemplate)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Preview Inam Khattak Template'),
              onPressed: () {
                PdfService.generateInamKhattakInvoicePdf(
                  party: {
                    'name': 'سلیم سر چوکارہ سپلائیرز',
                    'phone': '0333-1234567',
                    'address': 'لتمبر',
                  },
                  invoice: {
                    'bill_no': '14448',
                    'created_at': DateTime.now().toIso8601String(),
                    'total': 36100.0,
                    'paid_amount': 36100.0,
                    'received': 36100.0,
                  },
                  items: [
                    {
                      'product_name': 'سریا 1/2',
                      'quantity': 164.5,
                      'price': 214.0,
                      'base_unit': 'kg',
                    },
                    {
                      'product_name': 'بائنڈنگ وائر',
                      'quantity': 1,
                      'price': 400.0,
                      'base_unit': 'kg',
                    },
                    {
                      'product_name': 'مزدوری',
                      'quantity': 1,
                      'price': 497.0,
                      'base_unit': '',
                    },
                  ],
                  share: true,
                  businessId: widget.businessId,
                  settings: {
                    'invoice_prefix': _prefixCtrl.text,
                    'invoice_footer': _footerCtrl.text,
                    'phone': _phoneCtrl.text,
                    'address': _addressCtrl.text,
                    'currency': _currencyCtrl.text,
                    'invoice_template': _template,
                  },
                  context: context,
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
          decoration: InputDecoration(
            labelText: loc?.currencySymbol ?? 'Currency Symbol',
            border: const OutlineInputBorder(),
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
        Text(
          loc?.businessNatureClientSaleFields ?? 'Business Nature & Client/Sale Fields',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          loc?.configureExtraClientDetailsDesc ?? 'Configure extra client details (like Father Name, CNIC) or IMEI / Serial number tracking based on your business nature.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: _businessType,
          decoration: InputDecoration(
            labelText: loc?.businessTypePreset ?? 'Business Type Preset',
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: 'GENERAL',
              child: Text(loc?.generalRetailGroceryStandard ?? 'General Retail / Grocery (Standard Checkout)'),
            ),
            DropdownMenuItem(
              value: 'MOBILE_ELECTRONICS',
              child: Text(loc?.mobileElectronicsImeiCnic ?? 'Mobile & Electronics (IMEI + CNIC + Father Name)'),
            ),
            DropdownMenuItem(
              value: 'CUSTOM',
              child: Text(loc?.customConfiguration ?? 'Custom Configuration'),
            ),
          ],
          onChanged: (val) {
            if (val == null) return;
            setState(() {
              _businessType = val;
              if (val == 'MOBILE_ELECTRONICS') {
                _askCustomerFatherName = true;
                _askCustomerCnic = true;
                _enableImeiSerial = true;
                _printImeiOnInvoice = true;
              } else if (val == 'GENERAL') {
                _askCustomerFatherName = false;
                _askCustomerCnic = false;
                _enableImeiSerial = false;
              }
            });
          },
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          title: Text(loc?.askCustomerFatherName ?? 'Ask Customer Father Name'),
          subtitle: Text(loc?.requiredForMobileSalesDesc ?? 'Required for mobile sales, hire purchase / installments, and legal verification'),
          value: _askCustomerFatherName,
          onChanged: (val) => setState(() {
            _askCustomerFatherName = val;
            _businessType = 'CUSTOM';
          }),
        ),
        SwitchListTile(
          title: Text(loc?.askCustomerCnicNationalId ?? 'Ask Customer CNIC / National ID'),
          subtitle: Text(loc?.recordNationalIdBuyerDesc ?? 'Record National ID of buyer (anti-theft & police verification)'),
          value: _askCustomerCnic,
          onChanged: (val) => setState(() {
            _askCustomerCnic = val;
            _businessType = 'CUSTOM';
          }),
        ),
        SwitchListTile(
          title: Text(loc?.enableImeiSerialTrackingOnSales ?? 'Enable IMEI / Serial Number Tracking on Sales'),
          subtitle: Text(loc?.allowsEnteringScanningImeiDesc ?? 'Allows entering or scanning IMEI/Serial number for each phone/device sold'),
          value: _enableImeiSerial,
          onChanged: (val) => setState(() {
            _enableImeiSerial = val;
            _businessType = 'CUSTOM';
          }),
        ),
        SwitchListTile(
          title: Text(loc?.printImeiCustomerDetailsOnReceipt ?? 'Print IMEI & Customer Details on Receipt'),
          subtitle: Text(loc?.displayImeiCnicFatherNameDesc ?? 'Display IMEI number, CNIC, and Father Name on thermal & PDF invoices'),
          value: _printImeiOnInvoice,
          onChanged: (val) => setState(() => _printImeiOnInvoice = val),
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
          child: Text(loc?.deleteBusiness ?? 'Delete Business'),
        ),
      ],
    );
  }

  
  Future<void> _showAddSaleFieldDialog({String? initialName}) async {
    final nameCtrl = TextEditingController(text: initialName ?? '');
    String type = 'text';
    bool isRequired = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(loc?.addSaleInvoiceAttribute ?? 'Add Sale Invoice Attribute'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc?.saleAttributeCaptureNotice ?? 'This field will be captured during sale and saved only on the sale invoice (e.g. IMEI, Model, Engine No).',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        'IMEI Number',
                        'Phone Model',
                        'Warranty Period',
                        'Engine No',
                        'Chassis No',
                        'Color / Variant',
                      ].map((preset) {
                        return ActionChip(
                          label: Text(preset, style: const TextStyle(fontSize: 11)),
                          onPressed: () {
                            setDialogState(() {
                              nameCtrl.text = preset;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: loc?.attributeNameRequired ?? 'Attribute Name *',
                        hintText: loc?.attributeNameHint ?? 'e.g. IMEI 1, Battery Health',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: type,
                      items: [
                        DropdownMenuItem(value: 'text', child: Text(loc?.text ?? 'Text')),
                        DropdownMenuItem(value: 'number', child: Text(loc?.number ?? 'Number')),
                        DropdownMenuItem(value: 'date', child: Text(loc?.date ?? 'Date')),
                      ],
                      onChanged: (val) => setDialogState(() => type = val!),
                      decoration: InputDecoration(labelText: loc?.fieldType ?? 'Field Type', border: const OutlineInputBorder()),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(loc?.requiredOnCheckout ?? 'Required on Checkout?'),
                      value: isRequired,
                      onChanged: (val) => setDialogState(() => isRequired = val!),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(loc?.cancel ?? 'Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    final activeBizId = await UserDao.getActiveBusinessId();
                    final targetBizId = widget.businessId > 0 ? widget.businessId : activeBizId;
                    await SaleCustomFieldsDao.addField({
                      'business_id': targetBizId,
                      'name': nameCtrl.text.trim(),
                      'type': type,
                      'is_required': isRequired ? 1 : 0,
                      'sort_order': _saleCustomFields.length,
                    });
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    _loadData();
                  },
                  child: Text(loc?.addAttribute ?? 'Add Attribute'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteSaleField(int id) async {
    await SaleCustomFieldsDao.deleteField(id);
    _loadData();
  }

  Widget _buildSaleCustomFieldsTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Sale Invoice Attributes',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Product attributes recorded only at sale time & saved on the invoice.',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _showAddSaleFieldDialog(),
                icon: const Icon(Icons.add, size: 16),
                label: Text(loc?.addAttribute ?? 'Add Attribute'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _saleCustomFields.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.dashboard_customize_outlined, size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        Text(
                          loc?.noSaleInvoiceAttributesDefined ?? 'No Sale Invoice Attributes Defined',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          loc?.addFieldsLikeImeiDesc ?? 'Add fields like IMEI, Phone Model, Warranty, Chassis No, or Color to capture them whenever an item is sold.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 14),
                              label: Text(loc?.plusImeiNumber ?? '+ IMEI Number'),
                              onPressed: () => _showAddSaleFieldDialog(initialName: 'IMEI Number'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 14),
                              label: Text(loc?.plusPhoneModel ?? '+ Phone Model'),
                              onPressed: () => _showAddSaleFieldDialog(initialName: 'Phone Model'),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 14),
                              label: Text(loc?.plusWarrantyPeriod ?? '+ Warranty Period'),
                              onPressed: () => _showAddSaleFieldDialog(initialName: 'Warranty Period'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: _saleCustomFields.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final field = _saleCustomFields[index];
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFF0FDFA),
                        child: Icon(Icons.label_outline, color: Color(0xFF0D9488), size: 18),
                      ),
                      title: Text(field['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${loc?.typeColon ?? "Type:"} ${field['type']} | ${loc?.requiredOnSaleColon ?? "Required on sale:"} ${field['is_required'] == 1 ? (loc?.yes ?? "Yes") : (loc?.no ?? "No")}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _deleteSaleField(field['id']),
                        tooltip: loc?.deleteFieldTooltip ?? 'Delete field',
                      ),
                    );
                  },
                ),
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
                  '${loc?.typeColon ?? "Type:"} ${field['type']} | ${loc?.requiredColon ?? "Required:"} ${field['is_required'] == 1 ? (loc?.yes ?? "Yes") : (loc?.no ?? "No")}',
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
