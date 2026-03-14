import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/features/products/product_dao.dart';

import '../../../database/transaction_dao.dart';
import '../../../database/party_dao.dart';
import '../../../database/stockBatchDao.dart';

import '../Models/edit_item_row.dart';
import '../Models/transaction_charge.dart';
import '../routes/app_routes.dart';
import '../services/transaction_service.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_dropdown.dart';
import '../widgets/app_textfield.dart';
import '../widgets/dialogs/app_pin_dialog.dart';
import '../widgets/sidebar.dart';

class TransactionEditScreen extends StatefulWidget {
  const TransactionEditScreen({super.key});

  @override
  State<TransactionEditScreen> createState() => _TransactionEditScreenState();
}

class _TransactionEditScreenState extends State<TransactionEditScreen> {
  static const int businessId = 1;

  bool loading = true;
  late int transactionId;

  String txType = 'sale';

  int? selectedPartyId;




  final billNoCtrl = TextEditingController();

  final paidCtrl = TextEditingController();

  final bankCtrl = TextEditingController();
  final accountCtrl = TextEditingController();
  final refCtrl = TextEditingController();
  final transportCtrl = TextEditingController();
  final labourCtrl = TextEditingController();

  DateTime paymentDate = DateTime.now();

  String paymentType = 'cash';

  List<Map<String, dynamic>> parties = [];
  List<Map<String, dynamic>> products = [];

  final List<EditItemRow> items = [];

  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;

    transactionId =
    ModalRoute.of(context)!.settings.arguments as int;

