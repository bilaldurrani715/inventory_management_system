import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:inventory_management_system/services/cloud_sync_service.dart';


class QuotationItemRow {
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController qtyCtrl = TextEditingController(text: '1');
  final TextEditingController priceCtrl = TextEditingController();
  String unit = 'PCS';
  double amount = 0.0;
}

class QuotationScreen extends StatefulWidget {
  const QuotationScreen({super.key});

  @override
  State<QuotationScreen> createState() => _QuotationScreenState();
}

class _QuotationScreenState extends State<QuotationScreen> {
  
  int? _selectedPartyId;
  String _selectedPartyName = '';
  String _selectedPartyPhone = '';
  double _selectedPartyBalance = 0.0;
  String _selectedPartyType = 'customer';
  double _selectedPartyTotalBusiness = 0.0;
  double _selectedPartyTotalCash = 0.0;
  final _paidAmountCtrl = TextEditingController();
  final _previousAmountCtrl = TextEditingController();
  final _partyNameCtrl = TextEditingController();
  final _partyPhoneCtrl = TextEditingController();
  List<Map<String, dynamic>> _parties = [];

  final List<QuotationItemRow> _items = [];
  
  List<Map<String, dynamic>> _dbProducts = [];
  int _businessId = -1;
  final _currency = NumberFormat('#,##0.00');
  DateTime _selectedDate = DateTime.now();

  @override
  void dispose() {
    CloudSyncService().syncFinishedTrigger.removeListener(_loadBaseData);
    _paidAmountCtrl.dispose();
    _previousAmountCtrl.dispose();
    _partyNameCtrl.dispose();
    _partyPhoneCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadBaseData();
    _addRow();
    CloudSyncService().syncFinishedTrigger.addListener(_loadBaseData);
  }


  Future<void> _loadBaseData() async {
    _businessId = await UserDao.getActiveBusinessId();
    _dbProducts = await ProductDao.getAll(businessId: _businessId);
    _parties = await PartyDao.getAll(_businessId);
    setState(() {});
  }

  void _addRow() {
    setState(() {
      _items.add(QuotationItemRow());
    });
  }

  void _removeRow(int index) {
    setState(() {
      _items.removeAt(index);
    });
    _calculateTotals();
  }

  void _calculateTotals() {
    for (var row in _items) {
      final qty = double.tryParse(row.qtyCtrl.text) ?? 0;
      final price = double.tryParse(row.priceCtrl.text) ?? 0;
      row.amount = double.parse((qty * price).toStringAsFixed(2));
    }
    setState(() {});
  }

  double get _grandTotal {
    return double.parse(_items.fold(0.0, (sum, row) => sum + row.amount).toStringAsFixed(2));
  }

