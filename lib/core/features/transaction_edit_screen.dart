import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/features/products/product_dao.dart';

import '../../../database/transaction_dao.dart';
import '../../../database/party_dao.dart';
import '../../../database/stockBatchDao.dart';
import '../../../database/user_dao.dart';

import '../../database/database_helper.dart';
import '../Models/edit_item_row.dart';
import '../routes/app_routes.dart';
import '../services/transaction_service.dart';
import '../widgets/sidebar.dart';
import 'dashboard/dashboard_dao.dart';

class TransactionEditScreen extends StatefulWidget {
  const TransactionEditScreen({super.key});

  @override
  State<TransactionEditScreen> createState() => _TransactionEditScreenState();
}

class _TransactionEditScreenState extends State<TransactionEditScreen> {
  static const int businessId = 1;

  bool loading = true;
  late int transactionId;

  String txType = 'sale'; // sale | purchase
  int? selectedPartyId;

  final billNoCtrl = TextEditingController();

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

    products = await ProductDao.getAll(businessId: businessId);

    parties = await PartyDao.getByType(
      businessId: businessId,
      type: txType == 'sale' ? 'customer' : 'supplier',
    );

    items.clear();
    for (final i in tx['items']) {
      items.add(EditItemRow(
        itemId: i['item_id'],
        productId: i['product_id'],
        batchId: i['batch_id'],
        saleQty: (i['quantity'] as num).toDouble(),
        baseQty:
        (i['base_quantity'] as num?)?.toDouble() ??
            (i['quantity'] as num).toDouble(),
        price: (i['price'] as num).toDouble(),
        saleUnit: i['sale_unit'] ?? '',
        baseUnit: i['base_unit'] ?? '',
      ));
    }

    setState(() => loading = false);
  }

  /* ===================== PIN ===================== */

  Future<bool> _confirmPin() async {
    if (!await UserDao.hasPin()) return true;

    final ctrl = TextEditingController();
    return await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enter PIN'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok =
              await UserDao.login(ctrl.text.trim());
              Navigator.pop(context, ok);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    ) ==
        true;
  }

  /* ===================== SAVE ===================== */


  Future<void> _save() async {
    if (!await _confirmPin()) return;

    try {
      if (items.isEmpty) {
        throw Exception('At least one item is required');
      }
      final newItems = items.map((e) {
        if (e.productId == null) {
          throw Exception('Product not selected');
        }

        if (txType == 'sale' && e.batchId == null) {
          throw Exception('Batch not selected');
        }

        return {
          'product_id': e.productId!,
          'batch_id': e.batchId,
          'quantity': e.saleQty,
          'base_quantity': e.baseQty,
          'price': e.price,
          'sale_unit': e.saleUnit,
          'base_unit': e.baseUnit,
        };
      }).toList();

      final newTotal =
      items.fold<double>(0, (sum, i) => sum + i.total);

      await TransactionService.updateTransaction(
        transactionId: transactionId,
        newItems: newItems,
        newTotal: newTotal,
        newBillNo: billNoCtrl.text.trim(),
        newPartyId: selectedPartyId!,
      );

      if (!mounted) return;

      Navigator.pushReplacementNamed(
          context, AppRoutes.dashboard);
    } catch (e) {
      if (!mounted) return;
      print(e);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
          Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }


  @override
  void dispose() {
    billNoCtrl.dispose();
    for (final i in items) {
      i.dispose();
    }
    super.dispose();
  }

  /* ===================== UI ===================== */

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
                      const Text(
                        'Edit Transaction',
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  /// PARTY
                  DropdownButtonFormField<int>(
                    value: selectedPartyId,
                    items: parties
                        .map((p) => DropdownMenuItem<int>(
                      value: p['id'],
                      child: Text(p['name']),
                    ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => selectedPartyId = v),
                    decoration: const InputDecoration(
                        labelText: 'Party'),
                  ),

                  const SizedBox(height: 16),

                  /// BILL / CONTAINER
                  TextField(
                    controller: billNoCtrl,
                    decoration: InputDecoration(
                      labelText: txType == 'sale'
                          ? 'Bill Number'
                          : 'Container Number',
                    ),
                  ),

                  const SizedBox(height: 16),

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
                              itemId: null, // NEW ITEM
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

                  ElevatedButton(
                    onPressed: _save,
                    child: const Text('Update Transaction'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(EditItemRow row) {

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.red),
                tooltip: 'Remove Item',
                onPressed: () {
                  setState(() {
                    row.dispose();
                    items.remove(row);
                  });
                },
              ),
            ),
            /// PRODUCT
            DropdownButtonFormField<int>(
              value: row.productId,
              items: products
                  .map((p) => DropdownMenuItem<int>(
                value: p['id'],
                child: Text(p['name']),
              ))
                  .toList(),
              onChanged: (v) {
                setState(() {
                  row.productId = v;
                  row.batchId = null; // reset batch
                });
              },
              decoration:
              const InputDecoration(labelText: 'Product'),
            ),

            const SizedBox(height: 8),

            /// BATCH (SALE ONLY, PER PRODUCT)
            if (txType == 'sale' && row.productId != null)
              FutureBuilder<List<Map<String, dynamic>>>(
                future: StockBatchDao.getAvailableBatches(
                  productId: row.productId!,
                ),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: LinearProgressIndicator(),
                    );
                  }

                  final batches = snapshot.data!;
                  final validBatchIds = batches.map((b) => b['id'] as int).toSet();

                  final safeValue =
                  validBatchIds.contains(row.batchId)
                      ? row.batchId
                      : null;

                  return DropdownButtonFormField<int>(
                    value: safeValue,
                    items: batches
                        .map((b) => DropdownMenuItem<int>(
                      value: b['id'],
                      child: Text(
                          'Batch ${b['id']} | ${b['container_no']}'),
                    ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => row.batchId = v),
                    decoration:
                    const InputDecoration(labelText: 'Batch'),
                  );
                },
              ),

            const SizedBox(height: 8),

            /// QTY + PRICE
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: row.qtyCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Quantity'),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      row.saleQty =
                          double.tryParse(v) ?? 0;
                      row.baseQty = row.saleQty;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: row.priceCtrl,
                    decoration:
                    const InputDecoration(labelText: 'Price'),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      row.price =
                          double.tryParse(v) ?? 0;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