    _load();
  }

  Future<void> _load() async {
    final tx =
    await TransactionDao.getTransactionWithItems(transactionId);

    txType = tx['type'];

    selectedPartyId = tx['party_id'];

    billNoCtrl.text = tx['bill_no'] ?? '';

    paidCtrl.text = (tx['paid_amount'] ?? 0).toString();

    paymentType = tx['payment_type'] ?? 'cash';

    paymentDate = DateTime.tryParse(tx['payment_date'] ?? '') ??
        DateTime.now();

    bankCtrl.text = tx['bank_name'] ?? '';
    accountCtrl.text = tx['account'] ?? '';
    refCtrl.text = tx['ref'] ?? '';

    products = await ProductDao.getAll(businessId: businessId);

    parties = await PartyDao.getByType(
      businessId: businessId,
      type: txType == 'sale' ? 'customer' : 'supplier',
    );

    final charges =
    await TransactionDao.getTransactionCharges(transactionId);

    for (final c in charges) {
      if (c['charge_type'] == 'transport') {
        transportCtrl.text = (c['amount'] ?? 0).toString();
      }

      if (c['charge_type'] == 'labour') {
        labourCtrl.text = (c['amount'] ?? 0).toString();
      }
    }



    items.clear();

    for (final i in tx['items']) {
      items.add(
        EditItemRow(
          itemId: i['item_id'],
          productId: i['product_id'],
          batchId: i['batch_id'],
          saleQty: (i['quantity'] as num).toDouble(),
          baseQty: (i['base_quantity'] as num?)?.toDouble() ??
              (i['quantity'] as num).toDouble(),
          price: (i['price'] as num).toDouble(),
          saleUnit: i['sale_unit'] ?? '',
          baseUnit: i['base_unit'] ?? '',
        ),
      );
    }

    setState(() => loading = false);
  }

  /* ================= SAVE ================= */

  Future<void> _save() async {
    if (!await AppPinDialog.confirm(context)) return;

    try {
      final charges = <TransactionCharge>[];
      if (selectedPartyId == null) {
        throw Exception('Select a party');
      }

      if (items.isEmpty) {
        throw Exception('Add at least one item');
      }

      final newItems = items.map((e) {

        final qty = double.tryParse(e.qtyCtrl.text) ?? 0;
        final price = double.tryParse(e.priceCtrl.text) ?? 0;

        if (e.productId == null) {
          throw Exception('Product not selected');
        }

        if (qty <= 0) {
          throw Exception('Quantity must be greater than zero');
        }

        if (price <= 0) {
          throw Exception('Price must be greater than zero');
        }

        if (txType == 'sale' && e.batchId == null) {
          throw Exception('Batch must be selected for sale');
        }


        final transport = double.tryParse(transportCtrl.text);
        if (transport != null && transport > 0) {
          charges.add(
            TransactionCharge(type: 'transport', amount: transport),
          );
        }

        final labour = double.tryParse(labourCtrl.text);
        if (labour != null && labour > 0) {
          charges.add(
            TransactionCharge(type: 'labour', amount: labour),
          );
        }

        return {
          'product_id': e.productId!,
          'batch_id': e.batchId,
          'quantity': qty,
          'base_quantity': qty,
          'price': price,
          'sale_unit': e.saleUnit,
          'base_unit': e.baseUnit,
        };
      }).toList();

      final itemTotal = items.fold<double>(0, (sum, i) {
        final qty = double.tryParse(i.qtyCtrl.text) ?? 0;
        final price = double.tryParse(i.priceCtrl.text) ?? 0;
        return sum + (qty * price);
      });

      final chargesTotal =
          (double.tryParse(transportCtrl.text) ?? 0) +
              (double.tryParse(labourCtrl.text) ?? 0);

      final newTotal = itemTotal + chargesTotal;

      final paidAmount =
          double.tryParse(paidCtrl.text.trim()) ?? 0;

      await TransactionService.updateTransaction(
        transactionId: transactionId,
        newItems: newItems,
        newTotal: newTotal,
        newBillNo: billNoCtrl.text.trim(),
        newPartyId: selectedPartyId!,
        charges: charges,
      );

      if (!mounted) return;

      Navigator.pushReplacementNamed(
        context,
        AppRoutes.dashboard,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    billNoCtrl.dispose();
    paidCtrl.dispose();
    bankCtrl.dispose();
    accountCtrl.dispose();
    refCtrl.dispose();
    transportCtrl.dispose();
    labourCtrl.dispose();

    for (final i in items) {
      i.dispose();
    }

    super.dispose();
  }

  /* ================= UI ================= */

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      drawer: const Sidebar(activeRoute: AppRoutes.dashboard),
      body: Row(
        children: [
          const Sidebar(activeRoute: AppRoutes.dashboard),

          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ListView(
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () =>
                            Navigator.pop(context),
                      ),
                      Text(
                        'Edit Transaction',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  /// PARTY
                  AppDropdown<int>(
                    value: selectedPartyId,
                    label: 'Party',
                    items: parties
                        .map(
                          (p) => DropdownMenuItem<int>(
                        value: p['id'],
                        child: Text(p['name']),
                      ),
                    )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => selectedPartyId = v),
                  ),

                  const SizedBox(height: 16),

                  /// BILL
                  AppTextField(
                    controller: billNoCtrl,
                    label: txType == 'sale'
                        ? 'Bill Number'
                        : 'Container Number',
                  ),

                  const SizedBox(height: 16),

                  /// PAID AMOUNT
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: transportCtrl,
                          label: 'Transport Charges',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          controller: labourCtrl,
                          label: 'Labour Charges',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  AppTextField(
                    controller: paidCtrl,
                    label: 'Paid Amount',
                    keyboardType: TextInputType.number,
                  ),

                  const SizedBox(height: 16),

                  /// ITEMS
                  ...items.map(
                        (row) => KeyedSubtree(
                      key: ValueKey(row),
                      child: _itemRow(row),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add Item'),
                      onPressed: () {
                        setState(() {
                          items.add(
                            EditItemRow(
                              itemId: null,
                              productId: null,
                              batchId: null,
                              saleQty: 0,
                              baseQty: 0,
                              price: 0,
                              saleUnit: '',
                              baseUnit: '',
                            ),
                          );
                        });
                      },
                    ),
                  ),

                  const SizedBox(height: 24),

                  AppButton(
                    text: 'Update Transaction',
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  int? supplierId;

  List<Map<String, dynamic>> suppliers = [];
  List<Map<String, dynamic>> batches = [];

  Widget _itemRow(EditItemRow row) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [

          /// REMOVE
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: Icon(Icons.close,
                  color: Theme.of(context).colorScheme.error),
              onPressed: () {
                setState(() {
                  row.dispose();
                  items.remove(row);
                });
              },
            ),
          ),

          /// PRODUCT
          AppDropdown<int>(
            value: row.productId,
            label: 'Product',
            items: products
                .map((p) => DropdownMenuItem<int>(
              value: p['id'],
              child: Text(p['name']),
            ))
                .toList(),
            onChanged: (v) async {
              row.productId = v;
              row.supplierId = null;
              row.batchId = null;

              row.suppliers.clear();
              row.batches.clear();

              /// SALE → load suppliers
              if (txType == 'sale' && v != null) {
                row.suppliers = List<Map<String, dynamic>>.from(
                  await StockBatchDao.getSuppliersByProduct(
                    productId: v,
                  ),
                );
              }

              setState(() {});
            },
          ),

          const SizedBox(height: 12),

          /// SUPPLIER (SALE ONLY)
          if (txType == 'sale' && row.suppliers.isNotEmpty)
            AppDropdown<int>(
              value: row.supplierId,
              label: 'Supplier',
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
                  row.batches = List<Map<String, dynamic>>.from(
                    await StockBatchDao.getBatchesForSale(
                      productId: row.productId!,
                      supplierId: v,
                    ),
                  );
                }

                setState(() {});
              },
            ),

          const SizedBox(height: 12),

          /// BATCH (SALE ONLY)
          if (txType == 'sale' && row.batches.isNotEmpty)
            AppDropdown<int>(
              value: row.batchId,
              label: 'Batch / Container',
              items: row.batches
                  .map((b) => DropdownMenuItem<int>(
                value: b['id'],
                child: Text(
                    '${b['container_no']} (Qty: ${b['remaining_qty']})'),
              ))
                  .toList(),
              onChanged: (v) => setState(() => row.batchId = v),
            ),

          const SizedBox(height: 12),

          /// QTY + PRICE
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: row.qtyCtrl,
                  label: 'Quantity',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: row.priceCtrl,
                  label: 'Price',
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}