  Future<void> _pickProduct(QuotationItemRow row) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        return _ProductSearchDialog(products: _dbProducts);
      },
    );

    if (result != null) {
      setState(() {
        row.nameCtrl.text = result['name'] ?? result['display_name'] ?? 'Product';
        row.priceCtrl.text = (result['sale_price'] ?? 0).toString();
        row.unit = result['unit'] ?? 'PCS';
      });
      _calculateTotals();
    }
  }


  Future<void> _updatePartyBalance(int partyId) async {
    final summary = await PartyDao.partySummaryByItems(partyId);
    setState(() {
      _selectedPartyTotalBusiness = summary['total'] ?? 0;
      _selectedPartyTotalCash = summary['cash'] ?? 0;
      _selectedPartyBalance = summary['balance'] ?? 0;
      if (_selectedPartyBalance == 0) {
        _previousAmountCtrl.clear();
      } else {
        _previousAmountCtrl.text = _selectedPartyBalance.abs().toStringAsFixed(2);
      }
    });
  }

  Future<void> _pickParty() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) {
        return _PartySearchDialog(parties: _parties);
      },
    );

    if (result != null) {
      setState(() {
        _selectedPartyId = result['id'];
        _selectedPartyName = result['name'] ?? '';
        _partyNameCtrl.text = _selectedPartyName;
        _selectedPartyPhone = result['phone'] ?? '';
        _partyPhoneCtrl.text = _selectedPartyPhone;
        _selectedPartyType = result['type'] ?? 'customer';
      });
      await _updatePartyBalance(result['id']);
    }
  }

  Future<void> _showAddPartyDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final balanceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String type = 'customer';

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Add Party'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: type,
                    items: const [
                      DropdownMenuItem(value: 'customer', child: Text('Customer')),
                      DropdownMenuItem(value: 'supplier', child: Text('Supplier')),
                    ],
                    onChanged: (v) => setDialog(() => type = v!),
                    decoration: const InputDecoration(labelText: 'Party Type'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Name',
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.contacts),
                        tooltip: 'Import from Contacts',
                        onPressed: () async {
                          final contact = await ContactHelper.pickContact();
                          if (contact != null) {
                            setDialog(() {
                              nameCtrl.text = contact['name'] ?? '';
                              if (contact['phone']?.isNotEmpty ?? false) {
                                phoneCtrl.text = contact['phone']!;
                              }
                            });
                          }
                        },
                      ),
                    ),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: balanceCtrl,
                    decoration: const InputDecoration(labelText: 'Previous Balance (optional)'),
                    keyboardType: TextInputType.number,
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
              child: Text(AppLocalizations.of(context)?.save ?? 'Save'),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                
                final id = await PartyDao.insertParty(
                  businessId: _businessId,
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                  address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                  type: type,
                  previousBalance: double.tryParse(balanceCtrl.text.trim()),
                );
                
                await _loadBaseData();
                setState(() {
                  _selectedPartyId = id;
                  _selectedPartyName = nameCtrl.text.trim();
                  _partyNameCtrl.text = _selectedPartyName;
                  _selectedPartyPhone = phoneCtrl.text.trim();
                  _partyPhoneCtrl.text = _selectedPartyPhone;
                  _selectedPartyBalance = 0.0;
                });
                
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareWhatsApp() async {
    if (_items.isEmpty) return;

    double previousBalance = double.tryParse(_previousAmountCtrl.text) ?? 0;
    double paid = double.tryParse(_paidAmountCtrl.text) ?? 0;
    double currentBalance = 0;
    if (_selectedPartyType == 'customer') {
      currentBalance = previousBalance + _grandTotal - paid;
    } else {
      currentBalance = previousBalance - _grandTotal + paid;
    }
    final invoiceData = {

      'id': 'Quotation',
      'business_id': _businessId,
      'bill_no': 'Quotation',
      'invoice_no': 'Quotation',
      'created_at': _selectedDate.toIso8601String(),
      'display_date': _selectedDate.toIso8601String(),
      'payment_date': _selectedDate.toIso8601String(),
      'date': _selectedDate.toIso8601String(),
      'amount': _grandTotal,
      'total': _grandTotal,
      'grand_total': _grandTotal,
      'received': paid,
      'previous_balance': previousBalance,
      'current_balance': currentBalance,
    };

    final itemsData = _items.map((row) {
      return {
        'product_name': row.nameCtrl.text.trim().isEmpty ? 'Item' : row.nameCtrl.text.trim(),
        'quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_unit': InvoiceTemplateConfig.showProductUnit ? row.unit : '',
        'sale_unit': InvoiceTemplateConfig.showProductUnit ? row.unit : '',
        'price': double.tryParse(row.priceCtrl.text) ?? 0,
      };
    }).toList();

    final partyData = {
      'id': _selectedPartyId,
      'name': _partyNameCtrl.text.trim().isEmpty
          ? (_selectedPartyName.isEmpty ? 'Customer' : _selectedPartyName)
          : _partyNameCtrl.text.trim(),
      'phone': _partyPhoneCtrl.text.trim().isEmpty
          ? _selectedPartyPhone
          : _partyPhoneCtrl.text.trim(),
    };

    await PdfService.generateInvoicePdf(
      invoice: invoiceData,
      items: itemsData,
      party: partyData,
      share: true, // Generate and trigger native share sheet
      context: context,
    );
  }

  Future<void> _generatePdf() async {
    double previousBalance = double.tryParse(_previousAmountCtrl.text) ?? 0;
    double paid = double.tryParse(_paidAmountCtrl.text) ?? 0;
    double currentBalance = 0;
    if (_selectedPartyType == 'customer') {
      currentBalance = previousBalance + _grandTotal - paid;
    } else {
      currentBalance = previousBalance - _grandTotal + paid;
    }
    final invoiceData = {

      'id': 'Quotation',
      'business_id': _businessId,
      'bill_no': 'Quotation',
      'invoice_no': 'Quotation',
      'created_at': _selectedDate.toIso8601String(),
      'display_date': _selectedDate.toIso8601String(),
      'payment_date': _selectedDate.toIso8601String(),
      'date': _selectedDate.toIso8601String(),
      'amount': _grandTotal,
      'total': _grandTotal,
      'grand_total': _grandTotal,
      'received': paid,
      'previous_balance': previousBalance,
      'current_balance': currentBalance,
    };

    final itemsData = _items.map((row) {
      return {
        'product_name': row.nameCtrl.text.trim().isEmpty ? 'Item' : row.nameCtrl.text.trim(),
        'quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_unit': InvoiceTemplateConfig.showProductUnit ? row.unit : '',
        'sale_unit': InvoiceTemplateConfig.showProductUnit ? row.unit : '',
        'price': double.tryParse(row.priceCtrl.text) ?? 0,
      };
    }).toList();

    final partyData = {
      'id': _selectedPartyId,
      'name': _partyNameCtrl.text.trim().isEmpty
          ? (_selectedPartyName.isEmpty ? 'Customer' : _selectedPartyName)
          : _partyNameCtrl.text.trim(),
      'phone': _partyPhoneCtrl.text.trim().isEmpty
          ? _selectedPartyPhone
          : _partyPhoneCtrl.text.trim(),
    };

    await PdfService.generateInvoicePdf(
      invoice: invoiceData,
      items: itemsData,
      party: partyData,
      share: false,
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final showSidebar = width >= 900;

    return Scaffold(
      drawer: showSidebar ? null : const Sidebar(activeRoute: '/quotation'),
      appBar: showSidebar
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              leading: Builder(
                builder: (ctx) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                ),
              ),
              title: Text(
                AppLocalizations.of(context)?.customQuotation ?? 'Custom Quotation',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              centerTitle: true,
              elevation: 0,
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1152D4),
              actions: [
                IconButton(
                  onPressed: _shareWhatsApp,
                  icon: const Icon(Icons.share, color: Colors.green),
                  tooltip: AppLocalizations.of(context)?.whatsapp ?? 'WhatsApp',
                ),
                IconButton(
                  onPressed: _generatePdf,
                  icon: const Icon(Icons.picture_as_pdf, color: Colors.blue),
                  tooltip: AppLocalizations.of(context)?.generatePdf ?? 'Generate PDF',
                ),
                const SizedBox(width: 8),
              ],
            ),
      body: Row(
        children: [
          if (showSidebar) const Sidebar(activeRoute: '/quotation'),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16.0, right: 16.0, top: 16.0),
                    child: CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  if (showSidebar)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocalizations.of(context)?.customQuotation ?? 'Custom Quotation',
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  onPressed: _shareWhatsApp,
                                  icon: const Icon(Icons.share),
                                  label: Text(AppLocalizations.of(context)?.whatsapp ?? 'WhatsApp'),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: _generatePdf,
                                  icon: const Icon(Icons.picture_as_pdf),
                                  label: Text(AppLocalizations.of(context)?.generatePdf ?? 'Generate PDF'),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Header
                  SliverToBoxAdapter(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          children: [
                            Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _partyNameCtrl,
                                        decoration: InputDecoration(
                                          labelText: AppLocalizations.of(context)?.party ?? 'Customer / Supplier Name (Custom or Select)',
                                          hintText: 'Type temporary name or tap search to select saved...',
                                          border: const OutlineInputBorder(),
                                          suffixIcon: IconButton(
                                            icon: const Icon(Icons.search, color: Colors.blue),
                                            tooltip: 'Select from Saved List',
                                            onPressed: _pickParty,
                                          ),
                                        ),
                                        onChanged: (val) {
                                          setState(() {
                                            if (_selectedPartyId != null) {
                                              _selectedPartyId = null;
                                              _selectedPartyTotalBusiness = 0;
                                              _selectedPartyTotalCash = 0;
                                              _selectedPartyBalance = 0;
                                            }
                                            _selectedPartyName = val;
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.person_add_alt_1, color: Colors.green, size: 30),
                                      onPressed: _showAddPartyDialog,
                                      tooltip: 'Save New Party to Database (Permanent)',
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _partyPhoneCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Phone Number (Optional for Temporary Quotation)',
                                          border: OutlineInputBorder(),
                                        ),
                                        keyboardType: TextInputType.phone,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () async {
                                          final d = await showDatePicker(
                                            context: context,
                                            initialDate: _selectedDate,
                                            firstDate: DateTime(2000),
                                            lastDate: DateTime(2100),
                                          );
                                          if (d != null) {
                                            setState(() => _selectedDate = d);
                                          }
                                        },
                                        child: InputDecorator(
                                          decoration: InputDecoration(
                                            labelText: AppLocalizations.of(context)?.date ?? 'Bill / Quotation Date',
                                            prefixIcon: const Icon(Icons.calendar_today, color: Colors.blue),
                                            border: const OutlineInputBorder(),
                                          ),
                                          child: Text(
                                            DateFormat('dd MMM yyyy').format(_selectedDate),
                                            style: const TextStyle(fontSize: 16),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (_selectedPartyId != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8.0, left: 4.0),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _selectedPartyType == 'customer' 
                                        ? 'Total Sales: ${_currency.format(_selectedPartyTotalBusiness)} | Received: ${_currency.format(_selectedPartyTotalCash)} | Receivable: ${_currency.format(_selectedPartyBalance.abs())}'
                                        : 'Total Purchases: ${_currency.format(_selectedPartyTotalBusiness)} | Paid: ${_currency.format(_selectedPartyTotalCash)} | Payable: ${_currency.format(_selectedPartyBalance.abs())}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 16),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _previousAmountCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Previous Amount / Balance',
                                      border: OutlineInputBorder(),
                                    ),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: _paidAmountCtrl,
                                    decoration: const InputDecoration(
                                      labelText: 'Received / Advance Amount',
                                      border: OutlineInputBorder(),
                                    ),
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 16),
                  ),
                  SliverList.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                          final row = _items[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  if (constraints.maxWidth < 600) {
                                    return Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: row.nameCtrl,
                                                decoration: InputDecoration(
                                                  labelText: AppLocalizations.of(context)?.itemName ?? 'Item Name (Custom or Select)',
                                                  hintText: 'Type temporary name or search...',
                                                ),
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.search, color: Colors.blue),
                                              tooltip: 'Select from Saved Products',
                                              onPressed: () => _pickProduct(row),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: TextField(
                                                controller: row.qtyCtrl,
                                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.qty ?? 'Qty'),
                                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                                keyboardType: TextInputType.number,
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            if (InvoiceTemplateConfig.showProductUnit) ...[
                                              const SizedBox(width: 8),
                                              Expanded(
                                                flex: 2,
                                                child: DropdownButtonFormField<String>(
                                                  value: row.unit,
                                                  isExpanded: true,
                                                  decoration: const InputDecoration(
                                                    labelText: 'Unit',
                                                    contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                                  ),
                                                  items: const [
                                                    DropdownMenuItem(value: 'PCS', child: Text('PCS')),
                                                    DropdownMenuItem(value: 'KG', child: Text('KG')),
                                                    DropdownMenuItem(value: 'FT', child: Text('Feet')),
                                                    DropdownMenuItem(value: 'M', child: Text('Meter')),
                                                    DropdownMenuItem(value: 'TON', child: Text('Ton')),
                                                    DropdownMenuItem(value: 'SET', child: Text('Set')),
                                                    DropdownMenuItem(value: 'SETS', child: Text('Sets')),
                                                    DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                                                    DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                                                    DropdownMenuItem(value: 'NONE', child: Text('NONE')),
                                                  ],
                                                  onChanged: (v) => setState(() => row.unit = v ?? 'PCS'),
                                                ),
                                              ),
                                            ],
                                            const SizedBox(width: 8),
                                            Expanded(
                                              flex: 3,
                                              child: TextField(
                                                controller: row.priceCtrl,
                                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.unitPrice ?? 'Unit Price'),
                                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                                keyboardType: TextInputType.number,
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: FittedBox(
                                                alignment: Alignment.centerLeft,
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  '${AppLocalizations.of(context)?.amountPrefix ?? "Amount: Rs "}${_currency.format(row.amount)}',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete, color: Colors.red),
                                              onPressed: () => _removeRow(index),
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(
                                        flex: 6,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: row.nameCtrl,
                                                decoration: InputDecoration(
                                                  labelText: AppLocalizations.of(context)?.itemName ?? 'Item Name (Custom or Select)',
                                                  hintText: 'Type temporary name or search...',
                                                ),
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.search, color: Colors.blue),
                                              tooltip: 'Select from Saved Products',
                                              onPressed: () => _pickProduct(row),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 2,
                                        child: TextField(
                                          controller: row.qtyCtrl,
                                          decoration: InputDecoration(labelText: AppLocalizations.of(context)?.qty ?? 'Qty'),
                                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => _calculateTotals(),
                                        ),
                                      ),
                                      if (InvoiceTemplateConfig.showProductUnit) ...[
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 3,
                                          child: DropdownButtonFormField<String>(
                                            value: row.unit,
                                            isExpanded: true,
                                            decoration: const InputDecoration(
                                              labelText: 'Unit',
                                              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                                            ),
                                            items: const [
                                              DropdownMenuItem(value: 'PCS', child: Text('PCS')),
                                              DropdownMenuItem(value: 'KG', child: Text('KG')),
                                              DropdownMenuItem(value: 'FT', child: Text('Feet')),
                                              DropdownMenuItem(value: 'M', child: Text('Meter')),
                                              DropdownMenuItem(value: 'TON', child: Text('Ton')),
                                              DropdownMenuItem(value: 'SET', child: Text('Set')),
                                              DropdownMenuItem(value: 'SETS', child: Text('Sets')),
                                              DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                                              DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                                              DropdownMenuItem(value: 'NONE', child: Text('NONE')),
                                            ],
                                            onChanged: (v) => setState(() => row.unit = v ?? 'PCS'),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 4,
                                        child: TextField(
                                          controller: row.priceCtrl,
                                          decoration: InputDecoration(labelText: AppLocalizations.of(context)?.unitPrice ?? 'Unit Price'),
                                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => _calculateTotals(),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 4,
                                        child: FittedBox(
                                          alignment: Alignment.centerLeft,
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            '${AppLocalizations.of(context)?.amountPrefix ?? "Amount: Rs "}${_currency.format(row.amount)}',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete, color: Colors.red),
                                        onPressed: () => _removeRow(index),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          );
                        },
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 24),
                  ),
                ],
              ),
            ),
          ),
          // Fixed Bottom Footer Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(20),
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                )
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ElevatedButton.icon(
                    onPressed: _addRow,
                    icon: const Icon(Icons.add),
                    label: Text(AppLocalizations.of(context)?.addItem ?? 'Add Item'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    ),
                  ),
                  Text(
                    '${AppLocalizations.of(context)?.totalPrefix ?? "Total: Rs "}${_currency.format(_grandTotal)}',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ],
),
    );
  }
}

