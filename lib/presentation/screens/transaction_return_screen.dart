import 'package:inventory_management_system/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
import 'package:inventory_management_system/data/daos/product_dao.dart';
import 'package:inventory_management_system/data/daos/transaction_dao.dart';
import 'package:inventory_management_system/data/daos/user_dao.dart';
import 'package:inventory_management_system/core/domain/enums/cash_type.dart';
import 'package:inventory_management_system/core/domain/enums/payment_type.dart';
import 'package:inventory_management_system/services/transaction_service.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_button.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_card.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_dropdown.dart';
import 'package:inventory_management_system/presentation/widgets/components/app_textfield.dart';
import 'package:inventory_management_system/core/utils/logger_service.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';
import 'package:inventory_management_system/core/routes/app_routes.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

class ReturnItemRow {
  final Map<String, dynamic> originalItem;
  final double alreadyReturnedQty;
  final double discountPercent;
  final TextEditingController returnQtyCtrl = TextEditingController(text: '0');

  ReturnItemRow(
    this.originalItem,
    this.alreadyReturnedQty, {
    this.discountPercent = 0.0,
  });

  double get price => (originalItem['price'] as num?)?.toDouble() ?? 0.0;

  double get effectivePrice {
    if (discountPercent <= 0) return price;
    final discounted = price * (1.0 - (discountPercent / 100.0));
    return discounted > 0 ? discounted : 0.0;
  }

  double get maxQty {
    final originalQty = (originalItem['quantity'] as num?)?.toDouble() ?? 0.0;
    final remaining = originalQty - alreadyReturnedQty;
    return remaining > 0 ? remaining : 0.0;
  }

  double get returnQty => double.tryParse(returnQtyCtrl.text) ?? 0.0;

  double get returnTotal => returnQty * effectivePrice;
}

class DirectReturnItemRow {
  int? productId;
  Map<String, dynamic>? selectedProduct;
  final TextEditingController priceCtrl = TextEditingController(text: '0');
  final TextEditingController qtyCtrl = TextEditingController(text: '1');
  String unit = 'PCS';
  double unitLength = 1.0;
  double weightPerUnit = 1.0;

  DirectReturnItemRow({this.productId, this.selectedProduct}) {
    if (selectedProduct != null) {
      final p = (selectedProduct!['sale_price'] as num?)?.toDouble() ?? 0.0;
      priceCtrl.text = p > 0 ? p.toStringAsFixed(2) : '0';
      unit = selectedProduct!['unit']?.toString() ?? 'PCS';
    }
  }

  void onProductChanged(Map<String, dynamic>? prod) {
    selectedProduct = prod;
    productId = prod?['id'] as int?;
    if (prod != null) {
      final p = (prod['sale_price'] as num?)?.toDouble() ?? 0.0;
      priceCtrl.text = p > 0 ? p.toStringAsFixed(2) : '0';
      unit = prod['unit']?.toString() ?? 'PCS';
    }
  }

  double get price => double.tryParse(priceCtrl.text) ?? 0.0;
  double get returnQty => double.tryParse(qtyCtrl.text) ?? 0.0;
  double get returnTotal => returnQty * price;

  void dispose() {
    priceCtrl.dispose();
    qtyCtrl.dispose();
  }
}

class TransactionReturnTab extends StatefulWidget {
  const TransactionReturnTab({super.key});

  @override
  State<TransactionReturnTab> createState() => _TransactionReturnTabState();
}

class _TransactionReturnTabState extends State<TransactionReturnTab> {
  AppLocalizations? get loc => AppLocalizations.of(context);
  int businessId = 1;
  bool loading = true;
  bool saving = false;

  List<Map<String, dynamic>> parties = [];
  List<Map<String, dynamic>> allProducts = [];
  int? selectedPartyId;
  String partyType = 'customer'; // Default

  List<Map<String, dynamic>> invoices = [];
  int? selectedTransactionId;
  Map<String, dynamic>? selectedTransaction;

  List<ReturnItemRow> items = [];
  List<DirectReturnItemRow> directItems = [];

