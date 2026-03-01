import 'package:flutter/material.dart';

import '../../../database/party_dao.dart';
import '../../../database/transaction_dao.dart';
import '../../../database/stockBatchDao.dart';
import '../../../database/product_unit_dao.dart';
import '../Services/account_service.dart';
import '../Services/journal_service.dart';
import '../products/product_dao.dart';
import '../../widgets/sidebar.dart';
import '../../routes/app_routes.dart';

/* ========================= BREAKPOINT ========================= */

const double kTabletWidth = 900;

enum CashFlow { cashIn, cashOut }
enum PaymentType { cash, credit }

/* ========================= TRANSACTION SCREEN ========================= */

class TransactionScreen extends StatefulWidget {
  const TransactionScreen({super.key});

  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen> {
  static const int currentBusinessId = 1;

  CashFlow flow = CashFlow.cashIn;
  PaymentType payment = PaymentType.cash;

  int? selectedPartyId;
  double paidAmount = 0;
  DateTime paymentDate = DateTime.now();

  final billNoCtrl = TextEditingController();
  final bankCtrl = TextEditingController();
  final accountCtrl = TextEditingController();
  final refCtrl = TextEditingController();

  List<Map<String, dynamic>> parties = [];
  List<Map<String, dynamic>> products = [];
  final List<_ItemRow> items = [_ItemRow()];

  bool isReservedSale = false;


  @override
  void initState() {
    super.initState();
    _loadBaseData();
  }

  @override
  void dispose() {
    billNoCtrl.dispose();
    bankCtrl.dispose();
    accountCtrl.dispose();
    refCtrl.dispose();
    super.dispose();
  }

  /* ========================= DATA ========================= */

  Future<void> _loadBaseData() async {
    products = await ProductDao.getAll(businessId: currentBusinessId);
    await _loadParties();

      billNoCtrl.text = await TransactionDao.getNextSaleBillNo();


    setState(() {});
  }


  Future<void> _showAddPartyDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(flow == CashFlow.cashIn ? 'Add Customer' : 'Add Supplier'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Enter customer / supplier name',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Required';
                  }
                  return null; // async check happens on Save
                },
              ),

              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  hintText: 'e.g. 03000000000',
                ),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return null; // ✅ optional
                  }

                  final value = v.trim();

                  // digits with optional +
                  final phoneRegex = RegExp(r'^\+?\d{10,15}$');

                  if (!phoneRegex.hasMatch(value)) {
                    return 'Enter a valid phone number';
                  }

                  return null;
                },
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

              final name = nameCtrl.text.trim();
              final type = flow == CashFlow.cashIn ? 'customer' : 'supplier';

              final exists = await PartyDao.partyExists(
                businessId: currentBusinessId,
                name: name,
                type: type,
              );

              if (exists) {
                _msg('$type already exists');
                return;
              }

              final id = await PartyDao.insertParty(
                businessId: currentBusinessId,
                name: name,
                phone: phoneCtrl.text.trim().isEmpty
                    ? null
                    : phoneCtrl.text.trim(),
                type: type,
              );

              await _loadParties();
              setState(() => selectedPartyId = id);

              if (mounted) Navigator.pop(context);
            },
          ),

        ],
      ),
    );
  }


  Future<void> _showAddProductDialog() async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final salePriceCtrl = TextEditingController();

    String unit = 'KG';

    await showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setStateDialog) => AlertDialog(
          title: const Text('Add Product'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                /// PRODUCT NAME
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Product Name',
                  ),
                  validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Required' : null,
                ),

                const SizedBox(height: 12),

                /// UNIT (DISPLAY / SALE UNIT)
                DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: const [
                    DropdownMenuItem(value: 'KG', child: Text('KG')),
                    DropdownMenuItem(value: 'PCS', child: Text('Piece')),
                    DropdownMenuItem(value: 'FT', child: Text('Feet')),
                    DropdownMenuItem(value: 'M', child: Text('Meter')),
                    DropdownMenuItem(value: 'TON', child: Text('Ton')),
                  ],
                  onChanged: (v) => setStateDialog(() => unit = v!),
                ),

                const SizedBox(height: 12),

                /// SALE PRICE
                TextFormField(
                  controller: salePriceCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sale Price',
                    prefixText: 'Rs ',
                  ),
                  keyboardType: TextInputType.number,
                  validator: (v) {
                    final val = double.tryParse(v ?? '');
                    if (val == null || val < 0) {
                      return 'Enter valid price';
                    }
                    return null;
                  },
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
                  salePrice: double.parse(salePriceCtrl.text.trim()),
                );

                products = await ProductDao.getAll(
                  businessId: currentBusinessId,
                );

                if (!mounted) return;
                setState(() {});
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }



  Future<void> _loadParties() async {
    parties = await PartyDao.getByType(
      businessId: currentBusinessId,
      type: flow == CashFlow.cashIn ? 'customer' : 'supplier',
    );
    selectedPartyId = null;
  }

  /* ========================= ITEMS ========================= */

  void _addItem() => setState(() => items.add(_ItemRow()));

  void _removeItem(_ItemRow row) {
    if (items.length == 1) return;
    setState(() => items.remove(row));
  }

  double get totalAmount => items.fold(0, (s, i) => s + i.total);

  /* ========================= SAVE ========================= */

  Future<void> _saveTransaction() async {
    // =========================
    // BASIC VALIDATION
    // =========================
    if (selectedPartyId == null) {
      _msg('Select customer or supplier');
      return;
    }

    for (final i in items) {
      if (i.productId == null || i.saleQty <= 0 || i.price <= 0) {
        _msg('Invalid product, quantity, or price');
        return;
      }
    }

    // =========================
    // PURCHASE VALIDATION (🔥 MUST BE FIRST)
    // =========================
    if (flow == CashFlow.cashOut) {
      final billNo = billNoCtrl.text.trim();

      if (billNo.isEmpty) {
        _msg('Batch number is required for purchase');
        return;
      }

      final exists = await StockBatchDao.batchExists(billNo);

      if (exists) {
        _msg('This Batch number already exists');
        return;
      }
    }

    // =========================
    // SALE → CHECK STOCK
    // =========================
    if (flow == CashFlow.cashIn) {


      final billNo = billNoCtrl.text.trim();

      if (billNo.isEmpty) {
        _msg('Bill number is required');
        return;
      }

      final saleExists = await TransactionDao.billExists(
        billNo: billNo,
        type: 'sale',
      );

      if (saleExists) {
        _msg('This bill number already exists');
        return;
      }

      for (final i in items) {
        final stock = await StockBatchDao.getTotalStock(
          productId: i.productId!,
        );

        if (i.baseQty > stock) {
          _msg('Not enough stock');
          return;
        }

        if (i.batchId == null) {
          _msg('Please select supplier & batch for each product');
          return;
        }
      }
    }

    // =========================
    // CREATE TRANSACTION (AFTER ALL VALIDATION)
    // =========================
    final txId = await TransactionDao.createTransaction(
      businessId: currentBusinessId,
      partyId: selectedPartyId!,
      type: flow == CashFlow.cashIn ? 'sale' : 'purchase',
      total: totalAmount,
      billNo: billNoCtrl.text.trim(),
      saleMode: isReservedSale ? 'RESERVED' : 'DIRECT',
      saleStatus: isReservedSale ? 'RESERVED' : 'COMPLETED',
    );


    // =========================
    // ITEMS + STOCK
    // =========================
    for (final i in items) {
      if (flow == CashFlow.cashOut) {
        // PURCHASE → CREATE BATCH
        final autoBatchNo =
        await StockBatchDao.getNextBatchNo(i.productId!);

        final batchId = await StockBatchDao.createBatch(
          productId: i.productId!,
          supplierId: selectedPartyId!,
          containerNo: autoBatchNo, // ✅ AUTO: 1,2,3 per product
          quantityBaseUnit: i.baseQty,
          purchaseRate: i.price,
          sourceTransactionId: txId,
        );


        await TransactionDao.addItem(
          transactionId: txId,
          productId: i.productId!,
          saleQty: i.saleQty,
          baseQty: i.baseQty,
          saleUnit: i.saleUnit,
          baseUnit: i.baseUnit,
          price: i.price,
          batchId: batchId, // 🔥 LINKED
        );
      } else {
        // SALE → DEDUCT STOCK
        // SALE → ADD ITEM
        await TransactionDao.addItem(
          transactionId: txId,
          productId: i.productId!,
          saleQty: i.saleQty,
          baseQty: i.baseQty,
          saleUnit: i.saleUnit,
          baseUnit: i.baseUnit,
          price: i.price,
          batchId: i.batchId!,
        );

// 🔥 ALWAYS deduct batch (audit requirement)
        await StockBatchDao.deductFromBatch(
          batchId: i.batchId!,
          quantityBaseUnit: i.baseQty,
        );

// 🔒 ONLY for reserved sale → lock product stock
        if (isReservedSale) {
          await TransactionDao.reserveProductStock(
            productId: i.productId!,
            quantity: i.baseQty,
          );
        }

      }
    }

    // =========================
    // CASH & BALANCE
    // =========================
    final remaining = totalAmount - paidAmount;

    if (paidAmount > 0) {
      await TransactionDao.cashEntry(
        transactionId: txId,
        type: flow == CashFlow.cashIn ? 'in' : 'out',
        amount: paidAmount,
      );
    }

    if (remaining > 0) {
      await TransactionDao.updatePartyBalance(
        partyId: selectedPartyId!,
        amount: remaining,
        increase: flow == CashFlow.cashIn,
      );
    }

    // =========================
    // PAYMENT DETAILS
    // =========================
    await TransactionDao.savePaymentDetails(
      transactionId: txId,
      paymentType: payment,
      bankName: payment == PaymentType.credit ? bankCtrl.text.trim() : null,
      account: payment == PaymentType.credit ? accountCtrl.text.trim() : null,
      ref: payment == PaymentType.credit ? refCtrl.text.trim() : null,
      date: paymentDate,
    );

    // =========================
    // ACCOUNTING (TRIAL BALANCE)
    // =========================
    final accounts =
    await AccountService.ensureDefaultAccounts(currentBusinessId);

    final journalLines = <JournalLine>[];

    if (flow == CashFlow.cashIn) {
      if (paidAmount > 0) {
        journalLines.add(
          JournalLine(accountId: accounts['Cash']!, debit: paidAmount),
        );
      }

      if (remaining > 0) {
        final partyAccountId =
        await AccountService.getOrCreatePartyAccount(
          businessId: currentBusinessId,
          partyId: selectedPartyId!,
          partyName:
          parties.firstWhere((p) => p['id'] == selectedPartyId!)['name'],
          type: 'asset',
        );

        journalLines.add(
          JournalLine(accountId: partyAccountId, debit: remaining),
        );
      }

      journalLines.add(
        JournalLine(accountId: accounts['Sales']!, credit: totalAmount),
      );
    } else {
      journalLines.add(
        JournalLine(accountId: accounts['Purchases']!, debit: totalAmount),
      );

      if (paidAmount > 0) {
        journalLines.add(
          JournalLine(accountId: accounts['Cash']!, credit: paidAmount),
        );
      }

      if (remaining > 0) {
        final partyAccountId =
        await AccountService.getOrCreatePartyAccount(
          businessId: currentBusinessId,
          partyId: selectedPartyId!,
          partyName:
          parties.firstWhere((p) => p['id'] == selectedPartyId!)['name'],
          type: 'liability',
        );

        journalLines.add(
          JournalLine(accountId: partyAccountId, credit: remaining),
        );
      }
    }

    await JournalService.post(
      businessId: currentBusinessId,
      description:
      flow == CashFlow.cashIn ? 'Sale Transaction' : 'Purchase Transaction',
      source: flow == CashFlow.cashIn ? 'sale' : 'purchase',
      sourceId: txId,
      lines: journalLines,
    );

    if (isReservedSale) {
      _msg('Sale reserved. Product locked for customer.');
    }


    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
  }



  void _msg(String t) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t)));
  }

  /* ========================= UI ========================= */

  @override
  Widget build(BuildContext context) {
    final remaining = totalAmount - paidAmount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= kTabletWidth;

        return Scaffold(
          drawer: showSidebar ? null : const Sidebar(activeRoute: AppRoutes.transaction),
          body: Row(
            children: [
              if (showSidebar)
                const Sidebar(activeRoute: AppRoutes.transaction),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ListView(
                    children: [
                      Text(
                        flow == CashFlow.cashIn ? 'New Sale' : 'New Purchase',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      _flowSelector(),
                      const SizedBox(height: 16),
                      _partySelector(),
                      const SizedBox(height: 16),
                      if (flow == CashFlow.cashIn)
                        SwitchListTile(
                          title: const Text('Reserve product (deliver later)'),
                          subtitle: const Text(
                            'Stock will be locked and deducted from batch, but not delivered',
                          ),
                          value: isReservedSale,
                          onChanged: (v) => setState(() => isReservedSale = v),
                        ),

                      const SizedBox(height: 16),
                      // if (flow == CashFlow.cashIn)
                      TextField(
                        controller: billNoCtrl,
                        decoration: InputDecoration(
                            labelText: flow == CashFlow.cashIn
                                ?'Bill Number'
                                : 'Batch Number'
                        ),
                      ),
                      const SizedBox(height: 20),
                      _itemsSection(),
                      const SizedBox(height: 16),
                      _paidAmountField(),
                      const SizedBox(height: 16),
                      _paymentSection(),
                      _paymentDetailsSection(),
                      const SizedBox(height: 20),
                      Text('Total: Rs ${totalAmount.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('Remaining: Rs ${remaining.toStringAsFixed(2)}',
                          style: TextStyle(
                              color: remaining > 0 ? Colors.red : Colors.green)),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ElevatedButton(
                          onPressed: _saveTransaction,
                          child: const Text('Save Transaction'),
                        ),
                      ),
                      SizedBox(height: 20,)
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /* ========================= WIDGETS ========================= */

  Widget _flowSelector() => ToggleButtons(
    isSelected: [flow == CashFlow.cashIn, flow == CashFlow.cashOut],
    onPressed: (i) async {
      flow = CashFlow.values[i];
      await _loadParties();
      if (flow == CashFlow.cashIn) {
        billNoCtrl.text = await TransactionDao.getNextSaleBillNo();

      } else {
        billNoCtrl.text = await TransactionDao.getNextPurchaseBillNo();
      }
      setState(() {});
    },
    children: const [
      Padding(padding: EdgeInsets.all(12), child: Text('Sale')),
      Padding(padding: EdgeInsets.all(12), child: Text('Purchase')),
    ],
  );

  Widget _partySelector() => Row(
    children: [
      Expanded(
        child: Autocomplete<Map<String, dynamic>>(
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<Map<String, dynamic>>.empty();
            }

            final query = textEditingValue.text.toLowerCase();

            return parties.where((p) {
              final name = p['name'].toString().toLowerCase();
              return name.startsWith(query);
            });
          },
          displayStringForOption: (option) => option['name'],
          onSelected: (option) {
            selectedPartyId = option['id'];
          },
          fieldViewBuilder:
              (context, controller, focusNode, onEditingComplete) {
            return TextFormField(
              controller: controller,
              focusNode: focusNode,
              decoration: InputDecoration(
                labelText:
                flow == CashFlow.cashIn ? 'Customer' : 'Supplier',
                suffixIcon: const Icon(Icons.search),
              ),
            );
          },
        ),
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip:
        flow == CashFlow.cashIn ? 'Add Customer' : 'Add Supplier',
        icon: const Icon(Icons.add),
        onPressed: _showAddPartyDialog,
      ),
    ],
  );


  Widget _itemsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Products',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),

          if (flow == CashFlow.cashOut)
            TextButton.icon(
              onPressed: _showAddProductDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Product'),
            ),
        ],
      ),
      const SizedBox(height: 8),

      ...items.map(_itemRow),

      TextButton.icon(
        onPressed: _addItem,
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
    ],
  );


  Widget _itemRow(_ItemRow row) {
    final product = products.firstWhere(
          (p) => p['id'] == row.productId,
      orElse: () => {},
    );

    if (product.isNotEmpty) {
      row.baseUnit = product['unit'];
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            /// =========================
            /// PRODUCT SELECT
            /// =========================
            Autocomplete<Map<String, dynamic>>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return const Iterable<Map<String, dynamic>>.empty();
                }

                final query = textEditingValue.text.toLowerCase();

                return products.where((p) {
                  final name = p['name'].toString().toLowerCase();
                  return name.startsWith(query);
                });
              },
              displayStringForOption: (option) => option['name'],
              onSelected: (option) async {
                row.productId = option['id'];
                row.baseUnit = option['unit'];

                row.supplierId = null;
                row.batchId = null;
                row.batches.clear();

                if (flow == CashFlow.cashIn) {
                  row.suppliers =
                  await StockBatchDao.getSuppliersByProduct(
                    productId: row.productId!,
                  );
                }

                setState(() {});
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onEditingComplete) {
                return TextFormField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: const InputDecoration(
                    labelText: 'Product',
                    suffixIcon: Icon(Icons.search),
                  ),
                );
              },
            ),

            const SizedBox(height: 8),

            /// =========================
            /// SUPPLIER SELECT (SALE ONLY)
            /// =========================
            if (flow == CashFlow.cashIn && row.suppliers.isNotEmpty)
              DropdownButtonFormField<int>(
                value: row.supplierId,
                decoration: const InputDecoration(labelText: 'Supplier'),
                items: row.suppliers
                    .map((s) => DropdownMenuItem<int>(
                  value: s['id'],
                  child: Text(s['name']),
                ))
                    .toList(),
                onChanged: (v) async {
                  row.supplierId = v;
                  row.batchId = null;

                  if (v != null) {
                    row.batches = await StockBatchDao.getBatchesForSale(
                      productId: row.productId!,
                      supplierId: v,
                    );
                  }

                  setState(() {});
                },
              ),

            const SizedBox(height: 8),

            /// =========================
            /// BATCH SELECT
            /// =========================
            if (flow == CashFlow.cashIn && row.batches.isNotEmpty)
              DropdownButtonFormField<int>(
                value: row.batchId,
                decoration: const InputDecoration(labelText: 'Batch / Container'),
                items: row.batches
                    .map((b) => DropdownMenuItem<int>(
                  value: b['id'],
                  child: Text(
                    '${b['container_no']} (Qty: ${b['remaining_qty']})',
                  ),
                ))
                    .toList(),
                onChanged: (v) => setState(() => row.batchId = v),
              ),

            const SizedBox(height: 8),

            /// =========================
            /// UNIT CONVERSION
            /// =========================
            if (flow == CashFlow.cashIn)
              SwitchListTile(
                title: const Text('Use Unit Conversion'),
                value: row.useConversion,
                onChanged: (v) => setState(() => row.useConversion = v),
              ),

            if (row.useConversion && flow == CashFlow.cashIn) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      enabled: false,
                      decoration: InputDecoration(
                        labelText: 'Base Unit (${row.baseUnit})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      decoration:
                      const InputDecoration(labelText: 'Sale Unit'),
                      onChanged: (v) => row.saleUnit = v,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Conversion Factor (Base per Sale)',
                ),
                keyboardType: TextInputType.number,
                onChanged: (v) =>
                row.conversionFactor = double.tryParse(v) ?? 1,
              ),
            ],

            const SizedBox(height: 8),

            /// =========================
            /// QTY & PRICE
            /// =========================
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration:
                    const InputDecoration(labelText: 'Quantity'),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      row.saleQty = double.tryParse(v) ?? 0;
                      row.baseQty = row.useConversion
                          ? row.saleQty * row.conversionFactor
                          : row.saleQty;
                      setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    decoration:
                    const InputDecoration(labelText: 'Unit Price'),
                    keyboardType: TextInputType.number,
                    onChanged: (v) =>
                        setState(() => row.price = double.tryParse(v) ?? 0),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.red),
                  onPressed: () => _removeItem(row),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }


  Widget _paidAmountField() => TextField(
    decoration: const InputDecoration(labelText: 'Paid Amount'),
    keyboardType: TextInputType.number,
    onChanged: (v) =>
        setState(() => paidAmount = double.tryParse(v) ?? 0),
  );

  Widget _paymentSection() => ToggleButtons(
    isSelected: [payment == PaymentType.cash, payment == PaymentType.credit],
    onPressed: (i) => setState(() => payment = PaymentType.values[i]),
    children: const [
      Padding(padding: EdgeInsets.all(12), child: Text('Cash')),
      Padding(padding: EdgeInsets.all(12), child: Text('Credit')),
    ],
  );

  Widget _paymentDetailsSection() => Column(
    children: [
      TextButton(
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: paymentDate,
            firstDate: DateTime(2020),
            lastDate: DateTime.now(),
          );
          if (d != null) setState(() => paymentDate = d);
        },
        child: Text('Payment Date: ${paymentDate.toIso8601String().split('T').first}'),
      ),
      if (payment == PaymentType.credit) ...[
        TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Bank')),
        TextField(controller: accountCtrl, decoration: const InputDecoration(labelText: 'Account')),
        TextField(controller: refCtrl, decoration: const InputDecoration(labelText: 'Reference')),
      ],
    ],
  );
}

/* ========================= ITEM MODEL ========================= */

class _ItemRow {
  int? productId;

  // 🔥 NEW
  int? supplierId;
  int? batchId;

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];

  bool useConversion = false;

  String baseUnit = 'KG';
  String saleUnit = '';

  double conversionFactor = 1;

  double saleQty = 0;
  double baseQty = 0;
  double price = 0;

  double get total => saleQty * price;
}


