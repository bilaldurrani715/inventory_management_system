import 'package:flutter/material.dart';

import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/core/utils/stock_formatter.dart';
import 'package:inventory_management_system/data/daos/direct_sales_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/config/invoice_template_config.dart';
import 'package:inventory_management_system/core/utils/contact_helper.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/data/daos/bank_account_dao.dart';

class DirectSaleProductItem {
  int? productId;
  final TextEditingController qtyCtrl;
  final TextEditingController buyCtrl;
  final TextEditingController saleCtrl;

  DirectSaleProductItem({
    this.productId,
    String quantity = '',
    String buyPrice = '',
    String salePrice = '',
  })  : qtyCtrl = TextEditingController(text: quantity),
        buyCtrl = TextEditingController(text: buyPrice),
        saleCtrl = TextEditingController(text: salePrice);

  int get quantity => int.tryParse(qtyCtrl.text.trim()) ?? 0;
  double get buyPrice => double.tryParse(buyCtrl.text.trim()) ?? 0.0;
  double get salePrice => double.tryParse(saleCtrl.text.trim()) ?? 0.0;

  double get totalBuy => double.parse((quantity * buyPrice).toStringAsFixed(4));
  double get totalSale => double.parse((quantity * salePrice).toStringAsFixed(4));
  double get profit => double.parse((totalSale - totalBuy).toStringAsFixed(4));

  bool get isValid => productId != null && quantity > 0 && buyPrice >= 0 && salePrice >= 0;

