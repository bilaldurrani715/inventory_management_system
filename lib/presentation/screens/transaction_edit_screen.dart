import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';

import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/database/database_helper.dart';


import 'package:inventory_management_system/data/models/edit_item_row.dart';
import 'package:inventory_management_system/data/models/transaction_charge.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/presentation/widgets/dialogs/app_pin_dialog.dart';
import 'package:inventory_management_system/presentation/widgets/components/sidebar.dart';

import '../../data/daos/stockBatchDao.dart';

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
      final sq = (i['quantity'] as num).toDouble();
      final bq = (i['base_quantity'] as num?)?.toDouble() ?? sq;
      final usedConv = (sq != bq) && sq > 0;
      double uiQty = sq;
      double uiPrice = (i['price'] as num).toDouble();
      double len = 1.0;
      double rate = 1.0;
      bool isMultiply = true;
      double fact = 1.0;
      bool isIronMode = false;

      if (usedConv) {
         if (i['sale_unit'] == 'KG' && (i['base_unit'] == 'PCS' || i['base_unit'] == '')) { 
            isIronMode = true;
            uiQty = bq;
            final totalWeight = sq;
            if (uiQty > 0) {
              rate = totalWeight / uiQty;
              uiPrice = uiPrice * rate;
            }
         } else {
            isIronMode = false;
            if (bq >= sq) {
               isMultiply = true;
               fact = bq / sq;
            } else {
               isMultiply = false;
               if (bq > 0) fact = sq / bq;
            }
         }
      }

      final row = EditItemRow(
        itemId: i['item_id'],
        productId: i['product_id'],
        batchId: i['batch_id'],
        saleQty: uiQty,
        baseQty: bq,
        price: uiPrice,
        saleUnit: i['sale_unit'] ?? '',
        baseUnit: i['base_unit'] ?? '',
        useConversion: usedConv,
        isIronMode: isIronMode,
        conversionFactor: fact,
        conversionMultiply: isMultiply,
        garderLength: len,
        garderRate: rate,
      );

      // Load metadata for existing items
      if (txType == 'sale' && row.productId != null) {
        row.suppliers = List<Map<String, dynamic>>.from(
          await StockBatchDao.getSuppliersByProduct(productId: row.productId!),
        );
        
        if (row.batchId != null) {
          final db = await DatabaseHelper.instance.database;
          final batchRes = await db.query('stock_batches', where: 'id = ?', whereArgs: [row.batchId], limit: 1);
          if (batchRes.isNotEmpty) {
            row.supplierId = batchRes.first['supplier_id'] as int?;
            if (row.supplierId != null) {
              row.batches = List<Map<String, dynamic>>.from(
                await StockBatchDao.getBatchesForSale(
                  productId: row.productId!,
                  supplierId: row.supplierId!,
                ),
              );

              // Ensure current batch is in the list
              if (!row.batches.any((b) => b['id'] == row.batchId)) {
                final b = batchRes.first;
                row.batches.add({
                  'id': b['id'],
                  'container_no': b['container_no'],
                  'remaining_qty': b['remaining_qty'],
                });
              }

              // Ensure current supplier is in the suppliers list
              if (!row.suppliers.any((s) => s['id'] == row.supplierId)) {
                final supRes = await db.query('parties', where: 'id = ?', whereArgs: [row.supplierId], limit: 1);
                if (supRes.isNotEmpty) {
                  row.suppliers.add({
                    'id': supRes.first['id'],
                    'name': supRes.first['name'],
                  });
                }
              }
            }
          }
        }
      }

      items.add(row);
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

      final transport = double.tryParse(transportCtrl.text);
      if (transport != null && transport > 0) {
        charges.add(TransactionCharge(type: 'transport', amount: transport));
      }

      final labour = double.tryParse(labourCtrl.text);
      if (labour != null && labour > 0) {
        charges.add(TransactionCharge(type: 'labour', amount: labour));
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

        double dbQty = qty;
        double dbBaseQty = qty;
        double dbPrice = price;
        String sUnit = e.saleUnit;
        String bUnit = e.baseUnit;

        if (e.useConversion) {
          if (e.isIronMode) {
            final weightPerPiece = e.garderLength * e.garderRate;
            if (weightPerPiece > 0) {
              dbQty = qty * weightPerPiece;
              dbBaseQty = qty;
              dbPrice = price / weightPerPiece;
              sUnit = 'KG';
              bUnit = 'PCS';
            }
          } else {
             dbBaseQty = e.conversionMultiply ? qty * e.conversionFactor : qty / e.conversionFactor;
          }
        }

        return {
          'product_id': e.productId!,
          'batch_id': e.batchId,
          'quantity': dbQty,
          'base_quantity': dbBaseQty,
          'price': dbPrice,
          'sale_unit': sUnit,
          'base_unit': bUnit,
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
        paidAmount: paidAmount,
        paymentDate: paymentDate,
        paymentTypeStr: paymentType,
        businessId: businessId,
        bank: bankCtrl.text.trim().isEmpty ? null : bankCtrl.text.trim(),
        account: accountCtrl.text.trim().isEmpty ? null : accountCtrl.text.trim(),
        ref: refCtrl.text.trim().isEmpty ? null : refCtrl.text.trim(),
      );

      if (!mounted) return;

      Navigator.pop(
        context);
    } catch (e) {
      if (!mounted) return;
      print('Exception: $e');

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
            value: products.any((p) => p['id'] == row.productId) ? row.productId : null,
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
          if (txType == 'sale')
            AppDropdown<int>(
              value: row.suppliers.any((s) => s['id'] == row.supplierId) ? row.supplierId : null,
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
          if (txType == 'sale' && row.productId != null)
            AppDropdown<int>(
              value: row.batches.any((b) => b['id'] == row.batchId) ? row.batchId : null,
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

          /// =========================
          /// GARDER CONVERSION (IRON)
          /// =========================
          if (txType == 'sale') ...[
            SwitchListTile(
              title: const Text('Use Unit Conversion / Calculator'),
              value: row.useConversion,
              onChanged: (v) => setState(() => row.useConversion = v),
            ),
            if (row.useConversion) ...[
              CheckboxListTile(
                title: const Text('Enable Iron/Garder Weight Mode'),
                value: row.isIronMode,
                onChanged: (v) => setState(() => row.isIronMode = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (row.isIronMode) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: row.garderLength.toString(),
                        decoration: const InputDecoration(labelText: 'Length (Feet)'),
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          row.garderLength = double.tryParse(v) ?? 1.0;
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: row.garderRate.toStringAsFixed(row.garderRate.truncateToDouble() == row.garderRate ? 0 : 3),
                        decoration: const InputDecoration(labelText: 'Weight/Ft (KG)'),
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          row.garderRate = double.tryParse(v) ?? 1.0;
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Builder(
                  builder: (context) {
                    final pieces = double.tryParse(row.qtyCtrl.text) ?? 0;
                    final pricePerPiece = double.tryParse(row.priceCtrl.text) ?? 0;
                    final totalWeight = pieces * row.garderLength * row.garderRate;
                    final totalAmount = pieces * pricePerPiece;
                    final pricePerKg = totalWeight > 0 ? (totalAmount / totalWeight) : 0.0;
                    
                    if (totalWeight > 0) {
                      return Text(
                        'Bill Printout: ${totalWeight.toStringAsFixed(2)} KG @ Rs. ${pricePerKg.toStringAsFixed(3)}/KG\nStock Deducted: ${pieces.toStringAsFixed(0)} Pieces',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }
                    return const SizedBox();
                  },
                ),
                const SizedBox(height: 12),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: row.baseUnit,
                        enabled: false,
                        decoration: const InputDecoration(
                          labelText: 'Base Unit',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: row.saleUnit,
                        decoration: const InputDecoration(labelText: 'Sale Unit'),
                        onChanged: (v) => row.saleUnit = v,
                      ),
                    ),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<bool>(
                        value: row.conversionMultiply,
                        decoration: const InputDecoration(labelText: 'Operation'),
                        items: const [
                          DropdownMenuItem(value: true, child: Text('Multiply (×)')),
                          DropdownMenuItem(value: false, child: Text('Divide (÷)')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => row.conversionMultiply = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        initialValue: row.conversionFactor.toString(),
                        decoration: const InputDecoration(
                          labelText: 'Conversion Factor',
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (v) => row.conversionFactor = double.tryParse(v) ?? 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ],
          ],

          /// QTY + PRICE
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: row.qtyCtrl,
                  label: 'Quantity',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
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
