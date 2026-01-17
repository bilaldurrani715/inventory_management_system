import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/features/products/product_dao.dart';
import 'package:inventory_management_system/core/features/transactions/transaction_screen.dart';

import '../../../database/transaction_dao.dart';
import '../../../database/party_dao.dart';
import '../../../database/stockBatchDao.dart';
import '../../../database/user_dao.dart';
import '../Models/edit_item_row.dart';
import '../routes/app_routes.dart';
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

  CashFlow flow = CashFlow.cashIn;
  int? selectedPartyId;

  final billNoCtrl = TextEditingController();

  List<Map<String, dynamic>> parties = [];
  List<Map<String, dynamic>> products = [];
  final List<EditItemRow> items = [];

  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_loaded) return; // 🔥 STOP second call
    _loaded = true;

    transactionId =
    ModalRoute.of(context)!.settings.arguments as int;

    _load();
  }


  Future<void> _load() async {
    products = await ProductDao.getAll(businessId: businessId);

    if (transactionId <= 0) {
      Navigator.pop(context);
      return;
    }

    final tx =
    await TransactionDao.getTransactionWithItems(transactionId);


    flow = tx['type'] == 'sale'
        ? CashFlow.cashIn
        : CashFlow.cashOut;

    parties = await PartyDao.getByType(
      businessId: businessId,
      type: flow == CashFlow.cashIn ? 'customer' : 'supplier',
    );

    selectedPartyId = tx['party_id'];
    billNoCtrl.text = tx['bill_no'] ?? '';

    items.clear();
    for (final i in tx['items']) {
      items.add(EditItemRow(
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

  Future<bool> _confirmPin() async {
    if (!await UserDao.hasPin()) return true;

    final ctrl = TextEditingController();

    final ok = await showDialog<bool>(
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
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () async {
                final valid =
                await UserDao.login(ctrl.text.trim());
                Navigator.pop(context, valid);
              },
              child: const Text('Confirm')),
        ],
      ),
    );

    return ok == true;
  }

  Future<void> _save() async {
    if (!await _confirmPin()) return;

    await DashboardDao.deleteTransaction(transactionId);

    final newTxId = await TransactionDao.createTransaction(
      businessId: businessId,
      partyId: selectedPartyId!,
      type: flow == CashFlow.cashIn ? 'sale' : 'purchase',
      total: items.fold(0, (s, i) => s + i.total),
      billNo: billNoCtrl.text.trim(),
    );

    for (final i in items) {
      await TransactionDao.addItem(
        transactionId: newTxId,
        productId: i.productId!,
        saleQty: i.saleQty,
        baseQty: i.baseQty,
        saleUnit: i.saleUnit,
        baseUnit: i.baseUnit,
        price: i.price,
        batchId: flow == CashFlow.cashIn
            ? i.batchId! // SALE → REQUIRED
            : 0,         // PURCHASE → NOT USED
      );


      if (flow == CashFlow.cashOut) {
        await StockBatchDao.createBatch(
          productId: i.productId!,
          supplierId: selectedPartyId!,
          containerNo: billNoCtrl.text.trim(),
          quantityBaseUnit: i.baseQty,
          purchaseRate: i.price,
          sourceTransactionId: newTxId,
        );
      }
    }

    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.dashboard);
  }

  @override
  void dispose() {
    for (final i in items) {
      i.dispose();
    }
    billNoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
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
                        onPressed: () => Navigator.pop(context),
                      ),
                      const Text(
                        'Edit Transaction',
                        style:
                        TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<int>(
                    value: selectedPartyId,
                    items: parties
                        .map<DropdownMenuItem<int>>((p) =>
                        DropdownMenuItem<int>(
                          value: p['id'] as int,
                          child: Text(p['name']),
                        ))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => selectedPartyId = v),
                    decoration: const InputDecoration(labelText: 'Party'),
                  ),

                  const SizedBox(height: 16),

                  TextField(
                    controller: billNoCtrl,
                    decoration:
                    const InputDecoration(labelText: 'Bill Number'),
                  ),

                  const SizedBox(height: 16),

                  ...items.map(_itemRow),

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
            /// PRODUCT
            DropdownButtonFormField<int>(
              value: row.productId,
              items: products
                  .map<DropdownMenuItem<int>>((p) =>
                  DropdownMenuItem<int>(
                    value: p['id'] as int,
                    child: Text(p['name']),
                  ))
                  .toList(),
              onChanged: (v) => setState(() => row.productId = v),
              decoration: const InputDecoration(labelText: 'Product'),
            ),

            const SizedBox(height: 8),

            /// QTY & PRICE (🔥 FIXED)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: row.qtyCtrl,
                    decoration:
                    const InputDecoration(labelText: 'Quantity'),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      row.saleQty = double.tryParse(v) ?? 0;
                      row.baseQty = row.saleQty;
                      setState(() {});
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
                      row.price = double.tryParse(v) ?? 0;
                      setState(() {});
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
