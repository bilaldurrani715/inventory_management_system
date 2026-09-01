import 'package:flutter/material.dart';

import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/data/daos/direct_sales_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';

class DirectSalesForm extends StatefulWidget {
  /// null = ADD, not null = EDIT
  final Map<String, dynamic>? sale;

  const DirectSalesForm({super.key, this.sale});

  @override
  State<DirectSalesForm> createState() => _DirectSalesFormState();
}

class _DirectSalesFormState extends State<DirectSalesForm> {
  int? selectedSupplierId;
  int? selectedCustomerId;
  int? selectedProductId;

  DateTime selectedDate = DateTime.now();

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> products = [];

  final qtyCtrl = TextEditingController();
  final buyCtrl = TextEditingController();
  final saleCtrl = TextEditingController();

  late DirectSalesDao dao;
  late int currentBusinessId;

  bool _loading = true;

  /* ========================= INIT ========================= */

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    qtyCtrl.dispose();
    buyCtrl.dispose();
    saleCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final db = await DatabaseHelper.instance.database;
    dao = DirectSalesDao(db);
    currentBusinessId = await UserDao.getActiveBusinessId();

    await _loadBaseData();
    _prefillIfEdit();

    setState(() => _loading = false);
  }

  void _prefillIfEdit() {
    if (widget.sale == null) return;

    final s = widget.sale!;
    selectedSupplierId = s['supplier_id'];
    selectedCustomerId = s['customer_id'];
    selectedProductId = s['product_id'];

    qtyCtrl.text = s['quantity'].toString();
    buyCtrl.text = s['buy_price'].toString();
    saleCtrl.text = s['sale_price'].toString();
    selectedDate = DateTime.parse(s['created_at']);
  }

  Future<void> _loadBaseData() async {
    suppliers = await PartyDao.getByType(
      businessId: currentBusinessId,
      type: 'supplier',
    );

    customers = await PartyDao.getByType(
      businessId: currentBusinessId,
      type: 'customer',
    );

    products = await ProductDao.getAll(businessId: currentBusinessId);
  }

  /* ========================= ADD PARTY ========================= */

  Future<void> _showAddPartyDialog(String type) async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final balanceCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(type == 'supplier' ? 'Add Supplier' : 'Add Customer'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                        nameCtrl.text = contact['name'] ?? '';
                        if (contact['phone']?.isNotEmpty ?? false) {
                          phoneCtrl.text = contact['phone']!;
                        }
                      }
                    },
                  ),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                  hintText: 'Enter business or shipping address',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: balanceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Previous Balance (optional)',
                  hintText: 'Enter opening balance if any',
                ),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            child: const Text('Save'),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;

              final exists = await PartyDao.partyExists(
                businessId: currentBusinessId,
                name: nameCtrl.text.trim(),
                type: type,
              );

              if (exists) {
                _msg('$type already exists');
                return;
              }

              final id = await PartyDao.insertParty(
                businessId: currentBusinessId,
                name: nameCtrl.text.trim(),
                phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                address: addressCtrl.text.trim().isEmpty ? null : addressCtrl.text.trim(),
                type: type,
                previousBalance: double.tryParse(balanceCtrl.text.trim()),
              );

              await _loadBaseData();

              setState(() {
                if (type == 'supplier') selectedSupplierId = id;
                if (type == 'customer') selectedCustomerId = id;
              });

              if (!mounted) return;
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }

  /* ========================= ADD PRODUCT ========================= */

  Future<void> _showAddProductDialog() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    String unit = 'PCS';
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Add Product'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                if (InvoiceTemplateConfig.showProductUnit) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: unit,
                    items: const [
                      DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                      DropdownMenuItem(value: 'KG', child: Text('KG')),
                      DropdownMenuItem(value: 'M', child: Text('Meter')),
                      DropdownMenuItem(value: 'SET', child: Text('Set')),
                      // DropdownMenuItem(value: 'SETS', child: Text('Sets')),
                      DropdownMenuItem(value: 'CTN', child: Text('Carton')),
                      DropdownMenuItem(value: 'DOZ', child: Text('Dozzen(12)')),
                      DropdownMenuItem(value: 'NONE', child: Text('NONE')),
                    ],
                    onChanged: (v) => setDialog(() => unit = v!),
                    decoration: const InputDecoration(labelText: 'Unit'),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: priceCtrl,
                  decoration: const InputDecoration(labelText: 'Sale Price'),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              child: const Text('Save'),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: double.tryParse(priceCtrl.text) ?? 0,
                  costPrice: 0,
                );

                products = await ProductDao.getAll(
                  businessId: currentBusinessId,
                );

                setState(() {
                  selectedProductId = products.last['id'];
                });

                if (!context.mounted) return;
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, dynamic>?> _searchDialog({
    required String label,
    required List<Map<String, dynamic>> items,
  }) async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> filtered = List.from(items);

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            void filter(String value) {
              setStateDialog(() {
                filtered = items
                    .where(
                      (e) => e['name'].toString().toLowerCase().contains(
                        value.toLowerCase(),
                      ),
                    )
                    .toList();
              });
            }

            return AlertDialog(
              title: Text('Search $label'),
              content: SizedBox(
                width: MediaQuery.of(context).size.width * 0.85,
                height: 450,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Type to search...',
                      ),
                      onChanged: filter,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final item = filtered[i];

                          return ListTile(
                            title: Text(item['name']),
                            subtitle: label == 'Product' && item['stock'] != null
                                ? () {
                                    final stock = (item['stock'] as num).toDouble();
                                    final formattedStock = StockFormatter.format(
                                      stock,
                                      item['unit'] ?? 'PCS',
                                      isSubUnitEnabled: item['is_sub_unit_enabled'] == 1,
                                      conversionRate: (item['conversion_rate'] as num?)?.toDouble() ?? 1.0,
                                      subUnit: item['sub_unit'] ?? '',
                                    );
                                    return Text(
                                      'Stock: $formattedStock',
                                      style: TextStyle(
                                        color: stock <= 0 ? Colors.red : Colors.green,
                                        fontSize: 12,
                                      ),
                                    );
                                  }()
                                : null,
                            onTap: () {
                              Navigator.pop(context, item);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /* ========================= SAVE ========================= */

  Future<void> _save() async {
    if (selectedSupplierId == null ||
        selectedCustomerId == null ||
        selectedProductId == null ||
        qtyCtrl.text.isEmpty ||
        buyCtrl.text.isEmpty ||
        saleCtrl.text.isEmpty) {
      _msg('Fill all required fields');
      return;
    }

    if (widget.sale == null) {
      await dao.insert(
        businessId: currentBusinessId,
        supplierId: selectedSupplierId!,
        customerId: selectedCustomerId!,
        productId: selectedProductId!,
        quantity: int.parse(qtyCtrl.text),
        buyPrice: double.parse(buyCtrl.text),
        salePrice: double.parse(saleCtrl.text),
        createdAt: selectedDate,
      );
    } else {
      await dao.update(
        id: widget.sale!['id'],
        supplierId: selectedSupplierId!,
        customerId: selectedCustomerId!,
        productId: selectedProductId!,
        quantity: int.parse(qtyCtrl.text),
        buyPrice: double.parse(buyCtrl.text),
        salePrice: double.parse(saleCtrl.text),
        createdAt: selectedDate,
      );
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: ListView(
        shrinkWrap: true,
        children: [
          Text(
            widget.sale == null ? 'Add Direct Sale' : 'Edit Direct Sale',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          _row(
            label: 'Supplier',
            items: suppliers,
            value: selectedSupplierId,
            onChanged: (v) => setState(() => selectedSupplierId = v),
            onAdd: () => _showAddPartyDialog('supplier'),
          ),
          const SizedBox(height: 12),

          _row(
            label: 'Customer',
            items: customers,
            value: selectedCustomerId,
            onChanged: (v) => setState(() => selectedCustomerId = v),
            onAdd: () => _showAddPartyDialog('customer'),
          ),
          const SizedBox(height: 12),

          _row(
            label: 'Product',
            items: products,
            value: selectedProductId,
            onChanged: (v) => setState(() => selectedProductId = v),
            onAdd: _showAddProductDialog,
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 450) {
                return Column(
                  children: [
                    TextField(
                      controller: qtyCtrl,
                      decoration: const InputDecoration(labelText: 'Quantity'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: buyCtrl,
                      decoration: const InputDecoration(labelText: 'Buy Price'),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: saleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Sale Price',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: qtyCtrl,
                      decoration: const InputDecoration(labelText: 'Quantity'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: buyCtrl,
                      decoration: const InputDecoration(labelText: 'Buy Price'),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: saleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Sale Price',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          TextButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text(selectedDate.toIso8601String().split('T').first),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (d != null) {
                setState(() => selectedDate = d);
              }
            },
          ),

          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.save),
              label: const Text('Save'),
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row({
    required String label,
    required List<Map<String, dynamic>> items,
    required int? value,
    required ValueChanged<int?> onChanged,
    required VoidCallback onAdd,
  }) {
    final selectedItem = items.firstWhere((e) => e['id'] == value, orElse: () => {});
    final rawName = selectedItem['name'] ?? '';
    
    String stockText = '';
    if (label == 'Product' && selectedItem['stock'] != null) {
      final stock = (selectedItem['stock'] as num).toDouble();
      final formattedStock = StockFormatter.format(
        stock,
        selectedItem['unit'] ?? 'PCS',
        isSubUnitEnabled: selectedItem['is_sub_unit_enabled'] == 1,
        conversionRate: (selectedItem['conversion_rate'] as num?)?.toDouble() ?? 1.0,
        subUnit: selectedItem['sub_unit'] ?? '',
      );
      stockText = ' (Stock: $formattedStock)';
    }

    final selectedName = rawName.isEmpty ? '' : '$rawName$stockText';

    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () async {
              final result = await _searchDialog(label: label, items: items);

              if (result != null) {
                onChanged(result['id']);
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: label),
              child: Text(
                value == null ? 'Select $label' : selectedName,
                style: TextStyle(
                  color: value == null
                      ? Colors.grey
                      : Theme.of(context).textTheme.bodyMedium!.color,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(icon: const Icon(Icons.add), onPressed: onAdd),
      ],
    );
  }

  void _msg(String t) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }
}