class _ProductSearchDialog extends StatefulWidget {
  final List<Map<String, dynamic>> products;
  const _ProductSearchDialog({required this.products});

  @override
  State<_ProductSearchDialog> createState() => _ProductSearchDialogState();
}

class _ProductSearchDialogState extends State<_ProductSearchDialog> {
  late List<Map<String, dynamic>> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.products;
  }

  void _filter(String query) {
    setState(() {
      if (query.isEmpty) {
        _filtered = widget.products;
      } else {
        _filtered = widget.products.where((p) {
          final n = (p['name'] ?? p['display_name'] ?? '').toString().toLowerCase();
          return n.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalizations.of(context)?.pickProduct ?? 'Pick Product'),
      content: SizedBox(
        width: 400,
        height: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(hintText: AppLocalizations.of(context)?.search ?? 'Search...', prefixIcon: const Icon(Icons.search)),
              onChanged: _filter,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: _filtered.length,
                itemBuilder: (context, index) {
                  final p = _filtered[index];
                  final n = p['name'] ?? p['display_name'] ?? 'Unknown';
                  final sp = p['sale_price'] ?? 0;
                  return ListTile(
                    title: Text(n),
                    subtitle: Text('Price: $sp'),
                    onTap: () => Navigator.pop(context, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel')),
      ],
    );
  }
}

class _PartySearchDialog extends StatefulWidget {
  final List<Map<String, dynamic>> parties;
  const _PartySearchDialog({required this.parties});

  @override
  State<_PartySearchDialog> createState() => _PartySearchDialogState();
}

class _PartySearchDialogState extends State<_PartySearchDialog> {
  late List<Map<String, dynamic>> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = widget.parties;
  }

  void _filter(String query) {
    setState(() {
      if (query.isEmpty) {
        _filtered = widget.parties;
      } else {
        _filtered = widget.parties.where((p) {
          final n = (p['name'] ?? '').toString().toLowerCase();
          return n.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppLocalizations.of(context)?.search ?? 'Search Party'),
      content: SizedBox(
        width: 400,
        height: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: InputDecoration(hintText: AppLocalizations.of(context)?.search ?? 'Search...', prefixIcon: const Icon(Icons.search)),
              onChanged: _filter,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: _filtered.length,
                itemBuilder: (context, index) {
                  final p = _filtered[index];
                  return ListTile(
                    title: Text(p['name'] ?? ''),
                    subtitle: Text(p['type']?.toString().toUpperCase() ?? ''),
                    onTap: () => Navigator.pop(context, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(AppLocalizations.of(context)?.cancel ?? 'Cancel')),
      ],
    );
  }
}