  bool refundCash = false;
  final refundAmountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    refundAmountCtrl.dispose();
    noteCtrl.dispose();
    for (var item in items) {
      item.returnQtyCtrl.dispose();
    }
    for (var dItem in directItems) {
      dItem.dispose();
    }
    super.dispose();
  }

  Future<void> _init() async {
    try {
      businessId = await UserDao.getActiveBusinessId();
      await Future.wait([
        _loadParties(),
        _loadProducts(),
      ]);
    } catch (e, stack) {
      AppLogger.e('Error initializing return tab', e, stack);
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _loadParties() async {
    try {
      final pRes = await PartyDao.getAll(businessId);
      if (mounted) {
        setState(() {
          parties = pRes;
        });
      }
    } catch (e, stack) {
      AppLogger.e('Error loading parties', e, stack);
    }
  }

  Future<void> _loadProducts() async {
    try {
      final prods = await ProductDao.getAll(businessId: businessId);
      if (mounted) {
        setState(() {
          allProducts = prods;
          loading = false;
        });
      }
    } catch (e, stack) {
      AppLogger.e('Error loading products', e, stack);
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _onPartySelected(int? pId) async {
    setState(() {
      selectedPartyId = pId;
      invoices = [];
      selectedTransactionId = null;
      selectedTransaction = null;
      items = [];
      for (var d in directItems) {
        d.dispose();
      }
      directItems = [];
    });
    if (pId == null) return;

    final matches = parties.where((p) => p['id'] == pId);
    if (matches.isEmpty) return;
    final party = matches.first;
    partyType = party['type'] ?? 'customer';

    try {
      final invs = await TransactionDao.getInvoicesForParty(pId);
      if (mounted) setState(() => invoices = invs);
    } catch (e, stack) {
      AppLogger.e('Error loading invoices', e, stack);
    }
  }

  Future<Map<String, dynamic>?> _searchPartyDialog() async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> filtered = List.from(parties);

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            void filter(String value) {
              setDialog(() {
                final q = value.toLowerCase().trim();
                if (q.isEmpty) {
                  filtered = List.from(parties);
                } else {
                  filtered = parties.where((e) {
                    final name = (e['name'] ?? '').toString().toLowerCase();
                    final type = (e['type'] ?? '').toString().toLowerCase();
                    final phone = (e['phone'] ?? '').toString().toLowerCase();
                    final idStr = (e['id'] ?? '').toString().toLowerCase();
                    return name.contains(q) ||
                        type.contains(q) ||
                        phone.contains(q) ||
                        idStr.contains(q);
                  }).toList();
                }
              });
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.person_search, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(loc?.searchCustomerSupplier ?? 'Search Customer / Supplier'),
                ],
              ),
              content: SizedBox(
                width: 480,
                height: 480,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: loc?.typePartyNamePhoneOrType ?? 'Type party name, phone, or type...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      onChanged: filter,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No matching parties found',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final item = filtered[i];
                                final isCust = (item['type'] ?? '').toString().toLowerCase() == 'customer';
                                final phone = (item['phone'] ?? '').toString();

                                return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    backgroundColor: isCust
                                        ? Colors.blue.shade50
                                        : Colors.orange.shade50,
                                    child: Icon(
                                      isCust ? Icons.person : Icons.store,
                                      color: isCust
                                          ? Colors.blue.shade700
                                          : Colors.orange.shade700,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    item['name'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    '${(item['type'] ?? '').toString().toUpperCase()}${phone.isNotEmpty ? ' • $phone' : ''}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onTap: () => Navigator.pop(context, item),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(loc?.cancel ?? 'Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<Map<String, dynamic>?> _searchProductDialog() async {
    final controller = TextEditingController();
    List<Map<String, dynamic>> filtered = List.from(allProducts);

    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setDialog) {
            void filter(String value) {
              setDialog(() {
                final q = value.toLowerCase().trim();
                if (q.isEmpty) {
                  filtered = List.from(allProducts);
                } else {
                  filtered = allProducts.where((e) {
                    final name = (e['name'] ?? '').toString().toLowerCase();
                    final idStr = (e['id'] ?? '').toString().toLowerCase();
                    return name.contains(q) || idStr.contains(q);
                  }).toList();
                }
              });
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(loc?.searchProduct ?? 'Search Product'),
                ],
              ),
              content: SizedBox(
                width: 480,
                height: 480,
                child: Column(
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: loc?.typeProductName ?? 'Type product name...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                      ),
                      onChanged: filter,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No matching products found',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final prod = filtered[i];
                                final price = (prod['sale_price'] as num?)?.toDouble() ?? 0.0;
                                final unit = prod['unit']?.toString() ?? 'PCS';

                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    prod['name'] ?? '',
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    'Sale Price: Rs ${CurrencyFormatter.format(price)} • Unit: $unit',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  onTap: () => Navigator.pop(context, prod),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(loc?.cancel ?? 'Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _onInvoiceSelected(int? tId) async {
    setState(() {
      selectedTransactionId = tId;
      selectedTransaction = null;
      items = [];
      for (var d in directItems) {
        d.dispose();
      }
      directItems = [];
    });
    if (tId == null) return;

    if (tId == -1) {
      // Direct / Old return without invoice
      setState(() {
        directItems = [DirectReturnItemRow()];
        _calculateRefundAmount();
      });
      return;
    }

    try {
      final tx = await TransactionDao.getTransactionWithItems(tId);
      final originalBillNo = tx['bill_no']?.toString() ?? '';
      final returnedQuantities = await TransactionDao.getReturnedQuantities(originalBillNo);

      if (mounted) {
        setState(() {
          selectedTransaction = tx;
          final rawItems = List<Map<String, dynamic>>.from(tx['items'] ?? []);

          final double txDiscountPercent = (tx['discount_percent'] as num?)?.toDouble() ?? 0.0;
          final double txDiscount = (tx['discount'] as num?)?.toDouble() ?? 0.0;

          double effectiveDiscountPercent = txDiscountPercent;
          if (effectiveDiscountPercent <= 0 && txDiscount > 0) {
            double grossSum = 0.0;
            for (var i in rawItems) {
              final q = (i['quantity'] as num?)?.toDouble() ?? 0.0;
              final p = (i['price'] as num?)?.toDouble() ?? 0.0;
              grossSum += (q * p);
            }
            if (grossSum > 0) {
              effectiveDiscountPercent = (txDiscount / grossSum) * 100.0;
            }
          }

          items = rawItems.map((i) {
            final productId = (i['product_id'] as num?)?.toInt() ?? 0;
            final returnedQty = returnedQuantities[productId] ?? 0.0;
            return ReturnItemRow(
              i,
              returnedQty,
              discountPercent: effectiveDiscountPercent,
            );
          }).where((i) => i.maxQty > 0).toList();

          _calculateRefundAmount();
        });
      }
    } catch (e, stack) {
      AppLogger.e('Error loading invoice details', e, stack);
    }
  }

  void _calculateRefundAmount() {
    if (!refundCash) return;
    double total = 0.0;
    if (selectedTransactionId == -1) {
      total = directItems.fold(0.0, (s, i) => s + i.returnTotal);
    } else {
      total = items.fold(0.0, (s, i) => s + i.returnTotal);
    }
    refundAmountCtrl.text = total.toStringAsFixed(2);
  }

  Future<bool> _promptOldReturnBalanceCheck({
    required double returnTotal,
    required String partyName,
  }) async {
    int selectedMode = 0; // 0 = Add Old Balance, 1 = Already Paid (No Old Balance)
    final oldBalanceCtrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final double enteredOldBalance = double.tryParse(oldBalanceCtrl.text.trim()) ?? 0.0;
          final double netAfterReturn = enteredOldBalance - returnTotal;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.account_balance_wallet_outlined, color: Colors.amber.shade900, size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Previous Balance Check',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$partyName currently has Rs 0.00 previous/opening balance recorded in the software.',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Total Return Value: Rs ${CurrencyFormatter.format(returnTotal)}',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade900, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Choose how to handle this return:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),

                  // Option 1: Add Old Balance
                  InkWell(
                    onTap: () => setDialogState(() => selectedMode = 0),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selectedMode == 0 ? Colors.indigo.shade50 : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selectedMode == 0 ? Colors.indigo : Colors.grey.shade300,
                          width: selectedMode == 0 ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Radio<int>(
                                value: 0,
                                groupValue: selectedMode,
                                onChanged: (v) => setDialogState(() => selectedMode = v ?? 0),
                              ),
                              Expanded(
                                child: Text(
                                  partyType == 'customer'
                                      ? 'Add Customer\'s Old Balance First'
                                      : 'Add Supplier\'s Old Balance First',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                          if (selectedMode == 0) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 8, bottom: 6),
                              child: Text(
                                partyType == 'customer'
                                    ? 'Enter unpaid amount owed from old sales before this software:'
                                    : 'Enter unpaid amount payable from old purchases before this software:',
                                style: const TextStyle(fontSize: 11, color: Colors.black87),
                              ),
                            ),
                            TextField(
                              controller: oldBalanceCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: loc?.oldBalanceRs ?? 'Old Balance (Rs)',
                                hintText: loc?.amountExample5000 ?? 'e.g. 5000',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                            if (enteredOldBalance > 0) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.indigo.shade200),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(loc?.oldBalanceColon ?? 'Old Balance:', style: const TextStyle(fontSize: 12)),
                                        Text('Rs ${CurrencyFormatter.format(enteredOldBalance)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(loc?.lessReturnColon ?? 'Less Return:', style: const TextStyle(fontSize: 12, color: Colors.deepOrange)),
                                        Text('- Rs ${CurrencyFormatter.format(returnTotal)}', style: const TextStyle(fontSize: 12, color: Colors.deepOrange, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    const Divider(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          netAfterReturn >= 0
                                              ? (partyType == 'customer' ? 'Net Receivable:' : 'Net Payable:')
                                              : (partyType == 'customer' ? 'Net Advance Credit:' : 'Net Advance Paid:'),
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          'Rs ${CurrencyFormatter.format(netAfterReturn.abs())}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: netAfterReturn >= 0 ? Colors.green : Colors.blue,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Option 2: Party Already Paid (No Old Balance)
                  InkWell(
                    onTap: () => setDialogState(() => selectedMode = 1),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selectedMode == 1 ? Colors.orange.shade50 : Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: selectedMode == 1 ? Colors.orange.shade800 : Colors.grey.shade300,
                          width: selectedMode == 1 ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Radio<int>(
                                value: 1,
                                groupValue: selectedMode,
                                onChanged: (v) => setDialogState(() => selectedMode = v ?? 1),
                              ),
                              Expanded(
                                child: Text(
                                  partyType == 'customer'
                                      ? 'Customer Already Paid (No Old Balance Owed)'
                                      : 'Supplier Already Paid (No Old Balance)',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                          if (selectedMode == 1) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 8, top: 4, bottom: 4),
                              child: Text(
                                partyType == 'customer'
                                    ? 'ℹ️ Customer owes Rs 0. Saving this return will:\n'
                                      '• Restore returned items back into your physical stock.\n'
                                      '• Decrease customer ledger by Rs ${CurrencyFormatter.format(returnTotal)} (Advance Credit / گاہک کا کریڈٹ).'
                                    : 'ℹ️ Supplier balance is Rs 0. Saving this return will:\n'
                                      '• Deduct returned items from physical stock.\n'
                                      '• Decrease supplier ledger by Rs ${CurrencyFormatter.format(returnTotal)} (Advance Paid / واجب الوصول).',
                                style: TextStyle(fontSize: 11, color: Colors.orange.shade900, height: 1.4),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(loc?.cancel ?? 'Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  if (selectedMode == 0) {
                    final double entered = double.tryParse(oldBalanceCtrl.text.trim()) ?? 0.0;
                    if (entered <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(loc?.enterValidOldBalanceOrSelectOption2 ?? 'Please enter a valid old balance amount or select Option 2')),
                      );
                      return;
                    }
                    // Save opening balance
                    await PartyDao.updateOpeningBalance(
                      partyId: selectedPartyId!,
                      businessId: businessId,
                      type: partyType,
                      newBalance: entered,
                    );
                  }
                  Navigator.pop(ctx, true);
                },
                child: Text(loc?.confirmAndSaveReturn ?? 'Confirm & Save Return'),
              ),
            ],
          );
        },
      ),
    );

    oldBalanceCtrl.dispose();
    return result ?? false;
  }

  Future<void> _saveReturn() async {
    if (saving) return;

    if (selectedPartyId == null) {
      _showError('Select a party');
      return;
    }
    if (selectedTransactionId == null) {
      _showError('Select an invoice to return against or choose Direct Return');
      return;
    }

    double refundAmt = 0.0;
    if (refundCash) {
      refundAmt = double.tryParse(refundAmountCtrl.text.trim()) ?? 0.0;
    }

    final flow = partyType == 'customer' ? CashFlow.cashIn : CashFlow.cashOut;
    final typeStr = partyType == 'customer' ? 'Sale Return' : 'Purchase Return';

    if (selectedTransactionId == -1) {
      // Direct / Old Return flow
      final validDirect = directItems
          .where((i) => i.productId != null && i.returnQty > 0 && i.price >= 0)
          .toList();

      if (validDirect.isEmpty) {
        _showError('Please select a product, price, and valid quantity for at least one item');
        return;
      }

      final double returnTotal = validDirect.fold(0.0, (s, i) => s + i.returnTotal);

      // Check if party has opening balance or previous balance recorded
      final double currentOpeningBal = await PartyDao.getOpeningBalance(selectedPartyId!);
      final partyRecord = await PartyDao.getById(selectedPartyId!);
      final double currentPartyBal = ((partyRecord?['balance'] as num?)?.toDouble()) ?? 0.0;
      final String partyName = partyRecord?['name']?.toString() ?? 'Party';

      // If no positive previous balance is recorded, ask the admin to confirm or enter old balance
      if (currentOpeningBal <= 0.001 && currentPartyBal <= 0.001) {
        final bool proceed = await _promptOldReturnBalanceCheck(
          returnTotal: returnTotal,
          partyName: partyName,
        );
        if (!proceed) {
          return;
        }
      }

      setState(() => saving = true);

      try {
        final txInputItems = validDirect.map((i) {
          final double qty = i.returnQty;
          return TransactionItemInput(
            productId: i.productId!,
            baseQty: qty * i.unitLength * i.weightPerUnit,
            saleQty: qty,
            price: i.price,
            saleUnit: i.unit,
            baseUnit: i.unit,
            unitLength: i.unitLength,
            weightPerUnit: i.weightPerUnit,
            batchId: null,
          );
        }).toList();

        final uniqueNo = '${DateTime.now().millisecondsSinceEpoch % 100000}';
        final billNo = 'RET-OLD-$uniqueNo';

        await TransactionService.createTransaction(
          businessId: businessId,
          flow: flow,
          paymentType: PaymentType.cash,
          partyId: selectedPartyId!,
          billNo: billNo,
          items: txInputItems,
          charges: [],
          paidAmount: refundAmt,
          paymentDate: DateTime.now(),
          isReservedSale: false,
          isReturn: true,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$typeStr ${loc?.savedSuccessfully ?? 'saved successfully!'} (${loc?.billNo ?? 'Bill'}: $billNo)'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pushNamedAndRemoveUntil(context, AppRoutes.dashboard, (route) => false);
        }
      } catch (e, stack) {
        AppLogger.e('Save direct return error', e, stack);
        if (mounted) {
          setState(() => saving = false);
          _showError(e.toString().replaceAll('Exception: ', ''));
        }
      }
      return;
    }

    // Invoice-based Return flow
    final validItems = items.where((i) => i.returnQty > 0).toList();
    if (validItems.isEmpty) {
      _showError('Enter return quantity for at least one item');
      return;
    }

    // Validate quantities
    for (var i in validItems) {
      if (i.returnQty > i.maxQty) {
        _showError(
          'Return quantity for ${i.originalItem['product_name'] ?? 'item'} cannot exceed bought quantity (${i.maxQty})',
        );
        return;
      }
    }

    setState(() => saving = true);

    try {
      final txInputItems = validItems.map((i) {
        final double qty = i.returnQty;
        final double unitLen = (i.originalItem['unit_length'] as num?)?.toDouble() ?? 1.0;
        final double weightPerUnit = (i.originalItem['weight_per_unit'] as num?)?.toDouble() ?? 1.0;

        return TransactionItemInput(
          productId: (i.originalItem['product_id'] as num).toInt(),
          baseQty: qty * unitLen * weightPerUnit,
          saleQty: qty,
          price: i.effectivePrice,
          saleUnit: i.originalItem['sale_unit']?.toString() ?? 'unit',
          baseUnit: i.originalItem['base_unit']?.toString() ?? 'unit',
          unitLength: unitLen,
          weightPerUnit: weightPerUnit,
          batchId: i.originalItem['batch_id'] as int?,
        );
      }).toList();

      final originalBillNo = selectedTransaction!['bill_no']?.toString() ?? '$selectedTransactionId';

      await TransactionService.createTransaction(
        businessId: businessId,
        flow: flow,
        paymentType: PaymentType.cash,
        partyId: selectedPartyId!,
        billNo: 'RET-$originalBillNo',
        items: txInputItems,
        charges: [],
        paidAmount: refundAmt,
        paymentDate: DateTime.now(),
        isReservedSale: false,
        isReturn: true,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$typeStr ${loc?.savedSuccessfully ?? 'saved successfully!'}'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushNamedAndRemoveUntil(context, AppRoutes.dashboard, (route) => false);
      }
    } catch (e, stack) {
      AppLogger.e('Save return error', e, stack);
      if (mounted) {
        setState(() => saving = false);
        _showError(e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final double totalReturnAmount = selectedTransactionId == -1
        ? directItems.fold(0.0, (s, i) => s + i.returnTotal)
        : items.fold(0.0, (s, i) => s + i.returnTotal);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select Customer / Supplier',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () async {
                    final result = await _searchPartyDialog();
                    if (result != null) {
                      _onPartySelected(result['id'] as int?);
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: loc?.searchCustomerParty ?? 'Search Customer / Party *',
                      hintText: loc?.clickToSearchCustomerSupplier ?? 'Click to search customer or supplier...',
                      prefixIcon: const Icon(Icons.person_search_outlined, color: AppColors.primary),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (selectedPartyId != null)
                            IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () => _onPartySelected(null),
                              tooltip: loc?.clearSelection ?? 'Clear Selection',
                            ),
                          const Icon(Icons.arrow_drop_down),
                          const SizedBox(width: 8),
                        ],
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                    child: Builder(
                      builder: (context) {
                        if (selectedPartyId == null) {
                          return const Text(
                            'Select Customer / Supplier (Click to Search)',
                            style: TextStyle(color: Colors.grey, fontSize: 15),
                          );
                        }
                        final partyMatches = parties.where((p) => p['id'] == selectedPartyId);
                        final partyName = partyMatches.isNotEmpty
                            ? '${partyMatches.first['name']} (${partyMatches.first['type']})'
                            : 'Party #$selectedPartyId';
                        return Text(
                          partyName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      },
                    ),
                  ),
                ),

                if (selectedPartyId != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Select Return Mode / Invoice',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  AppDropdown<int>(
                    value: selectedTransactionId,
                    label: 'Select Invoice or Direct Return',
                    items: [
                      DropdownMenuItem<int>(
                        value: -1,
                        child: Text(
                          '+ Return Without Invoice (Old / Direct Return)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ),
                      ...invoices.map(
                        (i) => DropdownMenuItem<int>(
                          value: i['id'] as int,
                          child: Text(
                            'Bill: ${i['bill_no'] ?? '-'} - Rs ${CurrencyFormatter.format((i['total'] as num?)?.toDouble() ?? 0)} (${(i['created_at'] ?? '').toString().split('T').first})',
                          ),
                        ),
                      ),
                    ],
                    onChanged: _onInvoiceSelected,
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 1. Direct Return Section
          if (selectedTransactionId == -1) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Direct / Old Products to Return',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(loc?.addProduct ?? 'Add Product'),
                        onPressed: () {
                          setState(() {
                            directItems.add(DirectReturnItemRow());
                            _calculateRefundAmount();
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (allProducts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'No products found in system to return.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...directItems.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final row = entry.value;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Container(
                          padding: const EdgeInsets.all(8.0),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Product Search Picker
                              Expanded(
                                flex: 4,
                                child: InkWell(
                                  onTap: () async {
                                    final pMatch = await _searchProductDialog();
                                    if (pMatch != null) {
                                      setState(() {
                                        row.onProductChanged(pMatch);
                                        _calculateRefundAmount();
                                      });
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: InputDecorator(
                                    decoration: InputDecoration(
                                      labelText: loc?.product ?? 'Product',
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 10,
                                      ),
                                      border: const OutlineInputBorder(),
                                      suffixIcon: const Icon(Icons.search, size: 18),
                                    ),
                                    child: Text(
                                      row.selectedProduct?['name'] ?? 'Select Product (Search)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: row.selectedProduct == null ? Colors.grey : null,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Rate / Unit Price
                              Expanded(
                                flex: 2,
                                child: AppTextField(
                                  controller: row.priceCtrl,
                                  label: 'Rate (Rs)',
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) {
                                    setState(() {
                                      _calculateRefundAmount();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Return Qty
                              Expanded(
                                flex: 2,
                                child: AppTextField(
                                  controller: row.qtyCtrl,
                                  label: 'Return Qty',
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) {
                                    setState(() {
                                      _calculateRefundAmount();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Line Total
                              Expanded(
                                flex: 2,
                                child: Text(
                                  'Total:\nRs ${CurrencyFormatter.format(row.returnTotal)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),

                              // Remove button
                              if (directItems.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () {
                                    setState(() {
                                      row.dispose();
                                      directItems.removeAt(idx);
                                      _calculateRefundAmount();
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],

          // 2. Invoice Items Section
          if (selectedTransactionId != null && selectedTransactionId! > 0 && items.isEmpty)
            const AppCard(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'All items in this invoice have already been returned or are not returnable.',
                    style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ),

          if (selectedTransactionId != null && selectedTransactionId! > 0 && items.isNotEmpty) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Products in Invoice',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),

                  ...items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.originalItem['product_name'] ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (item.discountPercent > 0)
                                  Text(
                                    '${item.discountPercent.toStringAsFixed(item.discountPercent.truncateToDouble() == item.discountPercent ? 0 : 2)}% Discount Applied',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.green.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rate: Rs ${CurrencyFormatter.format(item.effectivePrice)}',
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                if (item.discountPercent > 0)
                                  Text(
                                    'Gross: Rs ${CurrencyFormatter.format(item.price)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                      decoration: TextDecoration.lineThrough,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text('${loc?.availableColon ?? 'Available:'} ${item.maxQty}'),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTextField(
                              controller: item.returnQtyCtrl,
                              label: 'Return Qty',
                              keyboardType: TextInputType.number,
                              onChanged: (val) {
                                setState(() {
                                  _calculateRefundAmount();
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          // 3. Return Summary & Refund Settings
          if (selectedTransactionId != null &&
              ((selectedTransactionId == -1 && directItems.isNotEmpty) ||
                  (selectedTransactionId! > 0 && items.isNotEmpty))) ...[
            const SizedBox(height: 16),

            AppCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Return Amount:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    'Rs ${CurrencyFormatter.format(totalReturnAmount)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.blueAccent,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    title: Text(loc?.refundCashQuestion ?? 'Refund Cash?'),
                    subtitle: const Text(
                      'Check this if you are giving/receiving cash back immediately.',
                    ),
                    value: refundCash,
                    onChanged: (val) {
                      setState(() {
                        refundCash = val ?? false;
                        _calculateRefundAmount();
                      });
                    },
                  ),

                  if (refundCash) ...[
                    const SizedBox(height: 8),
                    AppTextField(
                      controller: refundAmountCtrl,
                      label: 'Refund Amount (Rs)',
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),
            AppButton(
              text: saving ? 'Saving Return...' : 'Confirm Return',
              onPressed: saving ? null : _saveReturn,
            ),
          ],
        ],
      ),
    );
  }
}
