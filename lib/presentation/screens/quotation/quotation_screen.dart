import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:inventory_management_system/services/pdf_service.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';
import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:intl/intl.dart';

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
  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  final List<QuotationItemRow> _items = [];
  
  List<Map<String, dynamic>> _dbProducts = [];
  int _businessId = -1;
  final _currency = NumberFormat('#,##0.00');

  @override
  void initState() {
    super.initState();
    _loadBaseData();
    _addRow();
  }

  Future<void> _loadBaseData() async {
    _businessId = await UserDao.getActiveBusinessId();
    _dbProducts = await ProductDao.getAll(businessId: _businessId);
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

  Future<void> _shareWhatsApp() async {
    if (_items.isEmpty) return;

    final invoiceData = {
      'id': 'Quotation',
      'business_id': _businessId,
      'bill_no': 'Quotation',
      'invoice_no': 'Quotation',
      'created_at': DateTime.now().toIso8601String(),
      'display_date': DateTime.now().toIso8601String(),
      'amount': _grandTotal,
      'total': _grandTotal,
      'grand_total': _grandTotal,
    };

    final itemsData = _items.map((row) {
      return {
        'product_name': row.nameCtrl.text.trim().isEmpty ? 'Item' : row.nameCtrl.text.trim(),
        'quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_unit': row.unit,
        'price': double.tryParse(row.priceCtrl.text) ?? 0,
      };
    }).toList();

    final partyData = {
      'name': _customerNameCtrl.text.trim().isEmpty ? 'Customer' : _customerNameCtrl.text.trim(),
      'phone': _customerPhoneCtrl.text.trim(),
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
    final invoiceData = {
      'id': 'Quotation',
      'bill_no': 'Quotation',
      'invoice_no': 'Quotation',
      'created_at': DateTime.now().toIso8601String(),
      'amount': _grandTotal,
      'total': _grandTotal,
      'grand_total': _grandTotal,
    };

    final itemsData = _items.map((row) {
      return {
        'product_name': row.nameCtrl.text.trim().isEmpty ? 'Item' : row.nameCtrl.text.trim(),
        'quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_quantity': double.tryParse(row.qtyCtrl.text) ?? 1,
        'base_unit': row.unit,
        'price': double.tryParse(row.priceCtrl.text) ?? 0,
      };
    }).toList();

    final partyData = {
      'name': _customerNameCtrl.text.trim().isEmpty ? 'Customer' : _customerNameCtrl.text.trim(),
      'phone': _customerPhoneCtrl.text.trim(),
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
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)?.customQuotation ?? 'Custom Quotation'),
        actions: [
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
          const SizedBox(width: 16),
        ],
      ),
      body: Row(
        children: [
          if (showSidebar) const Sidebar(activeRoute: '/quotation'),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                  children: [
                    // Header
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _customerNameCtrl,
                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.customerNameOptional ?? 'Customer Name (Optional)', border: const OutlineInputBorder()),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: TextField(
                                controller: _customerPhoneCtrl,
                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.customerWhatsappOptional ?? 'Customer WhatsApp No. (Optional)', border: const OutlineInputBorder(), hintText: AppLocalizations.of(context)?.egPhone ?? 'e.g. +923001234567'),
                                keyboardType: TextInputType.phone,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.builder(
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
                                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.itemName ?? 'Item Name'),
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.search),
                                              tooltip: 'Pick from Database',
                                              onPressed: () => _pickProduct(row),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: row.qtyCtrl,
                                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.qty ?? 'Qty'),
                                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                                keyboardType: TextInputType.number,
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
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
                                        flex: 3,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: row.nameCtrl,
                                                decoration: InputDecoration(labelText: AppLocalizations.of(context)?.itemName ?? 'Item Name'),
                                                onChanged: (_) => _calculateTotals(),
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.search),
                                              tooltip: 'Pick from Database',
                                              onPressed: () => _pickProduct(row),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 1,
                                        child: TextField(
                                          controller: row.qtyCtrl,
                                          decoration: InputDecoration(labelText: AppLocalizations.of(context)?.qty ?? 'Qty'),
                                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => _calculateTotals(),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 2,
                                        child: TextField(
                                          controller: row.priceCtrl,
                                          decoration: InputDecoration(labelText: AppLocalizations.of(context)?.unitPrice ?? 'Unit Price'),
                                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d{0,2}'))],
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => _calculateTotals(),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 2,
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
                    ),
                    // Footer
                    Container(
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(20),
                            blurRadius: 4,
                            offset: const Offset(0, -2),
                          )
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _addRow,
                            icon: const Icon(Icons.add),
                            label: Text(AppLocalizations.of(context)?.addItem ?? 'Add Item'),
                          ),
                          Text(
                            '${AppLocalizations.of(context)?.totalPrefix ?? "Total: Rs "}${_currency.format(_grandTotal)}',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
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