  void dispose() {
    qtyCtrl.dispose();
    buyCtrl.dispose();
    saleCtrl.dispose();
  }
}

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

  final List<DirectSaleProductItem> items = [];

  DateTime selectedDate = DateTime.now();

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> bankAccounts = [];

  String paymentType = 'cash'; // 'cash' | 'bank'
  int? selectedBankAccountId;
  final bankCtrl = TextEditingController();
  final accCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  final noteCtrl = TextEditingController();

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
    for (final item in items) {
      item.dispose();
    }
    bankCtrl.dispose();
    accCtrl.dispose();
    refCtrl.dispose();
    noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final db = await DatabaseHelper.instance.database;
    dao = DirectSalesDao(db);
    currentBusinessId = await UserDao.getActiveBusinessId();

    await _loadBaseData();
    _prefillIfEdit();

    if (items.isEmpty) {
      _addItem();
    }

    setState(() => _loading = false);
  }

  void _addItem() {
    final item = DirectSaleProductItem();
    item.qtyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    item.buyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    item.saleCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    items.add(item);
  }

  void _removeItem(int index) {
    if (items.length <= 1) return;
    final item = items.removeAt(index);
    item.dispose();
    setState(() {});
  }

  void _prefillIfEdit() {
    if (widget.sale == null) return;

    final s = widget.sale!;
    selectedSupplierId = s['supplier_id'];
    selectedCustomerId = s['customer_id'];

    final item = DirectSaleProductItem(
      productId: s['product_id'],
      quantity: s['quantity'].toString(),
      buyPrice: s['buy_price'].toString(),
      salePrice: s['sale_price'].toString(),
    );
    item.qtyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    item.buyCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    item.saleCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    items.add(item);

    paymentType = s['payment_type']?.toString().toLowerCase() == 'bank' ? 'bank' : 'cash';
    selectedBankAccountId = s['bank_account_id'] as int?;
    bankCtrl.text = s['bank_name'] ?? '';
    accCtrl.text = s['account_number'] ?? '';
    refCtrl.text = s['transaction_ref'] ?? '';
    noteCtrl.text = s['note'] ?? '';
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
    bankAccounts = await BankAccountDao.getAllAccounts(currentBusinessId);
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

  Future<void> _showAddProductDialog({int? itemIndex}) async {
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

                final salePrice = double.tryParse(priceCtrl.text) ?? 0;
                final newId = await ProductDao.insertProduct(
                  businessId: currentBusinessId,
                  name: nameCtrl.text.trim(),
                  saleUnit: unit,
                  salePrice: salePrice,
                  costPrice: 0,
                );

                products = await ProductDao.getAll(
                  businessId: currentBusinessId,
                );

                setState(() {
                  if (itemIndex != null && itemIndex < items.length) {
                    items[itemIndex].productId = newId;
                    if (items[itemIndex].saleCtrl.text.isEmpty && salePrice > 0) {
                      items[itemIndex].saleCtrl.text = salePrice.toString();
                    }
                  }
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
    if (selectedSupplierId == null) {
      _msg('Please select a Supplier');
      return;
    }
    if (selectedCustomerId == null) {
      _msg('Please select a Customer');
      return;
    }

    if (items.isEmpty) {
      _msg('Please add at least one product');
      return;
    }

    for (int i = 0; i < items.length; i++) {
      final it = items[i];
      if (it.productId == null) {
        _msg('Please select a product for Item #${i + 1}');
        return;
      }
      if (it.quantity <= 0) {
        _msg('Please enter a valid quantity (> 0) for Item #${i + 1}');
        return;
      }
      if (it.buyCtrl.text.trim().isEmpty || it.buyPrice < 0) {
        _msg('Please enter a valid buy price for Item #${i + 1}');
        return;
      }
      if (it.saleCtrl.text.trim().isEmpty || it.salePrice < 0) {
        _msg('Please enter a valid sale price for Item #${i + 1}');
        return;
      }
    }

    if (widget.sale == null) {
      for (final item in items) {
        await dao.insert(
          businessId: currentBusinessId,
          supplierId: selectedSupplierId!,
          customerId: selectedCustomerId!,
          productId: item.productId!,
          quantity: item.quantity,
          buyPrice: item.buyPrice,
          salePrice: item.salePrice,
          createdAt: selectedDate,
          paymentType: paymentType,
          bankAccountId: paymentType == 'bank' ? selectedBankAccountId : null,
          bankName: paymentType == 'bank' ? bankCtrl.text.trim() : null,
          accountNumber: paymentType == 'bank' ? accCtrl.text.trim() : null,
          transactionRef: paymentType == 'bank' ? refCtrl.text.trim() : null,
          note: noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null,
        );
      }
    } else {
      final item = items.first;
      await dao.update(
        id: widget.sale!['id'],
        supplierId: selectedSupplierId!,
        customerId: selectedCustomerId!,
        productId: item.productId!,
        quantity: item.quantity,
        buyPrice: item.buyPrice,
        salePrice: item.salePrice,
        createdAt: selectedDate,
        paymentType: paymentType,
        bankAccountId: paymentType == 'bank' ? selectedBankAccountId : null,
        bankName: paymentType == 'bank' ? bankCtrl.text.trim() : null,
        accountNumber: paymentType == 'bank' ? accCtrl.text.trim() : null,
        transactionRef: paymentType == 'bank' ? refCtrl.text.trim() : null,
        note: noteCtrl.text.trim().isNotEmpty ? noteCtrl.text.trim() : null,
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

    final totalQty = items.fold<int>(0, (sum, it) => sum + it.quantity);
    final totalBuy = items.fold<double>(0.0, (sum, it) => sum + it.totalBuy);
    final totalSale = items.fold<double>(0.0, (sum, it) => sum + it.totalSale);
    final totalProfit = totalSale - totalBuy;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: ListView(
        shrinkWrap: true,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.sale == null ? 'Add Direct Sale' : 'Edit Direct Sale',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              if (widget.sale == null)
                Text(
                  '${items.length} Product${items.length > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Parties Row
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
          const SizedBox(height: 20),

          // Products Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.shopping_bag_outlined, size: 18, color: Theme.of(context).primaryColor),
                  const SizedBox(width: 6),
                  const Text(
                    'Products List',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
              if (widget.sale == null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Another Product'),
                  onPressed: () {
                    setState(() {
                      _addItem();
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),

          // List of Product Items
          ...List.generate(items.length, (index) => _buildProductItemCard(index)),

          if (widget.sale == null && items.length > 1) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton.icon(
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('+ Add More Products'),
                onPressed: () {
                  setState(() {
                    _addItem();
                  });
                },
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Grand Summary Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).primaryColor.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Items & Quantity:', style: TextStyle(fontSize: 13, color: Colors.grey)),
                    Text(
                      '${items.length} Items ($totalQty Qty)',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Buy Amount:', style: TextStyle(fontSize: 13, color: Colors.grey)),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalBuy)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Sale Amount:', style: TextStyle(fontSize: 13, color: Colors.grey)),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalSale)}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Net Profit:', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text(
                      'Rs ${CurrencyFormatter.format(totalProfit)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: totalProfit >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Payment Mode Selector
          const Text('Payment Mode', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 6),
          ToggleButtons(
            isSelected: [paymentType == 'cash', paymentType == 'bank'],
            onPressed: (i) {
              setState(() {
                paymentType = i == 0 ? 'cash' : 'bank';
              });
            },
            borderRadius: BorderRadius.circular(8),
            selectedColor: Colors.white,
            fillColor: Theme.of(context).primaryColor,
            children: const [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.money, size: 16),
                    SizedBox(width: 6),
                    Text('Cash'),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.account_balance, size: 16),
                    SizedBox(width: 6),
                    Text('Bank'),
                  ],
                ),
              ),
            ],
          ),

          if (paymentType == 'bank') ...[
            const SizedBox(height: 12),
            if (bankAccounts.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                initialValue: selectedBankAccountId,
                decoration: InputDecoration(
                  labelText: 'Select Bank Account',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: bankAccounts.map((b) {
                  final bal = (b['balance'] as num?)?.toDouble() ?? 0.0;
                  return DropdownMenuItem<int>(
                    value: b['id'] as int,
                    child: Text(
                      '${b['bank_name']} - ${b['account_number']} (Rs ${CurrencyFormatter.format(bal)})',
                      style: const TextStyle(fontSize: 13),
                    ),
                  );
                }).toList(),
                onChanged: (id) {
                  setState(() {
                    selectedBankAccountId = id;
                    if (id != null) {
                      final b = bankAccounts.firstWhere((e) => e['id'] == id);
                      bankCtrl.text = b['bank_name'] ?? '';
                      accCtrl.text = b['account_number'] ?? '';
                    }
                  });
                },
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: bankCtrl,
                    decoration: const InputDecoration(labelText: 'Bank Name'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: accCtrl,
                    decoration: const InputDecoration(labelText: 'Account #'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(
                labelText: 'Transaction Ref / Cheque # (Optional)',
                prefixIcon: Icon(Icons.receipt_outlined),
              ),
            ),
          ],

          const SizedBox(height: 12),

          TextField(
            controller: noteCtrl,
            decoration: const InputDecoration(
              labelText: 'Note / Description (Optional)',
              prefixIcon: Icon(Icons.note_alt_outlined),
            ),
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
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.save),
              label: Text(widget.sale == null ? 'Save All (${items.length} Products)' : 'Save Changes'),
              onPressed: _save,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductItemCard(int index) {
    final item = items[index];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Item #${index + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              if (items.length > 1 && widget.sale == null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  tooltip: 'Remove product',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _removeItem(index),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Product Selector
          _row(
            label: 'Product',
            items: products,
            value: item.productId,
            onChanged: (v) {
              setState(() {
                item.productId = v;
                if (v != null) {
                  final p = products.firstWhere((e) => e['id'] == v, orElse: () => {});
                  if (p.isNotEmpty) {
                    if (item.buyCtrl.text.isEmpty && p['cost_price'] != null && (p['cost_price'] as num) > 0) {
                      item.buyCtrl.text = p['cost_price'].toString();
                    }
                    if (item.saleCtrl.text.isEmpty && p['sale_price'] != null && (p['sale_price'] as num) > 0) {
                      item.saleCtrl.text = p['sale_price'].toString();
                    }
                    if (item.qtyCtrl.text.isEmpty) {
                      item.qtyCtrl.text = '1';
                    }
                  }
                }
              });
            },
            onAdd: () => _showAddProductDialog(itemIndex: index),
          ),
          const SizedBox(height: 10),

          // Inputs Row
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 450) {
                return Column(
                  children: [
                    TextField(
                      controller: item.qtyCtrl,
                      decoration: const InputDecoration(labelText: 'Quantity', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: item.buyCtrl,
                      decoration: const InputDecoration(labelText: 'Buy Price', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: item.saleCtrl,
                      decoration: const InputDecoration(labelText: 'Sale Price', border: OutlineInputBorder()),
                      keyboardType: TextInputType.number,
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: item.qtyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: item.buyCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Buy Price',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: item.saleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Sale Price',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              );
            },
          ),

          if (item.quantity > 0 && (item.buyPrice > 0 || item.salePrice > 0)) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Buy: Rs ${CurrencyFormatter.format(item.totalBuy)}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                  Text(
                    'Sale: Rs ${CurrencyFormatter.format(item.totalSale)}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Profit: Rs ${CurrencyFormatter.format(item.profit)}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: item.profit >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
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
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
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
