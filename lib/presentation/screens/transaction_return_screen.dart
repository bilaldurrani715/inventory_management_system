import 'package:flutter/material.dart';
import 'package:inventory_management_system/data/daos/party_dao.dart';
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

class ReturnItemRow {
  final Map<String, dynamic> originalItem;
  final double alreadyReturnedQty;
  final TextEditingController returnQtyCtrl = TextEditingController(text: '0');

  ReturnItemRow(this.originalItem, this.alreadyReturnedQty);

  double get price => (originalItem['price'] as num?)?.toDouble() ?? 0.0;

  double get maxQty {
    final originalQty = (originalItem['quantity'] as num?)?.toDouble() ?? 0.0;
    final remaining = originalQty - alreadyReturnedQty;
    return remaining > 0 ? remaining : 0.0;
  }

  double get returnQty => double.tryParse(returnQtyCtrl.text) ?? 0.0;

  double get returnTotal => returnQty * price;
}

class TransactionReturnTab extends StatefulWidget {
  const TransactionReturnTab({super.key});

  @override
  State<TransactionReturnTab> createState() => _TransactionReturnTabState();
}

class _TransactionReturnTabState extends State<TransactionReturnTab> {
  int businessId = 1;
  bool loading = true;
  bool saving = false;

  List<Map<String, dynamic>> parties = [];
  int? selectedPartyId;
  String partyType = 'customer'; // Default

  List<Map<String, dynamic>> invoices = [];
  int? selectedTransactionId;
  Map<String, dynamic>? selectedTransaction;

  List<ReturnItemRow> items = [];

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
    super.dispose();
  }

  Future<void> _init() async {
    try {
      businessId = await UserDao.getActiveBusinessId();
      await _loadParties();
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
          loading = false;
        });
      }
    } catch (e, stack) {
      AppLogger.e('Error loading parties', e, stack);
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

  Future<void> _onInvoiceSelected(int? tId) async {
    setState(() {
      selectedTransactionId = tId;
      selectedTransaction = null;
      items = [];
    });
    if (tId == null) return;

    try {
      final tx = await TransactionDao.getTransactionWithItems(tId);
      final originalBillNo = tx['bill_no']?.toString() ?? '';
      final returnedQuantities = await TransactionDao.getReturnedQuantities(originalBillNo);

      if (mounted) {
        setState(() {
          selectedTransaction = tx;
          final rawItems = List<Map<String, dynamic>>.from(tx['items'] ?? []);
          items = rawItems.map((i) {
            final productId = (i['product_id'] as num?)?.toInt() ?? 0;
            final returnedQty = returnedQuantities[productId] ?? 0.0;
            return ReturnItemRow(i, returnedQty);
          }).where((i) => i.maxQty > 0).toList();
        });
      }
    } catch (e, stack) {
      AppLogger.e('Error loading invoice details', e, stack);
    }
  }

  void _calculateRefundAmount() {
    if (!refundCash) return;
    double total = items.fold(0.0, (s, i) => s + i.returnTotal);
    refundAmountCtrl.text = total.toStringAsFixed(2);
  }

  Future<void> _saveReturn() async {
    if (saving) return;

    if (selectedPartyId == null) {
      _showError('Select a party');
      return;
    }
    if (selectedTransactionId == null || selectedTransaction == null) {
      _showError('Select an invoice to return against');
      return;
    }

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

    double refundAmt = 0.0;
    if (refundCash) {
      refundAmt = double.tryParse(refundAmountCtrl.text.trim()) ?? 0.0;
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
          price: i.price,
          saleUnit: i.originalItem['sale_unit']?.toString() ?? 'unit',
          baseUnit: i.originalItem['base_unit']?.toString() ?? 'unit',
          unitLength: unitLen,
          weightPerUnit: weightPerUnit,
          batchId: i.originalItem['batch_id'] as int?,
        );
      }).toList();

      final flow = partyType == 'customer' ? CashFlow.cashIn : CashFlow.cashOut;
      final typeStr = partyType == 'customer' ? 'Sale Return' : 'Purchase Return';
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
            content: Text('$typeStr saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        // Safely navigate back to dashboard to refresh all states cleanly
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
                  'Select Party',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                AppDropdown<int>(
                  value: selectedPartyId,
                  label: 'Select Party',
                  items: parties
                      .map(
                        (p) => DropdownMenuItem(
                          value: p['id'] as int,
                          child: Text('${p['name']} (${p['type']})'),
                        ),
                      )
                      .toList(),
                  onChanged: _onPartySelected,
                ),

                if (selectedPartyId != null) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Select Invoice',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (invoices.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        'No previous invoices found for this party.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    AppDropdown<int>(
                      value: selectedTransactionId,
                      label: 'Select Invoice to Return Against',
                      items: invoices
                          .map(
                            (i) => DropdownMenuItem(
                              value: i['id'] as int,
                              child: Text(
                                'Bill: ${i['bill_no'] ?? '-'} - Rs ${CurrencyFormatter.format((i['total'] as num?)?.toDouble() ?? 0)} (${(i['created_at'] ?? '').toString().split('T').first})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _onInvoiceSelected,
                    ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          if (selectedTransactionId != null && items.isEmpty)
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

          if (items.isNotEmpty) ...[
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
                            child: Text(
                              item.originalItem['product_name'] ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Rate: Rs ${CurrencyFormatter.format(item.price)}',
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text('Available: ${item.maxQty}'),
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

            const SizedBox(height: 16),

            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    title: const Text('Refund Cash?'),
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
